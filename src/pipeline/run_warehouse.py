"""Build both star schemas and run the warehouse assertion suite.

Usage:
    python -m src.pipeline.run_warehouse

   1. warehouse/funnel/ext DDL (idempotent)
   2. truncate all star tables in one statement
   3. load 7 dimensions, then 3 commercial facts, then the funnel star
   4. register every table in meta.table_catalogue (grain + provenance)
   5. run the warehouse suites (03_tests/1x)
   6. write reports/03_warehouse_validation.md

Exit code is 1 if any blocking assertion fails.
"""
from __future__ import annotations

from datetime import datetime, timezone

from sqlalchemy import text

from src.utils.config import REPORTS_DIR, SQL_DIR
from src.utils.db import finish_run, get_engine, register_table, run_sql_file, start_run
from src.utils.logging_config import get_logger

logger = get_logger(__name__)

WAREHOUSE_TABLES = [
    "warehouse.dim_date", "warehouse.dim_geography", "warehouse.dim_customer",
    "warehouse.dim_product", "warehouse.dim_seller", "warehouse.dim_order_status",
    "warehouse.dim_payment_type", "warehouse.fact_sales", "warehouse.fact_payments",
    "warehouse.fact_reviews", "funnel.dim_product", "funnel.fact_funnel_events",
    "funnel.fact_funnel_sessions",
]

# (schema, table, layer, provenance, grain, note)
CATALOGUE = [
    ("warehouse", "dim_date", "real", "REAL",
     "one row per calendar day, 2016-09..2021-02",
     "Conformed across both stars: funnel facts reference this dimension too."),
    ("warehouse", "dim_geography", "real", "REAL",
     "one row per zip code prefix (19,015)",
     "Mean coordinates; dispersion retained (A-09)."),
    ("warehouse", "dim_customer", "real", "REAL",
     "one row per customer_unique_id (96,096)",
     "Type 1 addresses; person identity per A-05."),
    ("warehouse", "dim_product", "real", "REAL",
     "one row per product (32,951)",
     "Unknown category member used per A-10."),
    ("warehouse", "dim_seller", "real", "REAL", "one row per seller (3,095)", None),
    ("warehouse", "dim_order_status", "real", "REAL",
     "one row per order status (8)",
     "status_group drives realised/lost/in-flight filtering (A-03, A-07)."),
    ("warehouse", "dim_payment_type", "real", "REAL", "one row per payment type (5)", None),
    ("warehouse", "fact_sales", "real", "REAL",
     "one order line (112,650) = one unit (A-06)",
     "Revenue facts. price_index columns are PROXY (A-23)."),
    ("warehouse", "fact_payments", "real", "REAL",
     "one payment record (103,886)",
     "Separate fact because payments are many-per-order. is_valid_installments carries A-48."),
    ("warehouse", "fact_reviews", "real", "REAL",
     "one review (98,410)",
     "Order-level, so not in fact_sales. Latest answer per A-29."),
    ("funnel", "dim_product", "real", "REAL",
     "one row per REES46 product observed in events",
     "Attributes from the latest event; separate id space from warehouse (ADR-0001)."),
    ("funnel", "fact_funnel_events", "real", "REAL",
     "one deduplicated event (884,312)",
     "Behavioural only: no revenue or order value (A-20)."),
    ("funnel", "fact_funnel_sessions", "real", "REAL",
     "one session (488,360)",
     "Three stages, no removal events (F3)."),
    ("ext", "product_cost", "synthetic", "MODELLED",
     "one row per (category, scenario)",
     "Empty until Phase 5; is_synthetic enforced true (ADR-0002, A-21)."),
    ("ext", "discount_register", "synthetic", "MODELLED",
     "one row per order line with a modelled discount",
     "Empty until Phase 5; no discount field exists in Olist (DR-04)."),
]


def table_counts(engine) -> dict[str, int]:
    with engine.connect() as conn:
        return {
            t: conn.execute(text(f"SELECT count(*) FROM {t}")).scalar_one()
            for t in WAREHOUSE_TABLES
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
            source_file=None, built_by="src/pipeline/run_warehouse.py", note=note,
        )


def write_report(run_id, counts, checks, elapsed) -> str:
    passed = [c for c in checks if c["status"] == "PASS"]
    failed = [c for c in checks if c["status"] == "FAIL"]
    blocking = [c for c in failed if c["severity"] == "blocking"]

    out = ["# Warehouse Validation Report — Star Schemas\n"]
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
        + ("blocking assertions failed — the marts must not be built on these stars."
           if blocking else
           "all blocking assertions passed. The stars are fit to build marts on.")
        + "\n"
    )

    out.append("## 1. Loaded tables\n")
    out.append("| Table | Rows | Layer |")
    out.append("|---|---:|---|")
    for t in WAREHOUSE_TABLES:
        layer = "dimension" if ".dim_" in t else "fact"
        out.append(f"| `{t}` | {counts[t]:,} | {layer} |")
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
        "- **Reconciliation, not counting.** Each fact measure is compared to its staging "
        "total to the cent (`DQ-fact_sales-02/03`, `DQ-recon-05`); a row count alone would "
        "not catch a mis-join that duplicates or drops value."
    )
    out.append(
        "- **Grain is enforced twice.** By the primary key and by an explicit uniqueness "
        "assertion, because a star schema that silently changes grain is the most expensive "
        "failure mode in this project."
    )
    out.append(
        "- **`DQ-recon-03` is a governance check, not a data check.** It fails if a physical "
        "table exists in `warehouse` or `funnel` without a declared grain in "
        "`meta.table_catalogue`, so an undocumented table cannot survive a run."
    )
    out.append(
        "- **`ext` tables are intentionally empty.** They are DDL only until Phase 5 populates "
        "them with the documented COGS scenarios and discount register."
    )
    out.append("")

    path = REPORTS_DIR / "03_warehouse_validation.md"
    path.write_text("\n".join(out) + "\n", encoding="utf-8")
    return str(path)


def main() -> int:
    engine = get_engine()
    run_id = start_run(engine, "warehouse", "sql/04_warehouse")
    started = datetime.now(timezone.utc)
    logger.info("run %s started", run_id)

    try:
        run_sql_file(engine, SQL_DIR / "00_ddl" / "04_create_warehouse_tables.sql", run_id)
        for path in sorted((SQL_DIR / "04_warehouse").glob("*.sql")):
            run_sql_file(engine, path, run_id)
        register_catalogue(engine)
        # 1x = warehouse suites only; 14+ belong to run_marts (they read mart.*)
        for path in sorted((SQL_DIR / "03_tests").glob("1[0-3]_dq_*.sql")):
            run_sql_file(engine, path, run_id)
    except Exception as exc:  # noqa: BLE001 - recorded, re-raised below
        finish_run(engine, run_id, "failed", message=str(exc)[:900])
        logger.exception("warehouse build failed")
        raise

    elapsed = (datetime.now(timezone.utc) - started).total_seconds()
    counts = table_counts(engine)
    checks = load_checks(engine, run_id)
    blocking = [c for c in checks if c["status"] == "FAIL" and c["severity"] == "blocking"]

    report = write_report(run_id, counts, checks, elapsed)
    finish_run(
        engine, run_id,
        "failed" if blocking else "succeeded",
        rows_affected=sum(counts.values()),
        message=f"{len(checks)} checks, {len(blocking)} blocking failures",
    )

    for t in WAREHOUSE_TABLES:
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
