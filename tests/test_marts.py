"""Gate tests for the mart layer.

The Phase 5 gate is "all mart totals reconcile to source; every modelled figure
badged", so these tests re-assert both properties independently of the DQ files.
"""
from __future__ import annotations

import pytest
from sqlalchemy import text

WINDOW = """
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
"""


@pytest.fixture(scope="module")
def run_id(engine):
    with engine.connect() as conn:
        row = conn.execute(
            text(
                "SELECT run_id, status FROM meta.pipeline_runs WHERE stage = 'mart' "
                "ORDER BY started_at DESC LIMIT 1"
            )
        ).mappings().one_or_none()
    if row is None:
        pytest.skip("no mart run recorded; run `python -m src.pipeline.run_marts` first")
    assert row["status"] == "succeeded", f"latest mart run status is {row['status']!r}"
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
    assert total > 0, "mart run wrote 0 DQ assertions"
    assert not failures, "blocking assertions failed: " + "; ".join(
        f"{f['check_id']} ({f['table_name']}): expected {f['expected']}, got {f['actual']}"
        for f in failures
    )


def test_mart_revenue_reconciles_to_star(engine):
    with engine.connect() as conn:
        net = conn.execute(
            text(
                f"""
                SELECT (SELECT sum(net_revenue)::numeric(14,2) FROM mart.revenue_monthly),
                       (SELECT sum(f.price + f.freight_value)::numeric(14,2)
                        FROM warehouse.fact_sales f
                        JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
                        JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
                        CROSS JOIN ({WINDOW}) w
                        WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1)
                """
            )
        ).one()
    assert net[0] == net[1]


def test_every_mart_dimension_reconciles(engine):
    """Category, state and seller marts must all equal the same star total."""
    with engine.connect() as conn:
        item, cat, state, seller = conn.execute(
            text(
                f"""
                SELECT (SELECT sum(f.price)::numeric(14,2)
                        FROM warehouse.fact_sales f
                        JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
                        JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
                        CROSS JOIN ({WINDOW}) w
                        WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1),
                       (SELECT sum(item_revenue) FROM mart.revenue_by_category),
                       (SELECT sum(item_revenue) FROM mart.revenue_by_state),
                       (SELECT sum(item_revenue) FROM mart.seller_performance)
                """
            )
        ).one()
    assert item == cat == state == seller


def test_modelled_rows_are_all_badged(engine):
    with engine.connect() as conn:
        bad = conn.execute(
            text(
                """
                SELECT count(*) FROM (
                    SELECT is_synthetic, provenance_tag FROM mart.profitability_category
                    UNION ALL SELECT is_synthetic, provenance_tag FROM mart.margin_sensitivity
                    UNION ALL SELECT is_synthetic, provenance_tag FROM mart.discount_band_summary
                ) x
                WHERE NOT is_synthetic OR provenance_tag <> 'MODELLED'
                """
            )
        ).scalar_one()
    assert bad == 0


def test_real_marts_carry_no_synthetic_rows(engine):
    with engine.connect() as conn:
        bad = conn.execute(
            text(
                """
                SELECT (SELECT count(*) FROM mart.revenue_monthly       WHERE is_synthetic)
                     + (SELECT count(*) FROM mart.revenue_by_category   WHERE is_synthetic)
                     + (SELECT count(*) FROM mart.revenue_by_state      WHERE is_synthetic)
                     + (SELECT count(*) FROM mart.seller_performance    WHERE is_synthetic)
                     + (SELECT count(*) FROM mart.order_status_summary  WHERE is_synthetic)
                     + (SELECT count(*) FROM mart.installment_mix       WHERE is_synthetic)
                """
            )
        ).scalar_one()
    assert bad == 0


def test_margin_formula_and_band_ordering(engine):
    with engine.connect() as conn:
        bad_rows = conn.execute(
            text(
                """
                SELECT count(*) FROM mart.margin_sensitivity
                WHERE NOT (margin_pct_low > margin_pct_central AND margin_pct_central > margin_pct_high)
                """
            )
        ).scalar_one()
        formula = conn.execute(
            text(
                """
                SELECT count(*) FROM mart.profitability_category
                WHERE modelled_cogs <> round(item_revenue * cost_ratio, 2)
                   OR modelled_cogs + modelled_gross_profit <> item_revenue
                """
            )
        ).scalar_one()
    assert bad_rows == 0
    assert formula == 0


def test_discount_bands_cover_all_lines_once(engine):
    with engine.connect() as conn:
        n = conn.execute(text("SELECT count(*) FROM ext.discount_register")).scalar_one()
        lines = conn.execute(text("SELECT count(*) FROM warehouse.fact_sales")).scalar_one()
        bands = conn.execute(text("SELECT count(*) FROM mart.discount_band_summary")).scalar_one()
    assert n == lines
    assert bands == 5
