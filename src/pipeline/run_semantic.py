"""Build and verify the semantic-layer reconciliation table (Phase 8).

Usage:
    python -m src.pipeline.run_semantic

   1. reconciliation DDL (idempotent)
   2. truncate and rebuild mart.bi_reconciliation — one row per measure, with its
      DAX text, its SQL twin, the governed baseline and the recomputed value
   3. register the table in meta.table_catalogue
   4. write reports/07_semantic_validation.md

Exit code is 1 if any reconciliation shows non-zero variance.

What this does NOT do: execute DAX. Power BI Desktop is not installed on the build
machine, so the measure definitions in powerbi/measures.dax are reconciled through
their SQL twins (A-60). The report says so rather than implying the DAX ran.
"""
from __future__ import annotations

import re
from datetime import datetime, timezone

from sqlalchemy import text

from src.utils.config import PROJECT_ROOT, REPORTS_DIR, SQL_DIR
from src.utils.db import finish_run, get_engine, register_table, run_sql_file, start_run
from src.utils.logging_config import get_logger

logger = get_logger(__name__)

DAX_FILE = PROJECT_ROOT / "powerbi" / "measures.dax"
MODEL_FILE = PROJECT_ROOT / "powerbi" / "model.md"


def measure_names() -> list[str]:
    """Measure headers in the .dax library look like `Name =` at column 0."""
    if not DAX_FILE.exists():
        return []
    return [
        line.split("=")[0].strip()
        for line in DAX_FILE.read_text(encoding="utf-8").splitlines()
        if re.match(r"^(?!VAR\s)[A-Za-z][^/=]*=\s*$", line)
    ]


def rows(engine) -> list[dict]:
    with engine.connect() as conn:
        return [
            dict(r)
            for r in conn.execute(
                text(
                    "SELECT check_key, page, pillar, measure_name, path, baseline_source,"
                    " baseline_value, semantic_value, variance, tolerance, status"
                    " FROM mart.bi_reconciliation ORDER BY page, check_key"
                )
            ).mappings().all()
        ]


def write_report(run_id, data, elapsed, names) -> str:
    passed = [r for r in data if r["status"] == "PASS"]
    failed = [r for r in data if r["status"] == "FAIL"]

    out = ["# Semantic Layer Validation Report\n"]
    out.append("| Field | Value |\n|---|---|")
    out.append(f"| Run ID | `{run_id}` |")
    out.append(f"| Generated | {datetime.now(timezone.utc):%Y-%m-%d %H:%M:%S} UTC |")
    out.append(f"| Reconciliations | {len(data)} |")
    out.append(f"| At zero variance | {len(passed)} |")
    out.append(f"| Failing | {len(failed)} |")
    out.append(f"| DAX measures in library | {len(names)} |")
    out.append(f"| Build time | {elapsed:.1f}s |")
    out.append("")
    out.append(
        "**Verdict:** "
        + ("reconciliation failed — a measure does not match its governed mart, so the "
           "dashboard must not be published from this build."
           if failed else
           "every measure reconciles to its governed baseline at zero variance. The DAX "
           "text itself has NOT been executed: Power BI Desktop is not installed on this "
           "machine (A-60), so the DAX-to-SQL comparison is a pre-flight over the SQL "
           "twin, not a runtime check inside the model.")
        + "\n"
    )

    out.append("## 1. Reconciliations\n")
    out.append("| Check | Page | Pillar | Measure | Path | Baseline source | Baseline | Semantic | Variance | Status |")
    out.append("|---|---|---|---|---|---|---:|---:|---:|---|")
    for r in data:
        out.append(
            f"| `{r['check_key']}` | {r['page']} | {r['pillar']} | {r['measure_name']} | "
            f"{r['path']} | `{r['baseline_source']}` | {r['baseline_value']:,} | "
            f"{r['semantic_value']:,} | {r['variance']} | {r['status']} |"
        )
    out.append("")

    if failed:
        out.append("## 2. Failures\n")
        out.append("| Check | Measure | Baseline | Semantic | Variance | Tolerance |")
        out.append("|---|---|---:|---:|---:|---:|")
        for r in failed:
            out.append(
                f"| `{r['check_key']}` | {r['measure_name']} | {r['baseline_value']:,} | "
                f"{r['semantic_value']:,} | {r['variance']} | {r['tolerance']} |"
            )
        out.append("")
    else:
        out.append("## 2. Failures\n\nNone — variance is 0.0000 on all checks.\n")

    out.append("## 3. Paths exercised\n")
    out.append("| Path | Meaning | Checks |")
    out.append("|---|---|---:|")
    out.append(f"| `star` | recomputed from the fact tables, which is what a DAX measure over the model does | "
               f"{len([r for r in data if r['path'] == 'star'])} |")
    out.append(f"| `mart` | re-aggregated from the presentation table with a different expression | "
               f"{len([r for r in data if r['path'] == 'mart'])} |")
    out.append("")

    out.append("## 4. Measure library\n")
    out.append(f"`powerbi/measures.dax` defines **{len(names)}** measures across the Revenue, "
               "Customer, Profitability, Discount, Funnel and Governance folders.")
    out.append("")
    out.append("```text")
    for n in names:
        out.append(n)
    out.append("```")
    out.append("")

    out.append("## 5. Limitations\n")
    out.append(
        "- **DAX has not run.** No Power BI Desktop on this machine, and no DAX engine is "
        "available in Python. Calling this a *DAX-to-SQL* reconciliation would overstate "
        "what was verified; it is a reconciliation of each measure's **SQL twin** against "
        "the governed mart, with the DAX text stored beside it for the Desktop pass."
    )
    out.append(
        "- **Model is a specification, not a .pbix.** `powerbi/model.md` lists every table, "
        "relationship and hidden column. It has not been opened in Desktop."
    )
    out.append(
        "- **RLS is documented, not tested.** The role exists on paper only; enabling it "
        "would make the published numbers unverifiable by a reviewer."
    )
    out.append("")

    path = REPORTS_DIR / "07_semantic_validation.md"
    path.write_text("\n".join(out) + "\n", encoding="utf-8")
    return str(path)


