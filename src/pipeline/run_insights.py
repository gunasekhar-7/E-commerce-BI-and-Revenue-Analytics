"""Verify the insight register and the report traceability (Phase 9).

Usage:
    python -m src.pipeline.run_insights

   1. insight register DDL (idempotent)
   2. reload mart.insight_claim (25 claims, each with its query and provenance)
   3. re-execute every claim's source_sql and record verified_value / variance / status
   4. check the cited object exists in the database and the cited file exists on disk
   5. check report traceability: every numeric sentence carries a [C-xx] marker, every
      marker resolves, every claim is used
   6. write reports/10_insight_validation.md

Exit code is 1 if any claim fails to reproduce, or traceability is broken.

This is the Phase 9 gate: "every sentence traceable to a query and a provenance tag".
"""
from __future__ import annotations

import re
from datetime import datetime, timezone
from pathlib import Path

from sqlalchemy import text

from src.utils.config import PROJECT_ROOT, REPORTS_DIR, SQL_DIR
from src.utils.db import finish_run, get_engine, register_table, run_sql_file, start_run
from src.utils.logging_config import get_logger

logger = get_logger(__name__)

TRACED_FILES = [
    REPORTS_DIR / "08_executive_report.md",
    REPORTS_DIR / "09_data_limitations.md",
]

MARKER = re.compile(r"\[C-(\d{2})\]")
HAS_DIGIT = re.compile(r"\d")
SKIP_PREFIXES = ("#", "|", ">", "```")
# Identifiers and code spans are not quantities: KPI-P-06 is a name, not a number.
# The hyphen matters: KPI-P-06 has a letter segment between the prefix and the digits.
IDENT = re.compile(r"\b[A-Z]{1,4}-[A-Za-z0-9_.\-]*\d[A-Za-z0-9_.\-]*|\bREES46\b")
CODE = re.compile(r"`[^`]*`")


def untraced_blocks(path: Path) -> list[str]:
    """Prose paragraphs that state a quantity but cite no claim.

    Checked per paragraph, not per line: markdown wraps a sentence across lines, and the
    claim marker may sit at the end of the wrap. Headings, tables and blockquotes are
    metadata and are not checked.
    """
    bad: list[str] = []
    buf: list[str] = []

    def flush() -> None:
        if not buf:
            return
        block = " ".join(buf)
        buf.clear()
        stripped = CODE.sub("", block)
        stripped = IDENT.sub("", stripped)
        if HAS_DIGIT.search(stripped) and not MARKER.search(block):
            bad.append(" ".join(block.split())[:200])

    for line in path.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if not s or s.startswith(SKIP_PREFIXES):
            flush()
            continue
        buf.append(s)
    flush()
    return bad


