-- =============================================================================
-- File:        sql/07_semantic/01_build_bi_reconciliation.sql
-- Business:    Charter §8 gate — every measure that appears on a page must
--              reconcile to the governed mart at zero variance.
-- Grain:       one measure (mart.bi_reconciliation)
-- Sources:    mart.*, warehouse.fact_sales + dims, funnel.*
-- Provenance:  REAL
-- Assumes:    A-59 (two calendars, no relationship), A-60 (DAX not executed here)
-- Notes:       path='star' recomputes from the facts, which is what a DAX measure
--              over the star model does. path='mart' re-aggregates the presentation
--              table with a different expression. Both are compared to the governed
--              baseline, not to a hardcoded constant.
-- =============================================================================

INSERT INTO mart.bi_reconciliation (
    check_key, page, pillar, measure_name, dax_expression, sql_definition, path,
    baseline_source, baseline_value, semantic_value, variance, tolerance, status, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
rows AS (

-- 1 ---------------------------------------------------------------------------
SELECT 'R-04' AS check_key, 1 AS page, 'Revenue' AS pillar,
       'Net Revenue' AS measure_name,
       'Net Revenue = CALCULATE ( SUMX ( ''Sales'', ''Sales''[price] + ''Sales''[freight_value] ), ''Order Status''[is_realised] = TRUE (), ''Date Sales''[is_window_complete] = TRUE () )' AS dax_expression,
       'SUM(f.price + f.freight_value) over fact_sales, realised only, window-bounded' AS sql_definition,
       'star' AS path, 'mart.revenue_monthly' AS baseline_source,
       v.base AS baseline_value, v.sem AS semantic_value,
       round(v.sem - v.base, 4) AS variance, 0.011::numeric AS tolerance,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END AS status
FROM (
    SELECT (SELECT round(sum(net_revenue), 2) FROM mart.revenue_monthly) AS base,
           (SELECT round(sum(f.price + f.freight_value), 2)
            FROM warehouse.fact_sales f
            JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
            JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
            WHERE s.is_realised AND d.is_window_complete) AS sem
) v

UNION ALL
-- 2 ---------------------------------------------------------------------------
SELECT 'R-07', 1, 'Revenue', 'Delivered Orders',
       'Delivered Orders = CALCULATE ( DISTINCTCOUNT ( ''Sales''[order_id] ), ''Order Status''[is_realised] = TRUE (), ''Date Sales''[is_window_complete] = TRUE () )',
       'COUNT(DISTINCT order_id) over fact_sales, realised only, window-bounded',
       'star', 'mart.revenue_monthly',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT round(sum(order_count), 2) FROM mart.revenue_monthly) AS base,
           (SELECT count(DISTINCT f.order_id)::numeric
            FROM warehouse.fact_sales f
            JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
            JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
            WHERE s.is_realised AND d.is_window_complete) AS sem
) v

UNION ALL
-- 3 ---------------------------------------------------------------------------
SELECT 'R-04-AOV', 1, 'Revenue', 'AOV',
       'AOV = DIVIDE ( [Net Revenue], [Delivered Orders] )',
       'SUM(f.price + f.freight_value) / COUNT(DISTINCT f.order_id) over fact_sales vs mart.revenue_monthly',
       'star', 'mart.revenue_monthly',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT round(sum(net_revenue) / NULLIF(sum(order_count), 0), 2)
            FROM mart.revenue_monthly) AS base,
           (SELECT round(sum(f.price + f.freight_value) / NULLIF(count(DISTINCT f.order_id), 0), 2)
            FROM warehouse.fact_sales f
            JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
            JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
            WHERE s.is_realised AND d.is_window_complete) AS sem
) v

