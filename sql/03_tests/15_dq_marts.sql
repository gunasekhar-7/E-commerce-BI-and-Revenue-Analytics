-- =============================================================================
-- File:      sql/03_tests/15_dq_marts.sql
-- Purpose:   15 assertions proving every mart total reconciles to the star schema
-- Notes:     The gate for Phase 5 is "all mart totals reconcile to source", so
--            these compare against warehouse.* recomputed in the same transaction,
--            never against hard-coded constants that a schema change would miss.
-- =============================================================================

CREATE OR REPLACE TEMP VIEW v_window AS
SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
       max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
FROM meta.parameters;

-- ------------------------------------------------------------- revenue_monthly --
WITH star AS (
    SELECT coalesce(sum(f.price + f.freight_value), 0)::numeric(14,2) AS net,
           coalesce(sum(f.price), 0)::numeric(14,2)                   AS item,
           coalesce(sum(f.freight_value), 0)::numeric(14,2)           AS freight,
           count(DISTINCT f.order_id)                                 AS orders
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN v_window w
    WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1
),
mart AS (
    SELECT sum(net_revenue)::numeric(14,2)  AS net,
           sum(gross_item_revenue)::numeric(14,2) AS item,
           sum(freight_revenue)::numeric(14,2)    AS freight,
           sum(order_count)                        AS orders
    FROM mart.revenue_monthly
)
SELECT qa.record('DQ-mart_rev-01', 'mart.revenue_monthly', 'reconciliation', 'blocking',
                 'monthly net revenue sums to realised revenue in the window',
                 mart.net || ' vs ' || star.net, mart.net = star.net)
FROM star, mart;

WITH star AS (
    SELECT sum(f.price)::numeric(14,2) AS item, sum(f.freight_value)::numeric(14,2) AS freight
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN v_window w
    WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1
),
mart AS (
    SELECT sum(gross_item_revenue)::numeric(14,2) AS item, sum(freight_revenue)::numeric(14,2) AS freight
    FROM mart.revenue_monthly
)
SELECT qa.record('DQ-mart_rev-02', 'mart.revenue_monthly', 'reconciliation', 'blocking',
                 'item and freight components each reconcile separately',
                 'item ' || mart.item || '/' || star.item || ', freight ' || mart.freight || '/' || star.freight,
                 mart.item = star.item AND mart.freight = star.freight)
FROM star, mart;

WITH star AS (
    SELECT count(DISTINCT f.order_id) AS orders
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN v_window w
    WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1
),
mart AS (SELECT sum(order_count) AS orders FROM mart.revenue_monthly)
SELECT qa.record('DQ-mart_rev-03', 'mart.revenue_monthly', 'reconciliation', 'blocking',
                 'monthly order counts sum to distinct realised orders (no fan-out)',
                 mart.orders || ' vs ' || star.orders, mart.orders = star.orders)
FROM star, mart;

-- ----------------------------------------------------------- revenue_by_category --
WITH star AS (
    SELECT sum(f.price)::numeric(14,2) AS item
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN v_window w
    WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1
),
mart AS (SELECT sum(item_revenue)::numeric(14,2) AS item FROM mart.revenue_by_category)
SELECT qa.record('DQ-mart_cat-01', 'mart.revenue_by_category', 'reconciliation', 'blocking',
                 'category item revenue sums to the star', mart.item || ' vs ' || star.item,
                 mart.item = star.item) FROM star, mart;

WITH m AS (
    SELECT (SELECT count(*) FROM (
                SELECT cumulative_share_pct,
                       lag(cumulative_share_pct) OVER (ORDER BY revenue_rank) AS prev
                FROM mart.revenue_by_category
            ) x
            WHERE prev IS NOT NULL AND cumulative_share_pct < prev) AS not_monotone,
           (SELECT cumulative_share_pct FROM mart.revenue_by_category
            ORDER BY revenue_rank DESC LIMIT 1) AS last_share
)
SELECT qa.record('DQ-mart_cat-02', 'mart.revenue_by_category', 'business_rule', 'blocking',
                 'cumulative share rises monotonically to 100%',
                 m.not_monotone || ' regressions, final ' || m.last_share || '%',
                 m.not_monotone = 0 AND m.last_share BETWEEN 99.99 AND 100.01) FROM m;

-- -------------------------------------------------------------- revenue_by_state --
WITH star AS (
    SELECT sum(f.price)::numeric(14,2) AS item
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN v_window w
    WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1
),
mart AS (SELECT sum(item_revenue)::numeric(14,2) AS item FROM mart.revenue_by_state)
SELECT qa.record('DQ-mart_state-01', 'mart.revenue_by_state', 'reconciliation', 'blocking',
                 'state item revenue sums to the star', mart.item || ' vs ' || star.item,
                 mart.item = star.item) FROM star, mart;

