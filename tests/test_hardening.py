"""Phase 10 hardening gates.

These test invariants that belong to no single layer: the no-join contract between the
two stars, the SQL header convention, and repository hygiene. They are deliberately
static checks over the committed files, so they run without a populated database —
except the claim-marker test, which needs `mart.insight_claim`.
"""
from __future__ import annotations

import re
from pathlib import Path

import pytest
from sqlalchemy import text

from src.utils.config import PROJECT_ROOT, REPORTS_DIR, SQL_DIR

SQL_FILES = sorted(SQL_DIR.rglob("*.sql"))

FUNNEL_FACTS = {"funnel.fact_funnel_sessions", "funnel.fact_funnel_events"}
WAREHOUSE_FACTS = {"warehouse.fact_sales", "warehouse.fact_payments", "warehouse.fact_reviews"}


def statements(path: Path) -> list[str]:
    """Statements with SQL comments stripped, so a comment cannot trip or hide a rule."""
    body = re.sub(r"--[^\n]*", "", path.read_text(encoding="utf-8", errors="replace"))
    return [s for s in body.split(";") if s.strip()]


def tables_in(stmt: str) -> set[str]:
    """Every `schema.table` reference outside comments and single-quoted literals."""
    clean = re.sub(r"'(?:''|[^'])*'", "''", stmt.lower())
    return {
        f"{s}.{t}"
        for s, t in re.findall(r"\b([a-z_][a-z0-9_]*)\s*\.\s*([a-z_][a-z0-9_]*)", clean)
    }


def test_no_statement_joins_a_funnel_fact_to_a_warehouse_fact():
    """ADR-0001: the two subject areas are never joined at fact level.

    A shared conformed calendar is allowed (both stars date-key to `warehouse.dim_date`);
    a join between their *facts* is not, because it would manufacture a relationship
    between two different retailers. Checked per UNION branch: a reconciliation table
    that lists one aggregate per row is a comparison, not a join.
    """
    offenders: list[str] = []
    for path in SQL_FILES:
        if "03_tests" in str(path).replace("\\", "/"):
            continue  # DQ assertions may count rows across both stars; they produce no metric
        for stmt in statements(path):
            for branch in re.split(r"\bunion\b", stmt.lower()):
                if not re.search(r"\bselect\b", branch):
                    continue
                refs = tables_in(branch)
                if (refs & FUNNEL_FACTS) and (refs & WAREHOUSE_FACTS):
                    offenders.append(f"{path}: {' '.join(branch.split())[:120]}")
    assert offenders == [], offenders


def test_funnel_sql_never_reads_a_warehouse_fact():
    """The funnel layer may date-key to the calendar but must not read revenue facts."""
    offenders: list[str] = []
    # Only the funnel layer is constrained here; `06_customers` is star A and legitimately
    # reads warehouse facts.
    for path in sorted((SQL_DIR / "06_funnel").glob("*.sql")):
        for stmt in statements(path):
            low = stmt.lower()
            for fact in WAREHOUSE_FACTS:
                if fact in low:
                    offenders.append(f"{path}: reads {fact}")
    assert offenders == []


def test_every_sql_file_declares_its_file_and_grain():
    missing = []
    for path in SQL_FILES:
        head = "\n".join(path.read_text(encoding="utf-8", errors="replace").splitlines()[:14])
        if not re.search(r"^--\s*File\s*:", head, re.M):
            missing.append(f"{path}: no File header")
        if not re.search(r"^--\s*(Grain|Purpose)\s*:", head, re.M):
            missing.append(f"{path}: no Grain/Purpose header")
    assert missing == []


def test_analytical_sql_library_meets_the_charter_count():
    """Charter §9: >=18 analytical files, each with a business-question header."""
    with_business = [
        p for p in SQL_FILES
        if re.search(r"^--\s*Business\s*:", "\n".join(p.read_text(encoding="utf-8", errors="replace").splitlines()[:14]), re.M)
    ]
    assert len(with_business) >= 18, f"only {len(with_business)} files declare a business question"


