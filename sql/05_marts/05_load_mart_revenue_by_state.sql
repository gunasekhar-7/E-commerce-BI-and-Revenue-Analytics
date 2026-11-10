-- =============================================================================
-- File:      sql/05_marts/05_load_mart_revenue_by_state.sql
-- Business:  BQ-R-05 — regional revenue, freight intensity and delivery quality
-- Grain:     one row per customer state
-- KPIs:      KPI-R-01, R-02, R-04, R-07, R-08
-- Sources:   warehouse.fact_sales, dim_customer, dim_order_status, dim_date
-- Provenance: REAL
-- Assumes:   A-02, A-03; customer state (A-05 person identity)
-- Output:    mart.revenue_by_state
-- =============================================================================

INSERT INTO mart.revenue_by_state (
    state, order_count, customer_count, item_revenue, freight_revenue, net_revenue,
    aov, revenue_rank, revenue_share_pct, freight_intensity_pct,
    avg_delivery_days, late_delivery_pct,
    provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
base AS (
    SELECT coalesce(c.state, 'UNKNOWN')                     AS state,
           count(DISTINCT f.order_id)                       AS order_count,
           count(DISTINCT f.customer_sk)                    AS customer_count,
           sum(f.price)::numeric(14,2)                      AS item_revenue,
           sum(f.freight_value)::numeric(14,2)              AS freight_revenue,
           sum(f.price + f.freight_value)::numeric(14,2)    AS net_revenue,
           avg(f.delivery_days)::numeric(6,2)               AS avg_delivery_days,
           avg(CASE WHEN f.is_late_delivery THEN 1 ELSE 0 END)::numeric(6,4) * 100 AS late_delivery_pct
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    JOIN warehouse.dim_customer c ON c.customer_sk = f.customer_sk
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY coalesce(c.state, 'UNKNOWN')
)
SELECT state,
       order_count,
       customer_count,
       item_revenue,
       freight_revenue,
       net_revenue,
       (net_revenue / NULLIF(order_count, 0))::numeric(12,2)                          AS aov,
       row_number() OVER (ORDER BY item_revenue DESC, state)                          AS revenue_rank,
       (item_revenue / NULLIF(sum(item_revenue) OVER (), 0) * 100)::numeric(6,2)      AS revenue_share_pct,
       (freight_revenue / NULLIF(item_revenue, 0) * 100)::numeric(6,2)                AS freight_intensity_pct,
       avg_delivery_days,
       late_delivery_pct::numeric(6,2),
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM base
ORDER BY item_revenue DESC, state;
