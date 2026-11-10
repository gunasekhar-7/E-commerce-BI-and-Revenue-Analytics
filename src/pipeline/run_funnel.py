"""Build the funnel and event analytics layer (Pillar 4).

Usage:
    python -m src.pipeline.run_funnel

   1. funnel mart DDL (idempotent)
   2. truncate the funnel marts in one statement
   3. stage summary / scorecard, daily, category, price band, user type,
      event mix, session depth
   4. register the tables in meta.table_catalogue
   5. run the fault suite (03_tests/19_dq_funnel_marts.sql)
   6. write reports/06_funnel_validation.md

Exit code is 1 if any blocking assertion fails.

Boundary: every source is funnel.* or the conformed calendar. Nothing here reads a
warehouse fact, and no figure is expressed in revenue terms (ADR-0001, A-20).
"""
from __future__ import annotations

from datetime import datetime, timezone

from sqlalchemy import text

from src.utils.config import REPORTS_DIR, SQL_DIR
from src.utils.db import finish_run, get_engine, register_table, run_sql_file, start_run
from src.utils.logging_config import get_logger

logger = get_logger(__name__)

FUNNEL_TABLES = [
    "mart.funnel_summary", "mart.funnel_stage_summary", "mart.funnel_daily",
    "mart.funnel_category", "mart.funnel_price_band", "mart.funnel_user_type",
    "mart.event_type_daily", "mart.funnel_session_depth",
]

# (schema, table, layer, provenance, grain, note)
CATALOGUE = [
    ("mart", "funnel_summary", "derived", "REAL",
     "one row (the funnel scorecard)",
     "KPI-F-01..F-08 on REES46. KPI-F-05 and KPI-F-09 are named as BLOCKED (no checkout, no removal events), never zero."),
    ("mart", "funnel_stage_summary", "derived", "REAL",
     "one observable funnel stage (3)",
     "Session counts from independent has_* flags. Monotonicity asserted (A-52), not CHECKed."),
    ("mart", "funnel_daily", "derived", "REAL",
     "one calendar day of the REES46 window",
     "Daily decomposition of F-01/F-03/F-04/F-06; is_edge_day marks the two partial days."),
    ("mart", "funnel_category", "derived", "REAL",
     "one category x the sessions that touched it (A-55)",
     "Session-category pairs: non-additive across categories by construction, and asserted to be."),
    ("mart", "funnel_price_band", "derived", "PROXY",
     "one relative price quintile (A-57)",
     "Quintiles of session max unit price in an undocumented currency (A-46): relative comparison only."),
    ("mart", "funnel_user_type", "derived", "PROXY",
     "one of two user types",
     "'Prior purchase' means earlier in the same five-month file (A-56), not a true prior-period customer."),
    ("mart", "event_type_daily", "derived", "REAL",
     "one day x event type",
     "Event mix for BQ-F-08 support. event_count additive; sessions/users are distinct counts."),
    ("mart", "funnel_session_depth", "derived", "REAL",
     "one session-depth bucket",
     "Depth buckets partition all sessions exactly once."),
]


def table_counts(engine) -> dict[str, int]:
    with engine.connect() as conn:
        return {
            t: conn.execute(text(f"SELECT count(*) FROM {t}")).scalar_one()
            for t in FUNNEL_TABLES
        }


def load_checks(engine, run_id) -> list[dict]:
    with engine.connect() as conn:
        rows = conn.execute(
            text(
                "SELECT check_id, table_name, rule_type, severity, expected, actual, status "
                "FROM qa.check_results WHERE run_id = :run_id ORDER BY check_id"
            ),
            {"run_id": run_id},
        ).mappings().all()
    return [dict(r) for r in rows]


def register_catalogue(engine) -> None:
    for schema, table, layer, prov, grain, note in CATALOGUE:
        register_table(
            engine, schema, table, layer, prov, grain,
            source_file=None, built_by="src/pipeline/run_funnel.py", note=note,
        )