def test_production_sql_declares_provenance():
    """Anything that writes data must state REAL / PROXY / MODELLED, not just tests."""
    # DDL creates empty tables and truncates delete rows: neither writes data, so neither
    # carries a provenance tag. Provenance for the resulting tables lives in
    # `meta.table_catalogue` and `docs/07_warehouse_design.md`.
    exempt = ("sql/03_tests", "sql/00_ddl", "00_truncate")
    missing = []
    for path in SQL_FILES:
        rel = str(path).replace("\\", "/")
        if any(e in rel for e in exempt):
            continue
        head = "\n".join(path.read_text(encoding="utf-8", errors="replace").splitlines()[:14])
        if not re.search(r"^--\s*Provenance\s*:", head, re.M):
            missing.append(rel)
    assert missing == []


def test_requirements_are_pinned_with_upper_bounds():
    req = (PROJECT_ROOT / "requirements.txt").read_text(encoding="utf-8")
    lines = [ln.strip() for ln in req.splitlines() if ln.strip() and not ln.strip().startswith("#")]
    assert lines, "requirements.txt is empty"
    unpinned = [ln for ln in lines if not re.search(r"[<>=]=?", ln)]
    no_upper = [ln for ln in lines if "<" not in ln]
    assert unpinned == [], f"unpinned: {unpinned}"
    assert no_upper == [], f"no upper bound: {no_upper}"


def test_compose_binds_postgres_to_loopback_and_requires_a_password():
    """The database must not be reachable from the network on a defaulted password."""
    body = (PROJECT_ROOT / "docker-compose.yml").read_text(encoding="utf-8")
    assert "127.0.0.1:" in body, "postgres port is published on all interfaces"
    assert re.search(r"\$\{POSTGRES_PASSWORD:\?", body), "password has a silent default"
    assert "change_me_locally" not in body


def test_config_refuses_to_run_without_a_password(monkeypatch):
    from src.utils import config

    monkeypatch.delenv("POSTGRES_PASSWORD", raising=False)
    with pytest.raises(RuntimeError, match="POSTGRES_PASSWORD is not set"):
        config.get_settings()


def test_config_escapes_special_characters_in_password(monkeypatch):
    from sqlalchemy.engine import make_url
    from src.utils import config

    secret = "p@ss:w/rd?name#1 2'"
    monkeypatch.setenv("POSTGRES_PASSWORD", secret)
    parsed = make_url(config.get_settings().dsn)
    assert parsed.password == secret


def test_gitignore_covers_secrets_and_data():
    body = (PROJECT_ROOT / ".gitignore").read_text(encoding="utf-8")
    for pattern in (".env", ".venv", "data/raw", "logs/"):
        assert pattern in body, f".gitignore does not cover {pattern}"


def test_document_map_has_no_pending_documents():
    """Phase 10 completes the documentation; the map must not still promise files."""
    body = (PROJECT_ROOT / "docs" / "00_project_charter.md").read_text(encoding="utf-8")
    section = body.split("## 10. Document map")[1].split("## 11.")[0]
    pending = [ln for ln in section.splitlines() if "⏳" in ln]
    assert pending == [], f"documents still pending: {pending}"


def test_every_claim_marker_in_the_executive_report_resolves(engine):
    report = (REPORTS_DIR / "08_executive_report.md").read_text(encoding="utf-8")
    cited = {int(m) for m in re.findall(r"\[C-(\d{2})\]", report)}
    assert cited, "the executive report cites no claims at all"
    with engine.connect() as conn:
        registered = {
            int(row) for row in conn.execute(
                text("SELECT substr(claim_id, 3)::int FROM mart.insight_claim")
            ).scalars()
        }
    assert cited <= registered, f"cited but not registered: {sorted(cited - registered)}"


def test_readme_headline_numbers_are_claim_marked():
    """Charter §8.5: no number in the README that a named query cannot regenerate."""
    body = (PROJECT_ROOT / "README.md").read_text(encoding="utf-8")
    cited = {m for m in re.findall(r"\[C-(\d{2})\]", body)}
    assert len(cited) >= 10, f"README cites only {len(cited)} claims"