def main() -> int:
    engine = get_engine()
    run_id = start_run(engine, "insight", "sql/08_insights")
    started = datetime.now(timezone.utc)
    logger.info("run %s started", run_id)

    try:
        try:
            run_sql_file(engine, SQL_DIR / "00_ddl" / "09_create_insight_register.sql", run_id)
            with engine.begin() as conn:
                conn.execute(text("TRUNCATE mart.insight_claim"))
            for path in sorted((SQL_DIR / "08_insights").glob("*.sql")):
                run_sql_file(engine, path, run_id)
            register_table(
                engine, "mart", "insight_claim", "derived", "REAL",
                "one row per published claim",
                source_file="sql/08_insights/01_build_insight_register.sql",
                built_by="src/pipeline/run_insights.py",
                note="Phase 9 gate: value re-executed from source_sql; report sentences carry claim ids (A-61).",
            )

            with engine.connect() as conn:
                claims = [
                    dict(r)
                    for r in conn.execute(
                        text(
                            "SELECT claim_id, finding_id, section, statement, value, unit, kpi_id,"
                            " provenance, source_object, source_sql, source_file"
                            " FROM mart.insight_claim ORDER BY claim_id"
                        )
                    ).mappings().all()
                ]

            # 3. reproduce every value from its own query
            results = []
            for c in claims:
                try:
                    with engine.connect() as conn:
                        actual = conn.execute(text(c["source_sql"])).scalar()
                    actual = float(actual) if actual is not None else float("nan")
                    variance = round(actual - float(c["value"]), 4)
                    status = "PASS" if abs(variance) <= 0.005 else "FAIL"
                except Exception as exc:  # noqa: BLE001 - recorded per claim
                    actual, variance, status = float("nan"), float("nan"), "FAIL"
                    logger.error("claim %s query failed: %s", c["claim_id"], exc)
                results.append({**c, "verified": actual, "variance": variance, "status": status})
                with engine.begin() as conn:
                    conn.execute(
                        text(
                            "UPDATE mart.insight_claim SET verified_value = :v, variance = :d,"
                            " status = :s WHERE claim_id = :c"
                        ),
                        {"v": None if actual != actual else actual,
                         "d": None if variance != variance else variance,
                         "s": status, "c": c["claim_id"]},
                    )

            # 4. cited object and file must exist
            object_missing, file_missing = [], []
            for c in results:
                with engine.connect() as conn:
                    exists = conn.execute(
                        text(
                            "SELECT count(*) FROM information_schema.tables"
                            " WHERE table_schema || '.' || table_name = :o"
                        ),
                        {"o": c["source_object"]},
                    ).scalar_one()
                if not exists:
                    object_missing.append(c["claim_id"])
                if not (PROJECT_ROOT / c["source_file"]).exists():
                    file_missing.append(c["claim_id"])

            # 5. traceability
            used: set[str] = set()
            untraced: list[tuple[str, str]] = []
            for p in TRACED_FILES:
                text_body = p.read_text(encoding="utf-8")
                used.update(f"C-{m}" for m in MARKER.findall(text_body))
                untraced.extend((p.name, line) for line in untraced_blocks(p))
            known = {c["claim_id"] for c in results}
            unknown = sorted(used - known)
            unused = sorted(known - used)

            failed = [r for r in results if r["status"] == "FAIL"]
            findings = len({r["finding_id"] for r in results})
            ok = not (failed or object_missing or file_missing or untraced or unknown or unused)

            out = ["# Insight Traceability Report\n"]
            out.append("| Field | Value |\n|---|---|")
            out.append(f"| Run ID | `{run_id}` |")
            out.append(f"| Generated | {datetime.now(timezone.utc):%Y-%m-%d %H:%M:%S} UTC |")
            out.append(f"| Claims | {len(results)} |")
            out.append(f"| Reproduced exactly | {len(results) - len(failed)} |")
            out.append(f"| Findings | {findings} |")
            out.append(f"| Markers in reports | {len(used)} |")
            out.append(f"| Untraced numeric lines | {len(untraced)} |")
            out.append("")
            out.append(
                "**Verdict:** "
                + ("traceability holds — every published number re-executes from its cited "
                   "query, every numeric sentence in the report carries a claim id, and every "
                   "claim is used." if ok else
                   "traceability broken — see the sections below; the report must not be published.")
                + "\n"
            )

            out.append("## 1. Claims\n")
            out.append("| Claim | Finding | Section | Value | Unit | Verified | Var | Provenance | KPI | Source |")
            out.append("|---|---|---|---:|---|---:|---:|---|---|---|")
            for r in results:
                out.append(
                    f"| `{r['claim_id']}` | {r['finding_id']} | {r['section']} | {r['value']:,} | "
                    f"{r['unit']} | {r['verified']:,} | {r['variance']} | {r['provenance']} | "
                    f"{r['kpi_id']} | `{r['source_object']}` |"
                )
            out.append("")

            out.append("## 2. Problems\n")
            problems = [
                ("Claims that do not reproduce", [r["claim_id"] for r in failed]),
                ("Cited objects missing", object_missing),
                ("Cited files missing", file_missing),
                ("Markers with no claim", unknown),
                ("Claims never used in a report", unused),
            ]
            if any(v for _, v in problems):
                for label, vals in problems:
                    if vals:
                        out.append(f"- **{label}:** {', '.join(vals)}")
            else:
                out.append("None.\n")
            if untraced:
                out.append("\n**Numeric lines without a claim id**\n")
                for fname, line in untraced[:20]:
                    out.append(f"- `{fname}`: {line[:160]}")
            out.append("")

            out.append("## 3. Provenance mix\n")
            out.append("| Provenance | Claims |")
            out.append("|---|---:|")
            for prov, n in sorted(
                (p, sum(1 for r in results if r["provenance"] == p))
                for p in {r["provenance"] for r in results}
            ):
                out.append(f"| {prov} | {n} |")
            out.append("")

            path = REPORTS_DIR / "10_insight_validation.md"
            path.write_text("\n".join(out) + "\n", encoding="utf-8")
        except Exception as exc:  # noqa: BLE001 - recorded, re-raised below
            finish_run(engine, run_id, "failed", message=str(exc)[:900])
            logger.exception("insight build failed")
            raise

        elapsed = (datetime.now(timezone.utc) - started).total_seconds()
        finish_run(
            engine, run_id,
            "failed" if not ok else "succeeded",
            rows_affected=len(results),
            message=f"{len(results)} claims, {len(failed)} failed, {len(untraced)} untraced lines",
        )
    finally:
        engine.dispose()

    logger.info("claims: %d, failed: %d, untraced lines: %d", len(results), len(failed), len(untraced))
    logger.info("report: %s (%.1fs)", path, elapsed)
    for r in failed:
        logger.error("CLAIM FAIL %s: value %s vs verified %s", r["claim_id"], r["value"], r["verified"])
    if not ok:
        logger.error("traceability broken; see %s", path)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