def headline(engine) -> dict:
    with engine.connect() as conn:
        return dict(
            conn.execute(
                text(
                    """
                    SELECT s.observation_start, s.observation_end,
                           s.session_count, s.identified_user_count, s.purchase_user_count,
                           s.view_sessions, s.cart_sessions, s.purchase_sessions,
                           s.sessions_without_view, s.view_rate_pct, s.add_to_cart_pct,
                           s.cart_to_purchase_pct, s.session_conversion_pct,
                           s.user_conversion_pct, s.events_per_session, s.blocked_kpis,
                           (SELECT count(*) FROM mart.funnel_daily)            AS days,
                           (SELECT count(*) FROM mart.funnel_category)         AS categories,
                           (SELECT category_code FROM mart.funnel_category
                            ORDER BY purchase_sessions DESC LIMIT 1)           AS top_purchase_category,
                           (SELECT round(cart_to_purchase_pct, 2) FROM mart.funnel_category
                            ORDER BY purchase_sessions DESC LIMIT 1)           AS top_category_c2p,
                           (SELECT round(session_conversion_pct, 2) FROM mart.funnel_user_type
                            WHERE user_type = 'prior_purchase')                AS conv_returning,
                           (SELECT round(session_conversion_pct, 2) FROM mart.funnel_user_type
                            WHERE user_type = 'no_prior_purchase')             AS conv_new,
                           (SELECT round(purchase_rate_pct, 2) FROM mart.funnel_price_band
                            ORDER BY band_order LIMIT 1)                       AS conv_low_price,
                           (SELECT round(purchase_rate_pct, 2) FROM mart.funnel_price_band
                            ORDER BY band_order DESC LIMIT 1)                  AS conv_high_price,
                           (SELECT round(purchase_rate_pct, 2) FROM mart.funnel_session_depth
                            WHERE bucket_order = 1)                            AS conv_single_event,
                           (SELECT round(purchase_rate_pct, 2) FROM mart.funnel_session_depth
                            ORDER BY bucket_order DESC LIMIT 1)                AS conv_deepest,
                           (SELECT round(100.0 * count(*) / NULLIF((SELECT count(*) FROM funnel.fact_funnel_sessions), 0), 2)
                            FROM funnel.fact_funnel_sessions WHERE max_price IS NULL) AS unpriced_share
                    FROM mart.funnel_summary s
                    """
                )
            ).mappings().one()
        )


def write_report(run_id, counts, checks, elapsed, head) -> str:
    passed = [c for c in checks if c["status"] == "PASS"]
    failed = [c for c in checks if c["status"] == "FAIL"]
    blocking = [c for c in failed if c["severity"] == "blocking"]

    out = ["# Funnel & Event Analytics Validation Report\n"]
    out.append("| Field | Value |\n|---|---|")
    out.append(f"| Run ID | `{run_id}` |")
    out.append(f"| Generated | {datetime.now(timezone.utc):%Y-%m-%d %H:%M:%S} UTC |")
    out.append(f"| Observation window (A-44) | {head['observation_start']} → {head['observation_end']} |")
    out.append(f"| Assertions | {len(checks)} |")
    out.append(f"| Passed | {len(passed)} |")
    out.append(f"| Failed | {len(failed)} ({len(blocking)} blocking) |")
    out.append(f"| Build time | {elapsed:.1f}s |")
    out.append("")
    out.append(
        "**Verdict:** "
        + ("blocking assertions failed — the funnel layer is not fit for the BI model."
           if blocking else
           "all blocking assertions passed; stage counts reconcile to the event star, "
           "monotonicity and the one-session-one-user precondition hold, and no object "
           "reference crosses the two subject areas.")
        + "\n"
    )

    out.append("## 1. Loaded tables\n")
    out.append("| Table | Rows |")
    out.append("|---|---:|")
    for t in FUNNEL_TABLES:
        out.append(f"| `{t}` | {counts[t]:,} |")
    out.append("")

    out.append("## 2. Headline figures\n")
    out.append("| Measure | Value |")
    out.append("|---|---|")
    out.append(f"| Sessions (F-01) | {head['session_count']:,} |")
    out.append(f"| Identified users (F-02) | {head['identified_user_count']:,} |")
    out.append(f"| Product-view rate (F-03) | {head['view_rate_pct']}% ({head['view_sessions']:,} sessions) |")
    out.append(f"| Add-to-cart rate (F-04) | {head['add_to_cart_pct']}% ({head['cart_sessions']:,} sessions) |")
    out.append(f"| Cart → purchase (F-08) | {head['cart_to_purchase_pct']}% |")
    out.append(f"| Session purchase conversion (F-06) | {head['session_conversion_pct']}% ({head['purchase_sessions']:,}) |")
    out.append(f"| User purchase conversion (F-07) | {head['user_conversion_pct']}% ({head['purchase_user_count']:,} users) |")
    out.append(f"| Sessions without a view (F5 / A-54) | {head['sessions_without_view']:,} |")
    out.append(f"| Events per session | {head['events_per_session']} |")
    out.append(f"| Days in window | {head['days']} |")
    out.append(f"| Categories touched | {head['categories']:,} |")
    out.append(f"| Largest category by purchase sessions | {head['top_purchase_category']} ({head['top_category_c2p']}% cart→purchase) |")
    out.append(f"| Conversion: prior purchase vs none (A-56) | {head['conv_returning']}% vs {head['conv_new']}% |")
    out.append(f"| Conversion: lowest vs highest price band (A-57) | {head['conv_low_price']}% vs {head['conv_high_price']}% |")
    out.append(f"| Conversion: 1-event vs deepest session | {head['conv_single_event']}% vs {head['conv_deepest']}% |")
    out.append(f"| Sessions with no price | {head['unpriced_share']}% |")
    out.append(f"| Blocked KPIs | {head['blocked_kpis']} |")
    out.append("")

    if failed:
        out.append("## 3. Failed assertions\n")
        out.append("| Check | Table | Rule | Severity | Expected | Actual |")
        out.append("|---|---|---|---|---|---|")
        for c in failed:
            out.append(
                f"| `{c['check_id']}` | `{c['table_name']}` | {c['rule_type']} | "
                f"**{c['severity']}** | {c['expected']} | {c['actual']} |"
            )
        out.append("")
    else:
        out.append("## 3. Failed assertions\n\nNone.\n")

    out.append("## 4. All assertions\n")
    out.append("| Check | Table | Rule | Severity | Expected | Actual | Status |")
    out.append("|---|---|---|---|---|---|---|")
    for c in checks:
        out.append(
            f"| `{c['check_id']}` | `{c['table_name']}` | {c['rule_type']} | "
            f"{c['severity']} | {c['expected']} | {c['actual']} | {c['status']} |"
        )
    out.append("")

    out.append("## 5. Interpretation notes\n")
    out.append(
        "- **There are three stages, not five.** REES46 carries `view`, `cart` and "
        "`purchase` only; no checkout event and zero `remove_from_cart` events. KPI-F-05 "
        "and KPI-F-09 are BLOCKED and named on the scorecard row, so their absence cannot "
        "be read as a zero rate."
    )
    out.append(
        "- **The view stage is 99.58%, not 100%.** 2,038 sessions contain cart or purchase "
        "events but no view. Stage counts come from independent `has_*` flags, and the "
        "funnel denominator is all sessions — a sequential filter would have silently "
        "dropped those sessions and inflated every downstream rate (F5, A-54)."
    )
    out.append(
        "- **Category rows are session-category pairs.** A session that touches two "
        "categories appears twice, so category session counts must never be summed into a "
        "total. The per-category rates are valid; the totals live in the scorecard (A-55)."
    )
    out.append(
        "- **Price bands are relative.** REES46 prices are unit prices in an undocumented "
        "currency, so bands are quintiles and support rank comparisons only — no price, "
        "revenue or AOV claim is derived from them (A-46, A-57)."
    )
    out.append(
        "- **\"Returning\" is bounded by the file.** The source has no pre-period history, "
        "so a returning session means the user purchased earlier in the same five months "
        "(A-56). It is a proxy for repeat traffic, not for customer tenure."
    )
    out.append(
        "- **Nothing here is joined to Olist, and nothing is in money terms.** "
        "`DQ-funnel_mart-12` checks the catalogue for any funnel→warehouse-fact reference "
        "and `DQ-funnel_mart-13` for any revenue-shaped column; both are blocking (ADR-0001)."
    )
    out.append("")

    path = REPORTS_DIR / "06_funnel_validation.md"
    path.write_text("\n".join(out) + "\n", encoding="utf-8")
    return str(path)