-- ----------------------------------------------------------- seller_performance --
WITH star AS (
    SELECT sum(f.price)::numeric(14,2) AS item
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN v_window w
    WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1
),
mart AS (SELECT sum(item_revenue)::numeric(14,2) AS item FROM mart.seller_performance)
SELECT qa.record('DQ-mart_seller-01', 'mart.seller_performance', 'reconciliation', 'blocking',
                 'seller item revenue sums to the star', mart.item || ' vs ' || star.item,
                 mart.item = star.item) FROM star, mart;

-- --------------------------------------------------------- order_status_summary --
WITH star AS (
    SELECT sum(f.price + f.freight_value)::numeric(14,2) AS value
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN v_window w
    WHERE d.full_date BETWEEN w.d0 AND w.d1
),
mart AS (SELECT sum(order_value)::numeric(14,2) AS value FROM mart.order_status_summary)
SELECT qa.record('DQ-mart_status-01', 'mart.order_status_summary', 'reconciliation', 'blocking',
                 'all statuses together reconcile to total known order value',
                 mart.value || ' vs ' || star.value, mart.value = star.value) FROM star, mart;

-- -------------------------------------------------------------- installment_mix --
WITH star AS (
    SELECT sum(f.price + f.freight_value)::numeric(14,2) AS net
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN v_window w
    WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1
),
mart AS (SELECT sum(net_revenue)::numeric(14,2) AS net FROM mart.installment_mix)
SELECT qa.record('DQ-mart_inst-01', 'mart.installment_mix', 'reconciliation', 'blocking',
                 'installment bands cover realised revenue exactly once',
                 mart.net || ' vs ' || star.net, mart.net = star.net) FROM star, mart;

-- ------------------------------------------------------ profitability_category --
WITH m AS (
    SELECT count(*) AS bad_rows
    FROM mart.profitability_category
    WHERE modelled_cogs <> round(item_revenue * cost_ratio, 2)
       OR modelled_gross_profit <> round(item_revenue * (1 - cost_ratio), 2)
       OR margin_pct <> round((1 - cost_ratio) * 100, 2)
)
SELECT qa.record('DQ-mart_prof-01', 'mart.profitability_category', 'business_rule', 'blocking',
                 'COGS, gross profit and margin follow KPI-P-01..P-03 exactly',
                 m.bad_rows || ' rows break the formula', m.bad_rows = 0) FROM m;

WITH m AS (
    SELECT count(*) AS incomplete
    FROM (
        SELECT category_en FROM mart.profitability_category
        GROUP BY category_en HAVING count(DISTINCT scenario) <> 3
    ) x
)
SELECT qa.record('DQ-mart_prof-02', 'mart.profitability_category', 'completeness', 'blocking',
                 'every category is modelled under all three scenarios',
                 m.incomplete || ' categories incomplete', m.incomplete = 0) FROM m;

-- --------------------------------------------------------- margin_sensitivity --
WITH m AS (
    SELECT count(*) AS bad
    FROM mart.margin_sensitivity
    -- scenario 'low' means LOW cost, therefore the HIGHEST margin
    WHERE NOT (margin_pct_low > margin_pct_central AND margin_pct_central > margin_pct_high)
       OR margin_spread_pct <> margin_pct_low - margin_pct_high
)
SELECT qa.record('DQ-mart_sens-01', 'mart.margin_sensitivity', 'business_rule', 'blocking',
                 'margin(low cost) > margin(central) > margin(high cost), spread = low - high (KPI-P-04)',
                 m.bad || ' rows inconsistent', m.bad = 0) FROM m;

-- -------------------------------------------------- discount_band_summary -----
WITH star AS (
    SELECT sum(f.price)::numeric(14,2) AS item
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN v_window w
    WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1
),
mart AS (
    SELECT sum(item_revenue)::numeric(14,2) AS item, count(*) AS bands
    FROM mart.discount_band_summary
)
SELECT qa.record('DQ-mart_disc-01', 'mart.discount_band_summary', 'reconciliation', 'blocking',
                 'register covers every realised line once; 5 bands present',
                 mart.item || ' vs ' || star.item || ', ' || mart.bands || ' bands',
                 mart.item = star.item AND mart.bands = 5) FROM star, mart;

WITH m AS (
    SELECT sum(revenue_share_pct) AS share FROM mart.discount_band_summary
)
SELECT qa.record('DQ-mart_disc-02', 'mart.discount_band_summary', 'completeness', 'warning',
                 'band revenue shares sum to 100% +/- 0.1', m.share || '%',
                 m.share BETWEEN 99.9 AND 100.1) FROM m;

WITH m AS (
    SELECT count(*) AS bad
    FROM mart.discount_band_summary
    WHERE mix_shift_check < 0 OR mix_shift_check > 1
       OR mix_shift_flag <> (mix_shift_check >= 0.10)
)
SELECT qa.record('DQ-mart_mix-01', 'mart.discount_band_summary', 'business_rule', 'blocking',
                 'mix_shift_check in [0,1] with a consistent flag (A-24)',
                 m.bad || ' rows inconsistent', m.bad = 0) FROM m;