UNION ALL
-- 4 ---------------------------------------------------------------------------
SELECT 'R-14', 1, 'Revenue', 'Revenue MA3',
       'Revenue MA3 = 3-month average of monthly Net Revenue inside the window',
       'AVG of last 3 monthly Net Revenue rows in mart.revenue_monthly vs latest revenue_ma3',
       'star', 'mart.revenue_monthly',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT revenue_ma3 FROM mart.revenue_monthly ORDER BY month_date DESC LIMIT 1) AS base,
           (SELECT round(avg(m_rev), 2) FROM (
                SELECT sum(f.price + f.freight_value) AS m_rev
                FROM warehouse.fact_sales f
                JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
                JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
                WHERE s.is_realised AND d.is_window_complete
                GROUP BY d.year_month
                ORDER BY d.year_month DESC LIMIT 3
            ) t) AS sem
) v

UNION ALL
-- 4 ---------------------------------------------------------------------------
SELECT 'R-06', 1, 'Revenue', 'Cancellation Leak %',
       'Cancellation Leak % = DIVIDE ( CALCULATE ( SUMX ( ''Sales'', ''Sales''[price] + ''Sales''[freight_value] ), ''Order Status''[is_leak] = TRUE () ), CALCULATE ( SUMX ( ''Sales'', ''Sales''[price] + ''Sales''[freight_value] ), ALL ( ''Order Status'' ) ) )',
       'cancelled + unavailable value (dim_order_status.status_group = lost) / all order value from fact_sales — NOT "not delivered", which would include in-flight orders',
       'star', 'mart.order_status_summary',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT round(sum(value_share_pct), 2) FROM mart.order_status_summary WHERE is_leak) AS base,
           (SELECT round(100.0 * sum(f.price + f.freight_value) FILTER (WHERE s.status_group = 'lost')
                         / NULLIF(sum(f.price + f.freight_value), 0), 2)
            FROM warehouse.fact_sales f
            JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
            JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
            CROSS JOIN p
            WHERE d.full_date BETWEEN p.d0 AND p.d1) AS sem
) v

UNION ALL
-- 5 ---------------------------------------------------------------------------
SELECT 'P-01', 5, 'Profitability', 'Modelled COGS [MODELLED]',
       'Modelled COGS [MODELLED] = SUMX ( ''Profitability'', ROUND ( ''Profitability''[item_revenue] * ''Profitability''[cost_ratio], 2 ) )',
       'SUM(ROUND(item_revenue * cost_ratio, 2)) at central scenario — row-level rounding, as the mart stores it',
       'mart', 'mart.profitability_category',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT round(sum(modelled_cogs), 2) FROM mart.profitability_category
            WHERE scenario = 'central') AS base,
           (SELECT round(sum(round(item_revenue * cost_ratio, 2)), 2) FROM mart.profitability_category
            WHERE scenario = 'central') AS sem
) v

UNION ALL
-- 6 ---------------------------------------------------------------------------
SELECT 'P-03', 5, 'Profitability', 'Gross Margin % [MODELLED]',
       'Gross Margin % [MODELLED] = DIVIDE ( SUMX ( ''Profitability'', ''Profitability''[modelled_gross_profit] ), SUM ( ''Profitability''[item_revenue] ) )',
       '100 * (1 - modelled_cogs / item_revenue) at central scenario',
       'mart', 'mart.profitability_category',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT round(max(margin_pct), 2) FROM mart.profitability_category
            WHERE scenario = 'central') AS base,
           (SELECT round(100.0 * (1 - sum(modelled_cogs) / NULLIF(sum(item_revenue), 0)), 2)
            FROM mart.profitability_category WHERE scenario = 'central') AS sem
) v

UNION ALL
-- 7 ---------------------------------------------------------------------------
SELECT 'D-07', 6, 'Discount', 'AOV by Installment Band',
       'AOV by Installment Band = DIVIDE ( SUM ( ''Installment Mix''[net_revenue] ), SUM ( ''Installment Mix''[order_count] ) )',
       'net_revenue / order_count on the largest band',
       'mart', 'mart.installment_mix',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT round(aov, 2) FROM mart.installment_mix
            ORDER BY order_count DESC LIMIT 1) AS base,
           (SELECT round(net_revenue / NULLIF(order_count, 0), 2) FROM mart.installment_mix
            ORDER BY order_count DESC LIMIT 1) AS sem
) v

