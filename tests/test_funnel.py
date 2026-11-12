"""Gate tests for the funnel layer.

Phase 7's gate is "monotonicity asserted; proxy disclosed; no cross-source mixing",
so these tests re-check exactly those three things against the built marts rather
than trusting the build's own report.
"""
from __future__ import annotations

import pytest
from sqlalchemy import text


@pytest.fixture(scope="module")
def run_id(engine):
    with engine.connect() as conn:
        row = conn.execute(
            text(
                "SELECT run_id, status FROM meta.pipeline_runs WHERE stage = 'funnel' "
                "ORDER BY started_at DESC LIMIT 1"
            )
        ).mappings().one_or_none()
    if row is None:
        pytest.skip("no funnel run recorded; run `python -m src.pipeline.run_funnel` first")
    assert row["status"] == "succeeded", f"latest funnel run status is {row['status']!r}"
    return row["run_id"]


def test_no_blocking_failures(engine, run_id):
    with engine.connect() as conn:
        total = conn.execute(
            text("SELECT count(*) FROM qa.check_results WHERE run_id = :r"),
            {"r": run_id},
        ).scalar_one()
        failures = conn.execute(
            text(
                "SELECT check_id, table_name, expected, actual FROM qa.check_results "
                "WHERE run_id = :r AND status = 'FAIL' AND severity = 'blocking' "
                "ORDER BY check_id"
            ),
            {"r": run_id},
        ).mappings().all()
    assert total > 0, "funnel run wrote 0 DQ assertions"
    assert not failures, "blocking assertions failed: " + "; ".join(
        f"{f['check_id']} ({f['table_name']}): expected {f['expected']}, got {f['actual']}"
        for f in failures
    )


def test_stage_counts_equal_the_event_star(engine):
    with engine.connect() as conn:
        row = conn.execute(
            text(
                """
                SELECT s.session_count, s.view_sessions, s.cart_sessions, s.purchase_sessions,
                       (SELECT count(*) FROM funnel.fact_funnel_sessions) AS f_all,
                       (SELECT count(*) FILTER (WHERE has_view)     FROM funnel.fact_funnel_sessions) AS f_view,
                       (SELECT count(*) FILTER (WHERE has_cart)     FROM funnel.fact_funnel_sessions) AS f_cart,
                       (SELECT count(*) FILTER (WHERE has_purchase) FROM funnel.fact_funnel_sessions) AS f_pur
                FROM mart.funnel_summary s
                """
            )
        ).mappings().one()
    assert (row["session_count"], row["view_sessions"], row["cart_sessions"], row["purchase_sessions"]) == (
        row["f_all"], row["f_view"], row["f_cart"], row["f_pur"]
    )


def test_funnel_is_monotone(engine):
    with engine.connect() as conn:
        row = conn.execute(
            text(
                "SELECT session_count, view_sessions, cart_sessions, purchase_sessions "
                "FROM mart.funnel_summary"
            )
        ).mappings().one()
    assert row["session_count"] >= row["view_sessions"] >= row["cart_sessions"] >= row["purchase_sessions"]


def test_view_stage_is_not_assumed_to_be_all_sessions(engine):
    """F5/A-54: 2,038 sessions have no view, so a 100% view rate would be a bug."""
    with engine.connect() as conn:
        row = conn.execute(
            text(
                """
                SELECT sessions_without_view,
                       (SELECT count(*) FROM funnel.fact_funnel_sessions WHERE NOT has_view) AS star_gap,
                       view_rate_pct
                FROM mart.funnel_summary
                """
            )
        ).mappings().one()
    assert row["sessions_without_view"] == row["star_gap"]
    assert row["sessions_without_view"] > 0
    assert 0 < row["view_rate_pct"] < 100


def test_daily_and_depth_grains_reconcile_to_the_scorecard(engine):
    with engine.connect() as conn:
        row = conn.execute(
            text(
                """
                SELECT (SELECT sum(sessions) FROM mart.funnel_daily)            AS daily,
                       (SELECT sum(sessions) FROM mart.funnel_session_depth)    AS depth,
                       (SELECT session_count FROM mart.funnel_summary)          AS total
                """
            )
        ).mappings().one()
    assert row["daily"] == row["total"]
    assert row["depth"] == row["total"]


def test_user_type_split_partitions_sessions(engine):
    """Two types plus the 214 multi-user sessions excluded by design (A-56)."""
    with engine.connect() as conn:
        row = conn.execute(
            text(
                """
                SELECT sum(sessions) AS split,
                       count(*)     AS types,
                       (SELECT session_count FROM mart.funnel_summary)                AS total,
                       (SELECT sessions_with_multiple_users FROM mart.funnel_summary) AS excluded
                FROM mart.funnel_user_type
                """
            )
        ).mappings().one()
    assert row["types"] == 2
    assert row["excluded"] == 214
    assert row["split"] + row["excluded"] == row["total"]


def test_no_funnel_object_references_a_warehouse_fact(engine):
    """ADR-0001 as a catalogue fact, not a convention."""
    with engine.connect() as conn:
        violations = conn.execute(
            text(
                """
                SELECT count(*)
                FROM pg_constraint con
                JOIN pg_class src     ON src.oid = con.conrelid
                JOIN pg_namespace s_n ON s_n.oid = src.relnamespace
                JOIN pg_class tgt     ON tgt.oid = con.confrelid
                JOIN pg_namespace t_n ON t_n.oid = tgt.relnamespace
                WHERE con.contype = 'f'
                  AND s_n.nspname IN ('mart', 'funnel')
                  AND t_n.nspname = 'warehouse'
                  AND tgt.relname LIKE 'fact%'
                """
            )
        ).scalar_one()
    assert violations == 0


def test_funnel_marts_carry_no_money_columns(engine):
    with engine.connect() as conn:
        cols = conn.execute(
            text(
                """
                SELECT column_name, table_name
                FROM information_schema.columns
                WHERE table_schema = 'mart' AND table_name LIKE 'funnel%'
                  AND column_name ~ '(revenue|aov|gmv|profit|margin|order_value|currency)'
                """
            )
        ).all()
    assert cols == []


def test_blocked_kpis_are_named_not_zeroed(engine):
    with engine.connect() as conn:
        row = conn.execute(
            text("SELECT stage_count, blocked_kpis FROM mart.funnel_summary")
        ).mappings().one()
    assert row["stage_count"] == 3
    assert "KPI-F-05" in row["blocked_kpis"]
    assert "KPI-F-09" in row["blocked_kpis"]


def test_price_bands_partition_priced_sessions(engine):
    with engine.connect() as conn:
        row = conn.execute(
            text(
                """
                SELECT count(*) AS bands, sum(sessions) AS banded,
                       (SELECT count(*) FROM funnel.fact_funnel_sessions WHERE max_price IS NOT NULL) AS priced
                FROM mart.funnel_price_band
                """
            )
        ).mappings().one()
    assert row["bands"] == 5
    assert row["banded"] == row["priced"]
