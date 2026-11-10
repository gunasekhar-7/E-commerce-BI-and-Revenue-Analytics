"""Build the staging layer and run the data-quality assertion suite.

Usage:
    python -m src.pipeline.run_staging

Order of operations:
   1. staging DDL (idempotent)
   2. ten typed transforms, raw -> stg, with reject routing
   3. the assertion suite, writing to qa.check_results
   4. reports/02_data_quality_report.md

Exit code is 1 if any blocking assertion fails, so CI and the Phase 3 gate can
rely on it.
"""
from __future__ import annotations

from datetime import datetime, timezone

from sqlalchemy import text

from src.utils.config import REPORTS_DIR, SQL_DIR
from src.utils.db import finish_run, get_engine, run_sql_file, start_run
from src.utils.logging_config import get_logger

logger = get_logger(__name__)

STAGING_TABLES = [
    "category_translation", "customers", "sellers", "geolocation_centroid",
    "products", "orders", "order_items", "order_payments", "order_reviews",
    "events", "order_item_price_index",
]

RAW_COUNTERPARTS = {
    "customers": "raw.olist_customers",
    "sellers": "raw.olist_sellers",
    "products": "raw.olist_products",
    "orders": "raw.olist_orders",
    "order_items": "raw.olist_order_items",
    "order_payments": "raw.olist_order_payments",
    "order_reviews": "raw.olist_order_reviews",
    "events": "raw.rees46_events",
    "category_translation": "raw.olist_category_translation",
}


def table_counts(engine) -> dict[str, int]:
    with engine.connect() as conn:
        return {
            t: conn.execute(text(f"SELECT count(*) FROM stg.{t}")).scalar_one()
            for t in STAGING_TABLES
        }


def raw_counts(engine) -> dict[str, int]:
    with engine.connect() as conn:
        return {
            t: conn.execute(text(f"SELECT count(*) FROM {raw}")).scalar_one()
            for t, raw in RAW_COUNTERPARTS.items()
        }


def load_checks(engine, run_id) -> list[dict]:
    with engine.connect() as conn:
        rows = conn.execute(
            text(
                """
                SELECT check_id, table_name, rule_type, severity, expected, actual, status
                FROM qa.check_results
                WHERE run_id = :run_id
                ORDER BY check_id
                """
            ),
            {"run_id": run_id},
        ).mappings().all()
    return [dict(r) for r in rows]


def rejected_count(engine, run_id) -> int:
    with engine.connect() as conn:
        return conn.execute(
            text("SELECT count(*) FROM qa.rejected_rows WHERE run_id = :run_id"),
            {"run_id": run_id},
        ).scalar_one()