UNION ALL
-- 8 ---------------------------------------------------------------------------
SELECT 'D-03', 6, 'Discount', 'Discounted Band Revenue',
       'Discounted Band Revenue = SUM ( ''Discount Bands''[item_revenue] )',
       'SUM(item_revenue) across the five modelled bands vs SUM(gross_item_revenue) from the monthly mart',
       'mart', 'mart.discount_band_summary',
       v.base, v.sem, round(v.sem - v.base, 4), 0.05::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.05 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT round(sum(item_revenue), 2) FROM mart.discount_band_summary) AS base,
           (SELECT round(sum(gross_item_revenue), 2) FROM mart.revenue_monthly)  AS sem
) v

UNION ALL
-- 9b --------------------------------------------------------------------------
SELECT 'D-04', 6, 'Discount', 'AOV by Band [MODELLED]',
       'AOV by Band [MODELLED] = DIVIDE ( SUM ( ''Discount Bands [MODELLED]''[item_revenue] ), SUM ( ''Discount Bands [MODELLED]''[order_count] ) )',
       'item_revenue / order_count on the largest band',
       'mart', 'mart.discount_band_summary',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT round(aov, 2) FROM mart.discount_band_summary
            ORDER BY order_count DESC LIMIT 1) AS base,
           (SELECT round(item_revenue / NULLIF(order_count, 0), 2) FROM mart.discount_band_summary
            ORDER BY order_count DESC LIMIT 1) AS sem
) v

UNION ALL
-- 10 --------------------------------------------------------------------------
SELECT 'C-01', 3, 'Customer', 'Customers',
       'Customers = DISTINCTCOUNT ( ''RFM''[customer_unique_id] )',
       'COUNT(DISTINCT customer_unique_id) with a realised order in the window',
       'star', 'mart.customer_summary',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT customer_count::numeric FROM mart.customer_summary) AS base,
           (SELECT count(DISTINCT cu.customer_unique_id)::numeric
            FROM warehouse.fact_sales f
            JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
            JOIN warehouse.dim_customer cu ON cu.customer_sk = f.customer_sk
            JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
            WHERE s.is_realised AND d.is_window_complete) AS sem
) v

UNION ALL
-- 10 --------------------------------------------------------------------------
SELECT 'C-03', 3, 'Customer', 'Repeat Rate %',
       'Repeat Rate % = DIVIDE ( COUNTROWS ( FILTER ( ''RFM'', ''RFM''[is_repeat] ) ), COUNTROWS ( ''RFM'' ) )',
       '100 * customers with frequency > 1 / all customers',
       'mart', 'mart.customer_summary',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT repeat_rate_pct FROM mart.customer_summary) AS base,
           (SELECT round(100.0 * count(*) FILTER (WHERE frequency > 1) / NULLIF(count(*), 0), 2)
            FROM mart.customer_rfm) AS sem
) v

UNION ALL
-- 11 --------------------------------------------------------------------------
SELECT 'C-15', 4, 'Customer', 'Segment Revenue',
       'Segment Revenue = SUM ( ''RFM Segments''[net_revenue] )',
       'SUM(net_revenue) across the 10 segment rows vs SUM over the customer table',
       'mart', 'mart.rfm_segment_summary',
       v.base, v.sem, round(v.sem - v.base, 4), 0.05::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.05 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT round(sum(net_revenue), 2) FROM mart.rfm_segment_summary) AS base,
           (SELECT round(sum(net_revenue), 2) FROM mart.customer_rfm)        AS sem
) v

