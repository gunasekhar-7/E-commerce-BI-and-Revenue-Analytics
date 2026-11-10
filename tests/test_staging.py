"""Gate tests for the staging layer.

These read the results of the most recent staging run rather than re-deriving
them, so the test suite is fast and asserts on exactly what the report shows.
"""
from __future__ import annotations

import pytest
from sqlalchemy import text

from src.utils.db import get_engine

engine = get_engine()


def latest_staging_run():
    with engine.connect() as conn:
        return conn.execute(
            text(
                "SELECT run_id FROM meta.pipeline_runs "
                "WHERE stage = 'staging+tests' ORDER BY started_at DESC LIMIT 1"
            )
        ).scalar_one_or_none()


@pytest.fixture(scope="module")
def run_id():
    rid = latest_staging_run()
    if rid is None:
        pytest.skip("no staging run recorded; run `python -m src.pipeline.run_staging` first")
    return rid


def test_suite_is_large_enough(run_id):
    with engine.connect() as conn:
        n = conn.execute(
            text("SELECT count(*) FROM qa.check_results WHERE run_id = :r"),
            {"r": run_id},
        ).scalar_one()
    assert n >= 30, f"only {n} assertions ran; the Phase 3 gate requires 30+"


def test_no_blocking_failures(run_id):
    with engine.connect() as conn:
        failures = conn.execute(
            text(
                "SELECT check_id, table_name, expected, actual FROM qa.check_results "
                "WHERE run_id = :r AND status = 'FAIL' AND severity = 'blocking' "
                "ORDER BY check_id"
            ),
            {"r": run_id},
        ).mappings().all()
    assert not failures, "blocking assertions failed: " + "; ".join(
        f"{f['check_id']} ({f['table_name']}): expected {f['expected']}, got {f['actual']}"
        for f in failures
    )


# The documented disposition of every quarantined row, measured in Phase 3.
# If a new rejection category appears this test fails, forcing a documented decision
# rather than letting a class of rows disappear silently.
EXPECTED_REJECTIONS = {("stg.events", "null user_session"): 162}


def test_quarantine_matches_documented_disposition(run_id):
    with engine.connect() as conn:
        rows = conn.execute(
            text(
                "SELECT source_table, reason, count(*) AS n FROM qa.rejected_rows "
                "WHERE run_id = :r GROUP BY 1, 2"
            ),
            {"r": run_id},
        ).mappings().all()
    observed = {(r["source_table"], r["reason"]): r["n"] for r in rows}
    assert observed == EXPECTED_REJECTIONS, (
        f"quarantine disposition changed: {observed} != {EXPECTED_REJECTIONS}"
    )
    assert all(reason for _, reason in observed), "every quarantined row needs a reason"


@pytest.mark.parametrize(
    "stg_table,raw_table",
    [
        ("orders", "raw.olist_orders"),
        ("order_items", "raw.olist_order_items"),
        ("order_payments", "raw.olist_order_payments"),
        ("customers", "raw.olist_customers"),
        ("products", "raw.olist_products"),
        ("sellers", "raw.olist_sellers"),
    ],
)
def test_volume_matches_raw(stg_table, raw_table):
    with engine.connect() as conn:
        stg_n = conn.execute(text(f"SELECT count(*) FROM stg.{stg_table}")).scalar_one()
        raw_n = conn.execute(text(f"SELECT count(*) FROM {raw_table}")).scalar_one()
    assert stg_n == raw_n


def test_key_tables_populated(run_id):
    """A silently empty derived table would pass every row-level assertion."""
    with engine.connect() as conn:
        counts = {
            t: conn.execute(text(f"SELECT count(*) FROM stg.{t}")).scalar_one()
            for t in ("orders", "order_items", "events", "order_item_price_index")
        }
    empty = [t for t, n in counts.items() if n == 0]
    assert not empty, f"empty staging tables: {empty}"