def main() -> int:
    engine = get_engine()
    run_id = start_run(engine, "semantic", "sql/07_semantic")
    started = datetime.now(timezone.utc)
    logger.info("run %s started", run_id)

    try:
        try:
            run_sql_file(engine, SQL_DIR / "00_ddl" / "08_create_bi_reconciliation.sql", run_id)
            with engine.begin() as conn:
                conn.execute(text("TRUNCATE mart.bi_reconciliation"))
            for path in sorted((SQL_DIR / "07_semantic").glob("*.sql")):
                run_sql_file(engine, path, run_id)
            register_table(
                engine, "mart", "bi_reconciliation", "derived", "REAL",
                "one row per semantic-layer measure",
                source_file="sql/07_semantic/01_build_bi_reconciliation.sql",
                built_by="src/pipeline/run_semantic.py",
                note="Phase 8 gate: baseline vs recomputed value, zero variance required. DAX text carried per row (A-60).",
            )
        except Exception as exc:  # noqa: BLE001 - recorded, re-raised below
            finish_run(engine, run_id, "failed", message=str(exc)[:900])
            logger.exception("semantic build failed")
            raise

        elapsed = (datetime.now(timezone.utc) - started).total_seconds()
        data = rows(engine)
        names = measure_names()
        failed = [r for r in data if r["status"] == "FAIL"]
        report = write_report(run_id, data, elapsed, names)

        finish_run(
            engine, run_id,
            "failed" if failed else "succeeded",
            rows_affected=len(data),
            message=f"{len(data)} reconciliations, {len(failed)} failing",
        )
    finally:
        engine.dispose()

    for r in data:
        logger.info("  %-10s %-38s %14s vs %14s  %s",
                    r["check_key"], r["measure_name"][:38],
                    f"{r['baseline_value']:,}", f"{r['semantic_value']:,}", r["status"])
    logger.info("reconciliations: %d total, %d failing", len(data), len(failed))
    logger.info("measures in library: %d", len(names))
    logger.info("report: %s", report)
    logger.info("elapsed: %.1fs", elapsed)

    if failed:
        for r in failed:
            logger.error("FAIL %s (%s): %s vs %s", r["measure_name"], r["check_key"],
                         r["baseline_value"], r["semantic_value"])
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
