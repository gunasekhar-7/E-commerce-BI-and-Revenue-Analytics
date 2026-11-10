"""Build the customer analytics layer: RFM, segments, cohorts, KPI card.

Usage:
    python -m src.pipeline.run_customers

   1. customer mart DDL (idempotent)
   2. truncate customer marts in one statement
   3. freeze the RFM snapshot in meta.parameters (A-12)
   4. RFM, segment summary, cohorts, monthly new/returning, KPI card
   5. register the tables in meta.table_catalogue
   6. run the customer suites (03_tests/17..18)
   7. write reports/05_customer_validation.md

Exit code is 1 if any blocking assertion fails.
"""
from __future__ import annotations

from datetime import datetime, timezone

from sqlalchemy import text

from src.utils.config import REPORTS_DIR, SQL_DIR
from src.utils.db import finish_run, get_engine, register_table, run_sql_file, start_run
from src.utils.logging_config import get_logger

logger = get_logger(__name__)

CUSTOMER_TABLES = [
    "mart.customer_rfm", "mart.rfm_segment_summary", "mart.rfm_segment_m_band",
    "mart.cohort_retention", "mart.cohort_summary", "mart.customer_monthly",
    "mart.customer_summary",
]

CATALOGUE = [
    ("mart", "customer_rfm", "derived", "REAL",
     "one row per customer_unique_id with >=1 delivered order in the window",
     "KPI-C-10..C-14. NTILE(5) with customer_unique_id as documented tie-break (A-13); segment map from (R,F) only (A-14)."),
    ("mart", "rfm_segment_summary", "derived", "REAL",
     "one row per documented segment (10)",
     "KPI-C-14/C-15. Segment revenue reconciles to KPI-R-04."),
    ("mart", "rfm_segment_m_band", "derived", "REAL",
     "one row per (segment, monetary band)",
     "Monetary reported within segments so the 10 labels stay auditable (A-14)."),
    ("mart", "cohort_retention", "derived", "PROXY",
     "cohort month x month index 0..12",
     "Acquisition = first delivered order month (DR-08). Fixed month-0 denominator (A-17); immature cells NULL (A-16); <30 cohorts flagged (A-15)."),
    ("mart", "cohort_summary", "derived", "PROXY",
     "one row per acquisition-proxy cohort month",
     "Cohort size, revenue and m1/m3/m6/m12 milestones, NULL where immature."),
    ("mart", "customer_monthly", "derived", "REAL",
     "one row per month in the window",
     "KPI-C-01/C-02. New = first purchase month, decided over the whole window."),
    ("mart", "customer_summary", "derived", "REAL",
     "one row (the snapshot)",
     "KPI-C-03..C-06, C-09 plus the A-13 F=1 measurement and the A-15 threshold applied."),
]


def table_counts(engine) -> dict[str, int]:
    with engine.connect() as conn:
        return {
            t: conn.execute(text(f"SELECT count(*) FROM {t}")).scalar_one()
            for t in CUSTOMER_TABLES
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
            source_file=None, built_by="src/pipeline/run_customers.py", note=note,
        )


def headline(engine) -> dict:
    with engine.connect() as conn:
        return dict(
            conn.execute(
                text(
                    """
                    SELECT s.snapshot_date, s.window_start, s.window_end, s.customer_count,
                           s.order_count, s.net_revenue, s.orders_per_customer,
                           s.repeat_rate_pct, s.second_order_90d_pct,
                           s.second_order_eligible_customers, s.median_interpurchase_days,
                           s.lapse_rate_pct, s.f1_share_pct, s.min_cohort_size_threshold,
                           (SELECT segment FROM mart.rfm_segment_summary ORDER BY net_revenue DESC LIMIT 1) AS top_segment,
                           (SELECT revenue_share_pct FROM mart.rfm_segment_summary ORDER BY net_revenue DESC LIMIT 1) AS top_segment_share,
                           (SELECT count(*) FROM mart.cohort_summary)                       AS cohorts,
                           (SELECT count(*) FROM mart.cohort_summary WHERE is_below_min_size) AS small_cohorts,
                           (SELECT round(avg(retention_m1_pct), 2) FROM mart.cohort_summary
                            WHERE retention_m1_pct IS NOT NULL)                            AS avg_m1,
                           (SELECT count(*) FROM mart.cohort_retention WHERE NOT is_mature) AS immature_cells
                    FROM mart.customer_summary s
                    """
                )
            ).mappings().one()
        )