def write_report(run_id, counts, raw, checks, rejected, elapsed) -> str:
    passed = [c for c in checks if c["status"] == "PASS"]
    failed = [c for c in checks if c["status"] == "FAIL"]
    blocking_fail = [c for c in failed if c["severity"] == "blocking"]

    out: list[str] = []
    out.append("# Data Quality Report — Staging Layer\n")
    out.append(f"| Field | Value |\n|---|---|")
    out.append(f"| Run ID | `{run_id}` |")
    out.append(f"| Generated | {datetime.now(timezone.utc):%Y-%m-%d %H:%M:%S} UTC |")
    out.append(f"| Assertions | {len(checks)} |")
    out.append(f"| Passed | {len(passed)} |")
    out.append(f"| Failed | {len(failed)} ({len(blocking_fail)} blocking) |")
    out.append(f"| Rows rejected to quarantine | {rejected} |")
    out.append(f"| Staging build time | {elapsed:.1f}s |")
    out.append("")
    out.append(
        "**Verdict:** "
        + ("blocking assertions failed — the warehouse must not be built on this layer."
           if blocking_fail else
           "all blocking assertions passed. Staging is fit to build on.")
        + "\n"
    )

    out.append("## 1. Row counts and reconciliation\n")
    out.append("| Staging table | Rows | Source table | Source rows | Match |")
    out.append("|---|---:|---|---:|:--:|")
    for t in STAGING_TABLES:
        source = RAW_COUNTERPARTS.get(t)
        if source:
            delta = counts[t] - raw[t]
            verdict = "exact" if delta == 0 else f"{delta:+,} (dedupe)"
            out.append(
                f"| `stg.{t}` | {counts[t]:,} | `{source}` | {raw[t]:,} | {verdict} |"
            )
        else:
            out.append(f"| `stg.{t}` | {counts[t]:,} | derived | — | n/a |")
    out.append("")
    out.append(
        "Negative deltas are intentional and come from de-duplication, not from lost rows: "
        "every delta is asserted by a blocking check (`DQ-rev-02`, `DQ-ev-04`) and the "
        "line-level total is reconciled to the cent by `DQ-items-05` and `DQ-biz-02`."
    )
    out.append("")

    if failed:
        out.append("## 2. Failed assertions\n")
        out.append("| Check | Table | Rule | Severity | Expected | Actual |")
        out.append("|---|---|---|---|---|---|")
        for c in failed:
            out.append(
                f"| `{c['check_id']}` | `{c['table_name']}` | {c['rule_type']} | "
                f"**{c['severity']}** | {c['expected']} | {c['actual']} |"
            )
        out.append("")
    else:
        out.append("## 2. Failed assertions\n\nNone.\n")

    out.append("## 3. All assertions\n")
    out.append("| Check | Table | Rule | Severity | Expected | Actual | Status |")
    out.append("|---|---|---|---|---|---|---|")
    for c in checks:
        out.append(
            f"| `{c['check_id']}` | `{c['table_name']}` | {c['rule_type']} | "
            f"{c['severity']} | {c['expected']} | {c['actual']} | {c['status']} |"
        )
    out.append("")

    out.append("## 4. Interpretation notes\n")
    out.append(
        "- **Blocking vs warning.** A blocking failure means a downstream metric would be wrong, "
        "not merely surprising; warnings describe data that is expected but must be disclosed."
    )
    out.append(
        "- **Reject quarantine.** Rows failing a cast or a domain rule are written to "
        "`qa.rejected_rows` with the JSON payload and the reason, never dropped in silence. "
        "A non-zero count here is a finding, not a rounding error."
    )
    out.append(
        "- **`DQ-ev-06` intentionally asserts zero `remove_from_cart` events.** It pins the "
        "measured capability gap (finding F3) so the absence can never quietly become an assumption."
    )
    out.append(
        "- **`DQ-biz-04` measures the price-index fallback share.** KPI-D-01/D-02 were flagged "
        "AT RISK in `docs/06_feasibility_lock.md`; this check converts that risk into a number."
    )
    out.append("")

    path = REPORTS_DIR / "02_data_quality_report.md"
    path.write_text("\n".join(out) + "\n", encoding="utf-8")
    return str(path)


def main() -> int:
    engine = get_engine()
    run_id = start_run(engine, "staging+tests", "sql/02_staging")
    started = datetime.now(timezone.utc)
    logger.info("run %s started", run_id)

    try:
        run_sql_file(engine, SQL_DIR / "00_ddl" / "03_create_staging_tables.sql", run_id)
        for path in sorted((SQL_DIR / "02_staging").glob("*.sql")):
            run_sql_file(engine, path, run_id)

        run_sql_file(engine, SQL_DIR / "03_tests" / "00_create_qa_helpers.sql", run_id)
        # Only the staging suite (05-09); warehouse suites are 10+ and run in
        # run_warehouse.py, after the stars exist.
        for path in sorted((SQL_DIR / "03_tests").glob("0[0-9]_dq_*.sql")):
            run_sql_file(engine, path, run_id)
    except Exception as exc:  # noqa: BLE001 - recorded, re-raised below
        finish_run(engine, run_id, "failed", message=str(exc)[:900])
        logger.exception("staging build failed")
        raise

    elapsed = (datetime.now(timezone.utc) - started).total_seconds()
    counts = table_counts(engine)
    checks = load_checks(engine, run_id)
    rejected = rejected_count(engine, run_id)

    blocking_fail = [c for c in checks if c["status"] == "FAIL" and c["severity"] == "blocking"]
    total_rows = sum(counts.values())

    raw = raw_counts(engine)
    report = write_report(run_id, counts, raw, checks, rejected, elapsed)
    finish_run(
        engine,
        run_id,
        "failed" if blocking_fail else "succeeded",
        rows_affected=total_rows,
        message=f"{len(checks)} checks, {len(blocking_fail)} blocking failures",
    )

    for t in STAGING_TABLES:
        logger.info("  stg.%-24s %10s rows", t, f"{counts[t]:,}")
    logger.info("assertions: %d total, %d failed (%d blocking)",
                len(checks),
                sum(1 for c in checks if c["status"] == "FAIL"),
                len(blocking_fail))
    logger.info("rejected rows: %d", rejected)
    logger.info("report: %s", report)
    logger.info("elapsed: %.1fs", elapsed)

    if blocking_fail:
        for c in blocking_fail:
            logger.error("BLOCKING FAIL %s (%s): %s -> %s",
                         c["check_id"], c["table_name"], c["expected"], c["actual"])
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
