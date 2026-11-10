"""Populate the badged synthetic extension and build the mart layer.

Usage:
    python -m src.pipeline.run_marts

   1. mart DDL (idempotent)
   2. truncate mart + ext tables in one statement
   3. ext.product_cost, ext.discount_register (badged, deterministic)
   4. revenue / status / installment marts, then the modelled marts
   5. register every mart + ext table in meta.table_catalogue
   6. run the mart suites (03_tests/14..16)
   7. write reports/04_mart_validation.md

Exit code is 1 if any blocking assertion fails.
"""
from __future__ import annotations

from datetime import datetime, timezone

from sqlalchemy import text

from src.utils.config import REPORTS_DIR, SQL_DIR
from src.utils.db import finish_run, get_engine, register_table, run_sql_file, start_run
from src.utils.logging_config import get_logger

logger = get_logger(__name__)

MART_TABLES = [
    "mart.revenue_monthly", "mart.revenue_by_category", "mart.revenue_by_state",
    "mart.seller_performance", "mart.order_status_summary", "mart.installment_mix",
    "mart.profitability_category", "mart.margin_sensitivity", "mart.discount_band_summary",
    "ext.product_cost", "ext.discount_register",
]

# (schema, table, layer, provenance, grain, note)
CATALOGUE = [
    ("mart", "revenue_monthly", "derived", "REAL",
     "one row per calendar month in the analysis window",
     "KPI-R-01/02/04/07/08/09/10/12/13/14. MoM/YoY/MA3 follow the documented NULL rules."),
    ("mart", "revenue_by_category", "derived", "REAL",
     "one row per product category",
     "KPI-R-11 concentration; avg_price_index is PROXY (A-23) and its fallback share is carried."),
    ("mart", "revenue_by_state", "derived", "REAL",
     "one row per customer state",
     "Revenue, freight intensity and delivery quality by region."),
    ("mart", "seller_performance", "derived", "REAL",
     "one row per seller",
     "Revenue rank plus delivery and review quality; reviews collapsed to order grain first."),
    ("mart", "order_status_summary", "derived", "REAL",
     "one row per order status",
     "KPI-R-05/R-06. The leak is sized here and never netted into KPI-R-04."),
    ("mart", "installment_mix", "derived", "REAL",
     "one row per installment band",
     "KPI-D-07, the only real discount/financing lever. Association only (A-25)."),
    ("mart", "profitability_category", "synthetic", "MODELLED",
     "one row per (category, COGS scenario)",
     "KPI-P-01..P-03 on item-sales basis. Cost is invented by A-21; every row badged."),
    ("mart", "margin_sensitivity", "synthetic", "MODELLED",
     "one row per category",
     "KPI-P-04 range across scenarios, never a point estimate."),
    ("mart", "discount_band_summary", "synthetic", "MODELLED",
     "one row per modelled discount band",
     "KPI-D-03..D-06 with the A-24 mix-shift check. Revenue is real, the band is not."),
    ("ext", "product_cost", "synthetic", "MODELLED",
     "one row per (category_pt, scenario)",
     "A-21 anchor band, category-invariant: no category ranking is manufactured."),
    ("ext", "discount_register", "synthetic", "MODELLED",
     "one row per order line (112,650)",
     "A-22 deterministic md5 draw; proves band methodology only."),
]


def table_counts(engine) -> dict[str, int]:
    with engine.connect() as conn:
        return {
            t: conn.execute(text(f"SELECT count(*) FROM {t}")).scalar_one()
            for t in MART_TABLES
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
            source_file=None, built_by="src/pipeline/run_marts.py", note=note,
        )


def headline(engine) -> dict:
    """Real numbers pulled from the marts, so the report cannot drift from the data."""
    with engine.connect() as conn:
        row = conn.execute(
            text(
                """
                SELECT
                  (SELECT count(*) FROM mart.revenue_monthly)                                AS months,
                  (SELECT sum(net_revenue) FROM mart.revenue_monthly)                        AS net_revenue,
                  (SELECT sum(order_count) FROM mart.revenue_monthly)                        AS orders,
                  (SELECT round(avg(aov), 2) FROM mart.revenue_monthly)                      AS avg_aov,
                  (SELECT category_en FROM mart.revenue_by_category ORDER BY revenue_rank LIMIT 1)   AS top_category,
                  (SELECT revenue_share_pct FROM mart.revenue_by_category ORDER BY revenue_rank LIMIT 1) AS top_category_share,
                  (SELECT sum(revenue_share_pct) FROM mart.revenue_by_category WHERE is_top20pct)     AS top20_share,
                  (SELECT sum(value_share_pct) FROM mart.order_status_summary WHERE is_leak)          AS leak_share,
                  (SELECT count(*) FROM mart.seller_performance)                                      AS sellers,
                  (SELECT max(mix_shift_check) FROM mart.discount_band_summary)                        AS max_mix_shift,
                  (SELECT round(sum(aov) FILTER (WHERE installment_band <> 'no_payment')
                                / NULLIF(count(*) FILTER (WHERE installment_band <> 'no_payment'), 0), 2)
                   FROM mart.installment_mix)                                                          AS avg_band_aov,
                  (SELECT string_agg(scenario || '=' || margin_pct::text, ', ' ORDER BY scenario)
                   FROM (SELECT DISTINCT scenario, margin_pct FROM mart.profitability_category) s)     AS margin_bands
                """
            )
        ).mappings().one()
    return dict(row)