def write_report(run_id, counts, checks, elapsed, head) -> str:
    passed = [c for c in checks if c["status"] == "PASS"]
    failed = [c for c in checks if c["status"] == "FAIL"]
    blocking = [c for c in failed if c["severity"] == "blocking"]

    out = ["# Customer Analytics Validation Report\n"]
    out.append("| Field | Value |\n|---|---|")
    out.append(f"| Run ID | `{run_id}` |")
    out.append(f"| Generated | {datetime.now(timezone.utc):%Y-%m-%d %H:%M:%S} UTC |")
    out.append(f"| Snapshot (A-12) | {head['snapshot_date']} |")
    out.append(f"| Window | {head['window_start']} → {head['window_end']} |")
    out.append(f"| Assertions | {len(checks)} |")
    out.append(f"| Passed | {len(passed)} |")
    out.append(f"| Failed | {len(failed)} ({len(blocking)} blocking) |")
    out.append(f"| Build time | {elapsed:.1f}s |")
    out.append("")
    out.append(
        "**Verdict:** "
        + ("blocking assertions failed — the customer layer is not fit for the BI model."
           if blocking else
           "all blocking assertions passed; RFM arithmetic, segment coverage, cohort "
           "denominators and the maturity guard all verified.")
        + "\n"
    )

    out.append("## 1. Loaded tables\n")
    out.append("| Table | Rows |")
    out.append("|---|---:|")
    for t in CUSTOMER_TABLES:
        out.append(f"| `{t}` | {counts[t]:,} |")
    out.append("")

    out.append("## 2. Headline figures\n")
    out.append("| Measure | Value |")
    out.append("|---|---|")
    out.append(f"| Customers with a delivered order (base) | {head['customer_count']:,} |")
    out.append(f"| Delivered orders | {head['order_count']:,} |")
    out.append(f"| Net revenue (KPI-R-04) | {head['net_revenue']:,.2f} |")
    out.append(f"| Orders per customer (C-04) | {head['orders_per_customer']} |")
    out.append(f"| Repeat rate (C-03) | {head['repeat_rate_pct']}% |")
    out.append(f"| Second order within 90 days (C-06) | {head['second_order_90d_pct']}% of {head['second_order_eligible_customers']:,} eligible |")
    out.append(f"| Median inter-purchase (C-05) | {head['median_interpurchase_days']} days |")
    out.append(f"| Lapse proxy (C-09) | {head['lapse_rate_pct']}% |")
    out.append(f"| F=1 share (A-13) | {head['f1_share_pct']}% |")
    out.append(f"| Largest segment | {head['top_segment']} ({head['top_segment_share']}% of revenue) |")
    out.append(f"| Cohorts | {head['cohorts']} ({head['small_cohorts']} below {head['min_cohort_size_threshold']} customers) |")
    out.append(f"| Mean month-1 retention | {head['avg_m1']}% |")
    out.append(f"| Immature cohort cells (NULL by design) | {head['immature_cells']} |")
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
        "- **The retention denominator never moves.** Month *n* is divided by month-0 cohort "
        "size (A-17); re-basing to survivors is the most common way retention charts flatter "
        "later months, and it is structurally impossible here."
    )
    out.append(
        "- **Immature cells are NULL, not zero** (A-16). `DQ-cohort-04` fails in both "
        "directions: a mature blank or an immature value. Zero would render as total churn."
    )
    out.append(
        "- **RFM scores are relative, not absolute.** NTILE(5) splits exact ties by "
        "`customer_unique_id`, so a rebuild is reproducible; adding customers can still move a "
        "bucket boundary. Scores compare customers within this snapshot only."
    )
    out.append(
        "- **The F=1 share is reported, not assumed.** A-13 predicted ~96.9%; the measured "
        "value is above and is stored on the summary card so the tie discussion is auditable."
    )
    out.append("")

    path = REPORTS_DIR / "05_customer_validation.md"
    path.write_text("\n".join(out) + "\n", encoding="utf-8")
    return str(path)


def main() -> int:
    engine = get_engine()
    run_id = start_run(engine, "customer", "sql/06_customers")
    started = datetime.now(timezone.utc)
    logger.info("run %s started", run_id)

    try:
        run_sql_file(engine, SQL_DIR / "00_ddl" / "06_create_customer_mart_tables.sql", run_id)
        for path in sorted((SQL_DIR / "06_customers").glob("*.sql")):
            run_sql_file(engine, path, run_id)
        register_catalogue(engine)
        # 17-18 only: 19_dq_funnel_marts asserts on mart.funnel_*, which run_funnel builds
        # later. Owning it here made the stage fail on a database that had never run the
        # funnel build, which is every fresh clone.
        for path in sorted((SQL_DIR / "03_tests").glob("1[7-8]_dq_*.sql")):
            run_sql_file(engine, path, run_id)
    except Exception as exc:  # noqa: BLE001 - recorded, re-raised below
        finish_run(engine, run_id, "failed", message=str(exc)[:900])
        logger.exception("customer build failed")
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

    for t in CUSTOMER_TABLES:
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