UNION ALL
-- 12 --------------------------------------------------------------------------
SELECT 'C-08', 3, 'Customer', 'Cohort Retention Month 1 %',
       'Cohort Retention M1 % = DIVIDE ( CALCULATE ( SUM ( ''Cohort Retention''[retained_customers] ), ''Cohort Retention''[month_index] = 1 ), CALCULATE ( SUM ( ''Cohort Retention''[cohort_size] ), ''Cohort Retention''[month_index] = 1, NOT ISBLANK ( ''Cohort Retention''[retained_customers] ) ) )',
       'weighted retained_customers / cohort_size at month_index = 1 across all mature cohorts',
       'mart', 'mart.cohort_summary',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT round(100.0 * sum(cohort_size * retention_m1_pct / 100.0) / NULLIF(sum(cohort_size), 0), 2)
            FROM mart.cohort_summary WHERE retention_m1_pct IS NOT NULL) AS base,
           (SELECT round(100.0 * sum(retained_customers) / NULLIF(sum(cohort_size), 0), 2)
            FROM mart.cohort_retention
            WHERE month_index = 1 AND retained_customers IS NOT NULL) AS sem
) v

UNION ALL
-- 13 --------------------------------------------------------------------------
SELECT 'F-01', 2, 'Funnel', 'Sessions',
       'Sessions = COUNTROWS ( ''Sessions'' )',
       'COUNT(*) over funnel.fact_funnel_sessions',
       'star', 'mart.funnel_summary',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT session_count::numeric FROM mart.funnel_summary) AS base,
           (SELECT count(*)::numeric FROM funnel.fact_funnel_sessions) AS sem
) v

UNION ALL
-- 14 --------------------------------------------------------------------------
SELECT 'F-08', 2, 'Funnel', 'Cart-to-Purchase %',
       'Cart-to-Purchase % = DIVIDE ( [Purchase Sessions], [Cart Sessions] )',
       'purchase_sessions / cart_sessions from the stage table',
       'mart', 'mart.funnel_summary',
       v.base, v.sem, round(v.sem - v.base, 4), 0.0011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.0011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT cart_to_purchase_pct FROM mart.funnel_summary) AS base,
           (SELECT round(100.0 * max(session_count) FILTER (WHERE stage_order = 3)
                         / NULLIF(max(session_count) FILTER (WHERE stage_order = 2), 0), 3)
            FROM mart.funnel_stage_summary) AS sem
) v

UNION ALL
-- 15 --------------------------------------------------------------------------
SELECT 'F-EVENTS', 2, 'Funnel', 'Events',
       'Events = COUNTROWS ( ''Events'' )',
       'SUM(event_count) across the day x type table vs COUNT(*) of the event fact',
       'star', 'mart.event_type_daily',
       v.base, v.sem, round(v.sem - v.base, 4), 0.011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT sum(event_count)::numeric FROM mart.event_type_daily)    AS base,
           (SELECT count(*)::numeric FROM funnel.fact_funnel_events)        AS sem
) v

UNION ALL
-- 16 --------------------------------------------------------------------------
SELECT 'F-07', 2, 'Funnel', 'User Conversion %',
       'User Conversion % = DIVIDE ( DISTINCTCOUNT ( ''Events''[user_id] ) with a purchase, DISTINCTCOUNT ( ''Events''[user_id] ) )',
       'distinct purchasing users / distinct users from the event fact',
       'star', 'mart.funnel_summary',
       v.base, v.sem, round(v.sem - v.base, 4), 0.0011::numeric,
       CASE WHEN abs(v.sem - v.base) <= 0.0011 THEN 'PASS' ELSE 'FAIL' END
FROM (
    SELECT (SELECT user_conversion_pct FROM mart.funnel_summary) AS base,
           (SELECT round(100.0 * count(DISTINCT user_id) FILTER (WHERE event_type = 'purchase')
                         / NULLIF(count(DISTINCT user_id), 0), 3)
            FROM funnel.fact_funnel_events) AS sem
) v
)
SELECT r.check_key, r.page, r.pillar, r.measure_name, r.dax_expression, r.sql_definition,
       r.path, r.baseline_source, r.baseline_value, r.semantic_value,
       r.variance, r.tolerance, r.status,
       current_setting('app.run_id')::uuid
FROM rows r;