def write_report(run_id, counts, checks, elapsed, head) -> str:
    passed = [c for c in checks if c["status"] == "PASS"]
    failed = [c for c in checks if c["status"] == "FAIL"]
    blocking = [c for c in failed if c["severity"] == "blocking"]

    out = ["# Mart Validation Report — Revenue, Profitability, Discount\n"]
    out.append("| Field | Value |\n|---|---|")
    out.append(f"| Run ID | `{run_id}` |")
    out.append(f"| Generated | {datetime.now(timezone.utc):%Y-%m-%d %H:%M:%S} UTC |")
    out.append(f"| Assertions | {len(checks)} |")
    out.append(f"| Passed | {len(passed)} |")
    out.append(f"| Failed | {len(failed)} ({len(blocking)} blocking) |")
    out.append(f"| Build time | {elapsed:.1f}s |")
    out.append("")
    out.append(
        "**Verdict:** "
        + ("blocking assertions failed — the marts are not fit for the BI layer."
           if blocking else
           "all blocking assertions passed; every mart total reconciles to the stars "
           "and every modelled row is badged.")
        + "\n"
    )

    out.append("## 1. Loaded tables\n")
    out.append("| Table | Rows | Kind |")
    out.append("|---|---:|---|")
    for t in MART_TABLES:
        kind = "synthetic (badged)" if t.startswith("ext.") or t in (
            "mart.profitability_category", "mart.margin_sensitivity", "mart.discount_band_summary",
        ) else "real"
        out.append(f"| `{t}` | {counts[t]:,} | {kind} |")
    out.append("")

    out.append("## 2. Headline figures (read back from the marts)\n")
    out.append("| Measure | Value |")
    out.append("|---|---|")
    out.append(f"| Months in window | {head['months']} |")
    out.append(f"| Delivered net revenue (KPI-R-04) | {head['net_revenue']:,.2f} |")
    out.append(f"| Delivered orders (KPI-R-07) | {head['orders']:,.0f} |")
    out.append(f"| Weighted AOV (KPI-R-04 / KPI-R-07) | {head['net_revenue'] / max(head['orders'], 1):,.2f} |")
    out.append(f"| Mean of the {head['months']} monthly AOV values (unweighted) | {head['avg_aov']:,.2f} |")
    out.append(f"| Largest category | {head['top_category']} ({head['top_category_share']}% of item revenue) |")
    out.append(f"| Top-20% categories share (KPI-R-11) | {head['top20_share']}% |")
    out.append(f"| Cancelled/unavailable value share (KPI-R-06) | {head['leak_share']}% |")
    out.append(f"| Sellers ranked | {head['sellers']:,} |")
    out.append(f"| Max discount-band mix-shift distance (A-24) | {head['max_mix_shift']} |")
    out.append(f"| Modelled margin band (KPI-P-04) | {head['margin_bands']} |")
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
        "- **Reconciliation is computed, not declared.** Each mart total is compared to a "
        "fresh aggregate over `warehouse.*` inside the same run, so a schema or filter change "
        "cannot leave a stale constant passing."
    )
    out.append(
        "- **The badge audit is a gate, not a note.** `DQ-mart_meta-02` fails if a modelled mart "
        "is not 100% flagged or a real mart has a single flagged row; the DDL CHECKs make the "
        "opposite state unwritable in the first place."
    )
    out.append(
        "- **Modelled margin is a range.** `mart.profitability_category` repeats the same margin "
        "for every category because the A-21 ratio carries no category information. That is the "
        "honest outcome: with no cost data, any per-category ranking would be the assumption "
        "read back. `margin_sensitivity.is_rank_stable = true` everywhere is a property of the "
        "anchor, not evidence about the business."
    )
    out.append(
        "- **Discount bands are synthetic.** Item revenue and AOV inside them are real numbers "
        "grouped by an invented label; the register exists to prove the band methodology and the "
        "mix-shift guard, and no sentence may describe it as observed promotional activity."
    )
    out.append("")

    path = REPORTS_DIR / "04_mart_validation.md"
    path.write_text("\n".join(out) + "\n", encoding="utf-8")
    return str(path)


def main() -> int:
    engine = get_engine()
    run_id = start_run(engine, "mart", "sql/05_marts")
    started = datetime.now(timezone.utc)
    logger.info("run %s started", run_id)

    try:
        run_sql_file(engine, SQL_DIR / "00_ddl" / "05_create_mart_tables.sql", run_id)
        for path in sorted((SQL_DIR / "05_marts").glob("*.sql")):
            run_sql_file(engine, path, run_id)
        register_catalogue(engine)
        # 14-16 = Phase 5 suites; 17+ read the customer marts and belong to run_customers
        for path in sorted((SQL_DIR / "03_tests").glob("1[4-6]_dq_*.sql")):
            run_sql_file(engine, path, run_id)
    except Exception as exc:  # noqa: BLE001 - recorded, re-raised below
        finish_run(engine, run_id, "failed", message=str(exc)[:900])
        logger.exception("mart build failed")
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

    for t in MART_TABLES:
        logger.info("  %-32s %10s rows", t, f"{counts[t]:,}")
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
