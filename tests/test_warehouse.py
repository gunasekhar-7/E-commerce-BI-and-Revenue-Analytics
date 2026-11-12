"""Gate tests for the star schemas.

These read the latest `warehouse` run's results and re-assert the invariants that
matter most: the grain held, the money reconciled, and the funnel stayed ordered.
"""
from __future__ import annotations

import pytest
from sqlalchemy import text


@pytest.fixture(scope="module")
def run_id(engine):
    with engine.connect() as conn:
        row = conn.execute(
            text(
                "SELECT run_id, status FROM meta.pipeline_runs WHERE stage = 'warehouse' "
                "ORDER BY started_at DESC LIMIT 1"
            )
        ).mappings().one_or_none()
    if row is None:
        pytest.skip("no warehouse run recorded; run `python -m src.pipeline.run_warehouse` first")
    assert row["status"] == "succeeded", f"latest warehouse run status is {row['status']!r}"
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
    assert total > 0, "warehouse run wrote 0 DQ assertions"
    assert not failures, "blocking assertions failed: " + "; ".join(
        f"{f['check_id']} ({f['table_name']}): expected {f['expected']}, got {f['actual']}"
        for f in failures
    )


def test_fact_grain_is_unique(engine):
    with engine.connect() as conn:
        n, uniq = conn.execute(
            text(
                "SELECT count(*), count(DISTINCT (order_id, order_item_id)) "
                "FROM warehouse.fact_sales"
            )
        ).one()
    assert n == uniq


def test_realised_revenue_reconciles_to_staging(engine):
    with engine.connect() as conn:
        fact_sum, stg_sum = conn.execute(
            text(
                """
                SELECT round((SELECT sum(f.price) FROM warehouse.fact_sales f
                              JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
                              WHERE s.status_group = 'realised'), 2),
                       round((SELECT sum(i.price) FROM stg.order_items i
                              JOIN stg.orders o USING (order_id)
                              WHERE o.is_realised), 2)
                """
            )
        ).one()
    assert fact_sum == stg_sum


def test_no_synthetic_rows_in_real_schemas(engine):
    with engine.connect() as conn:
        n = conn.execute(
            text(
                """
                SELECT (SELECT count(*) FROM warehouse.fact_sales WHERE is_synthetic)
                     + (SELECT count(*) FROM warehouse.fact_payments WHERE is_synthetic)
                     + (SELECT count(*) FROM warehouse.fact_reviews WHERE is_synthetic)
                     + (SELECT count(*) FROM funnel.fact_funnel_events WHERE is_synthetic)
                     + (SELECT count(*) FROM funnel.fact_funnel_sessions WHERE is_synthetic)
                """
            )
        ).scalar_one()
    assert n == 0


def test_funnel_stages_are_ordered(engine):
    with engine.connect() as conn:
        purchase, cart, view = conn.execute(
            text(
                "SELECT count(*) FILTER (WHERE has_purchase), "
                "count(*) FILTER (WHERE has_cart), "
                "count(*) FILTER (WHERE has_view) FROM funnel.fact_funnel_sessions"
            )
        ).one()
    assert purchase <= cart <= view


def test_every_star_table_is_catalogued(engine):
    with engine.connect() as conn:
        missing = conn.execute(
            text(
                """
                SELECT a.table_schema || '.' || a.table_name
                FROM information_schema.tables a
                LEFT JOIN meta.table_catalogue c
                       ON c.schema_name = a.table_schema AND c.table_name = a.table_name
                WHERE a.table_schema IN ('warehouse', 'funnel')
                  AND a.table_type = 'BASE TABLE'
                  AND (c.table_name IS NULL OR c.grain_description IS NULL)
                """
            )
        ).scalars().all()
    assert not missing, f"undocumented tables: {missing}"


def test_dim_date_marks_window_and_product_stem_groups(engine):
    with engine.connect() as conn:
        in_win = conn.execute(
            text("SELECT count(*) FROM warehouse.dim_date WHERE is_window_complete")
        ).scalar_one()
        l1, pt = conn.execute(
            text("SELECT count(DISTINCT category_l1), count(DISTINCT category_pt) FROM warehouse.dim_product")
        ).one()
    assert in_win > 0
    assert l1 < pt