def main() -> int:
    engine = get_engine()
    run_id = start_run(engine, "funnel", "sql/06_funnel")
    started = datetime.now(timezone.utc)
    logger.info("run %s started", run_id)

    try:
        run_sql_file(engine, SQL_DIR / "00_ddl" / "07_create_funnel_mart_tables.sql", run_id)
        for path in sorted((SQL_DIR / "06_funnel").glob("*.sql")):
            run_sql_file(engine, path, run_id)
        register_catalogue(engine)
        # 19 = Phase 7 suite; 17/18 belong to run_customers
        for path in sorted((SQL_DIR / "03_tests").glob("19_dq_*.sql")):
            run_sql_file(engine, path, run_id)
    except Exception as exc:  # noqa: BLE001 - recorded, re-raised below
        finish_run(engine, run_id, "failed", message=str(exc)[:900])
        logger.exception("funnel build failed")
        raise

    elapsed = (datetime.now(timezone.utc) - started).total_seconds()
    counts = table_counts(engine)
    checks = load_checks(engine, run_id)
    head = headline(engine)
    blocking = [c for c in checks if c["status"] == "FAIL" and c["severity"] == "blocking"]

    report = write_report(run_id, counts, checks, elapsed, head)
    finish_run(
        engine, run_id,
        "failed" if blocking else "succeeded",
        rows_affected=sum(counts.values()),
        message=f"{len(checks)} checks, {len(blocking)} blocking failures",
    )

    for t in FUNNEL_TABLES:
        logger.info("  %-30s %10s rows", t, f"{counts[t]:,}")
    logger.info("assertions: %d total, %d failed (%d blocking)",
                len(checks), sum(1 for c in checks if c["status"] == "FAIL"), len(blocking))
    logger.info("report: %s", report)
    logger.info("elapsed: %.1fs", elapsed)

    if blocking:
        for c in blocking:
            logger.error("BLOCKING FAIL %s (%s): %s -> %s",
                         c["check_id"], c["table_name"], c["expected"], c["actual"])
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
