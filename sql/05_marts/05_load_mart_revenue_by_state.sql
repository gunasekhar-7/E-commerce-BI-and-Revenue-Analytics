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
           sum(f.price + f.freight_value)::numeric(14,2)    AS net_revenue
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    JOIN warehouse.dim_customer c ON c.customer_sk = f.customer_sk
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY coalesce(c.state, 'UNKNOWN')
),
order_delivery AS (
    -- Collapse to order grain before averaging so multi-item orders are weighted once
    -- and missing delivery dates (is_late_delivery IS NULL) stay out of the denominator.
    SELECT coalesce(c.state, 'UNKNOWN') AS state,
           f.order_id,
           max(f.delivery_days)         AS delivery_days,
           bool_or(f.is_late_delivery)  AS is_late_delivery
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    JOIN warehouse.dim_customer c ON c.customer_sk = f.customer_sk
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY coalesce(c.state, 'UNKNOWN'), f.order_id
),
delivery AS (
    SELECT state,
           avg(delivery_days)::numeric(6,2) AS avg_delivery_days,
           round(count(*) FILTER (WHERE is_late_delivery) * 100.0
                 / NULLIF(count(*) FILTER (WHERE is_late_delivery IS NOT NULL), 0), 2)::numeric(6,2) AS late_delivery_pct
    FROM order_delivery
    GROUP BY state
)
SELECT b.state,
       b.order_count,
       b.customer_count,
       b.item_revenue,
       b.freight_revenue,
       b.net_revenue,
       (b.net_revenue / NULLIF(b.order_count, 0))::numeric(12,2)                      AS aov,
       row_number() OVER (ORDER BY b.item_revenue DESC, b.state)                      AS revenue_rank,
       (b.item_revenue / NULLIF(sum(b.item_revenue) OVER (), 0) * 100)::numeric(6,2)  AS revenue_share_pct,
       (b.freight_revenue / NULLIF(b.item_revenue, 0) * 100)::numeric(6,2)            AS freight_intensity_pct,
       dl.avg_delivery_days,
       dl.late_delivery_pct,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM base b
JOIN delivery dl ON dl.state = b.state
ORDER BY b.item_revenue DESC, b.state;
