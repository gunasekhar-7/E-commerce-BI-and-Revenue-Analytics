"""Gate tests for the semantic layer.

Phase 8's gate is "12+ reconciliations at zero variance". These tests read the
reconciliation table and the model artefacts, and they are deliberately explicit about
what they do not prove: no DAX has been executed (A-60).
"""
from __future__ import annotations

import re

from sqlalchemy import text

from src.pipeline.run_semantic import measure_names
from src.utils.config import PROJECT_ROOT

DAX = PROJECT_ROOT / "powerbi" / "measures.dax"
MODEL = PROJECT_ROOT / "powerbi" / "model.md"


def test_at_least_twelve_reconciliations(engine):
    with engine.connect() as conn:
        n = conn.execute(text("SELECT count(*) FROM mart.bi_reconciliation")).scalar_one()
    assert n >= 12


def test_every_reconciliation_is_at_zero_variance(engine):
    with engine.connect() as conn:
        bad = conn.execute(
            text(
                "SELECT check_key, measure_name, baseline_value, semantic_value, variance "
                "FROM mart.bi_reconciliation WHERE abs(variance) > tolerance OR status <> 'PASS'"
            )
        ).all()
    assert bad == []


def test_both_reconciliation_paths_are_exercised(engine):
    """A mart-vs-mart check is weaker evidence than a star recomputation."""
    with engine.connect() as conn:
        paths = dict(
            conn.execute(
                text("SELECT path, count(*) FROM mart.bi_reconciliation GROUP BY 1")
            ).all()
        )
    assert paths.get("star", 0) >= 6
    assert paths.get("mart", 0) >= 4


def test_measure_library_has_at_least_thirty_measures():
    names = measure_names()
    assert len(names) >= 30
    assert not any(n.startswith("VAR ") for n in names), f"VAR lines leaked into measure list: {names}"
    assert len(set(names)) == len(names), "duplicate measure name"


def test_no_measure_blends_the_two_subject_areas():
    """ADR-0001 at measure level: a measure may read funnel tables or sales tables."""
    blocks = re.split(r"\n(?=(?!VAR\s)[A-Za-z][^/=]*=\s*\n)", DAX.read_text(encoding="utf-8"))
    sales_markers = ("'Sales'", "'Revenue", "'RFM", "'Cohort", "'Customer", "'Profitability", "'Discount", "'Installment", "'Seller")
    funnel_markers = ("'Sessions'", "'Events'", "'Funnel", "'Event Mix'", "'Session Depth'")
    offenders = []
    for block in blocks:
        has_sales = any(m in block for m in sales_markers)
        has_funnel = any(m in block for m in funnel_markers)
        if has_sales and has_funnel:
            offenders.append(block.splitlines()[0])
    assert offenders == []


def test_model_declares_no_cross_subject_relationship():
    spec = MODEL.read_text(encoding="utf-8")
    relationships = [
        line for line in spec.splitlines()
        if line.startswith("| `") and "many-to-one" in line
    ]
    cross = [r for r in relationships if "Funnel" in r and ("Sales" in r or "Revenue" in r or "RFM" in r)]
    assert cross == []
    assert "Date Sales` ↔ `Date Funnel" in spec or "Date Sales` ↔ `Date Funnel` — none" in spec


def test_blocked_kpis_are_surfaced_in_the_model():
    spec = MODEL.read_text(encoding="utf-8")
    assert "A-60" in spec
    assert "NOT verified here" in spec or "NOT verified" in spec
