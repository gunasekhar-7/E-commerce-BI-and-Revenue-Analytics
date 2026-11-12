"""Gate tests for the customer layer.

Phase 6's gate is "methodology hand-verified; immature-cohort guard in place", so
these re-assert the method itself: one row per customer, the segment map is a
function, month 0 is 100%, and unpublished cells are NULL.
"""
from __future__ import annotations

import pytest
from sqlalchemy import text


@pytest.fixture(scope="module")
def run_id(engine):
    with engine.connect() as conn:
        row = conn.execute(
            text(
                "SELECT run_id, status FROM meta.pipeline_runs WHERE stage = 'customer' "
                "ORDER BY started_at DESC LIMIT 1"
            )
        ).mappings().one_or_none()
    if row is None:
        pytest.skip("no customer run recorded; run `python -m src.pipeline.run_customers` first")
    assert row["status"] == "succeeded", f"latest customer run status is {row['status']!r}"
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
    assert total > 0, "customer run wrote 0 DQ assertions"
    assert not failures, "blocking assertions failed: " + "; ".join(
        f"{f['check_id']} ({f['table_name']}): expected {f['expected']}, got {f['actual']}"
        for f in failures
    )


def test_base_matches_star_customers(engine):
    with engine.connect() as conn:
        mart, star = conn.execute(
            text(
                """
                SELECT (SELECT count(*) FROM mart.customer_rfm),
                       (SELECT count(DISTINCT f.customer_sk)
                        FROM warehouse.fact_sales f
                        JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
                        JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
                        CROSS JOIN (SELECT max(param_value::date) FILTER (WHERE param_key='analysis_start_date') d0,
                                           max(param_value::date) FILTER (WHERE param_key='analysis_end_date') d1
                                    FROM meta.parameters) w
                        WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1)
                """
            )
        ).one()
    assert mart == star


def test_segment_revenue_reconciles_to_headline(engine):
    with engine.connect() as conn:
        seg_rev, r04 = conn.execute(
            text(
                """
                SELECT (SELECT sum(net_revenue)::numeric(14,2) FROM mart.rfm_segment_summary),
                       (SELECT sum(net_revenue)::numeric(14,2) FROM mart.revenue_monthly)
                """
            )
        ).one()
    assert seg_rev == r04


def test_segment_map_is_a_function_of_r_and_f(engine):
    """Every occupied (R,F) cell maps to one label, and all 10 labels exist.

    Not all 16 cells are occupied: with ~97% one-time buyers, Active x F4-5 is
    nearly empty, so asserting 16 cells would test the data's shape, not the map.
    """
    with engine.connect() as conn:
        ambiguous, segments = conn.execute(
            text(
                """
                SELECT (SELECT count(*) FROM (
                            SELECT r_band, f_band, count(DISTINCT segment) AS labels
                            FROM mart.customer_rfm GROUP BY 1, 2) x
                        WHERE labels <> 1) AS ambiguous,
                       (SELECT count(DISTINCT segment) FROM mart.customer_rfm) AS segments
                """
            )
        ).one()
    assert ambiguous == 0
    assert segments == 10


def test_month_zero_is_one_hundred_pct(engine):
    with engine.connect() as conn:
        bad = conn.execute(
            text(
                "SELECT count(*) FROM mart.cohort_retention "
                "WHERE month_index = 0 AND is_mature AND retention_rate_pct <> 100.00"
            )
        ).scalar_one()
    assert bad == 0


def test_immature_cells_are_null_not_zero(engine):
    with engine.connect() as conn:
        wrong = conn.execute(
            text(
                """
                SELECT count(*) FROM mart.cohort_retention
                WHERE (is_mature AND retention_rate_pct IS NULL)
                   OR (NOT is_mature AND retention_rate_pct IS NOT NULL)
                """
            )
        ).scalar_one()
        immature = conn.execute(
            text("SELECT count(*) FROM mart.cohort_retention WHERE NOT is_mature")
        ).scalar_one()
    assert wrong == 0
    assert immature > 0, "expected some immature cells at the recent edge"


def test_snapshot_is_frozen_and_derived(engine):
    with engine.connect() as conn:
        snap, expected = conn.execute(
            text(
                """
                SELECT (SELECT max(param_value::date) FROM meta.parameters WHERE param_key='rfm_snapshot_date'),
                       (SELECT max(purchase_date) + 1 FROM stg.orders)
                """
            )
        ).one()
    assert snap == expected


def test_cohort_tables_carry_proxy_provenance(engine):
    with engine.connect() as conn:
        bad = conn.execute(
            text(
                """
                SELECT (SELECT count(*) FROM mart.cohort_retention WHERE provenance_tag <> 'PROXY')
                     + (SELECT count(*) FROM mart.cohort_summary   WHERE provenance_tag <> 'PROXY')
                """
            )
        ).scalar_one()
    assert bad == 0
