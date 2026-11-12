"""Gate tests for insight traceability.

Phase 9's gate is "every sentence traceable to a query and a provenance tag". These
tests re-check the register and the two published documents directly.
"""
from __future__ import annotations

import re

from sqlalchemy import text

from src.pipeline.run_insights import untraced_blocks
from src.utils.config import PROJECT_ROOT, REPORTS_DIR

REPORT = REPORTS_DIR / "08_executive_report.md"
LIMITS = REPORTS_DIR / "09_data_limitations.md"
MARKER = re.compile(r"\[C-(\d{2})\]")


def claims(engine) -> dict[str, dict]:
    with engine.connect() as conn:
        rows = conn.execute(
            text(
                "SELECT claim_id, finding_id, section, value, provenance, source_object,"
                " source_sql, source_file, verified_value, variance, status"
                " FROM mart.insight_claim"
            )
        ).mappings().all()
    return {r["claim_id"]: dict(r) for r in rows}


def test_every_claim_reproduces_from_its_own_query(engine):
    bad = []
    for cid, c in claims(engine).items():
        with engine.connect() as conn:
            actual = conn.execute(text(c["source_sql"])).scalar()
        if actual is None or abs(float(actual) - float(c["value"])) > 0.005:
            bad.append((cid, c["value"], actual))
    assert bad == []


def test_every_claim_status_is_pass(engine):
    assert all(c["status"] == "PASS" for c in claims(engine).values())


def test_every_cited_object_exists(engine):
    missing = []
    for cid, c in claims(engine).items():
        with engine.connect() as conn:
            n = conn.execute(
                text(
                    "SELECT count(*) FROM information_schema.tables"
                    " WHERE table_schema || '.' || table_name = :o"
                ),
                {"o": c["source_object"]},
            ).scalar_one()
        if not n:
            missing.append(cid)
    assert missing == []


def test_every_cited_file_exists(engine):
    missing = [cid for cid, c in claims(engine).items() if not (PROJECT_ROOT / c["source_file"]).exists()]
    assert missing == []


def test_every_numeric_sentence_carries_a_claim_id():
    bad = [(p.name, line) for p in (REPORT, LIMITS) for line in untraced_blocks(p)]
    assert bad == []


def test_the_traceability_checker_actually_rejects_untraced_numbers(tmp_path):
    """Guard against a checker that passes everything."""
    draft = tmp_path / "draft.md"
    draft.write_text(
        "Revenue rose to 15,373,120.01 in the window.\n\n"
        "Revenue rose to 15,373,120.01 in the window [C-01].\n\n"
        "KPI-P-06 stays blocked, as does REES46.\n",
        encoding="utf-8",
    )
    flagged = untraced_blocks(draft)
    assert len(flagged) == 1
    assert "15,373,120.01" in flagged[0]


def test_every_marker_resolves_and_every_claim_is_used(engine):
    known = set(claims(engine))
    used: set[str] = set()
    for path in (REPORT, LIMITS):
        used.update(f"C-{m}" for m in MARKER.findall(path.read_text(encoding="utf-8")))
    assert sorted(used - known) == []
    assert sorted(known - used) == []


def test_report_has_at_most_five_findings_and_three_recommendations():
    body = REPORT.read_text(encoding="utf-8")
    assert len(re.findall(r"^### ", body, flags=re.M)) == 5
    recs = body.split("## Three recommendations")[1].split("##")[0]
    assert recs.count("\n- ") == 3


def test_blocked_claims_are_marked_blocked_not_zero(engine):
    blocked = [c for c in claims(engine).values() if c["provenance"] == "BLOCKED"]
    assert blocked, "the blocked KPIs must appear in the register"
    assert all(c["status"] == "PASS" for c in blocked)
