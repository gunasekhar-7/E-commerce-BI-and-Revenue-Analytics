-- =============================================================================
-- File:      sql/05_marts/07_load_mart_order_status_summary.sql
-- Business:  BQ-R-10 — the cancellation leak, sized but never netted into R-04
-- Grain:     one row per order status
-- KPIs:      KPI-R-05 (booked), KPI-R-06 (cancelled), context for R-04
-- Sources:   warehouse.fact_sales, dim_order_status, dim_date
-- Provenance: REAL
-- Assumes:   A-02 (window), A-03 (delivered = realised; cancelled/unavailable = leak)
-- Output:    mart.order_status_summary
-- =============================================================================

INSERT INTO mart.order_status_summary (
    order_status, status_group, is_realised, is_leak, order_count, line_count,
    order_value, value_share_pct, order_share_pct,
    provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
base AS (
    SELECT s.order_status,
           s.status_group,
           s.is_realised,
           s.is_cancelled                                  AS is_leak,
           count(DISTINCT f.order_id)                      AS order_count,
           count(*)                                        AS line_count,
           sum(f.price + f.freight_value)::numeric(14,2)   AS order_value
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN p
    WHERE d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY s.order_status, s.status_group, s.is_realised, s.is_cancelled
)
SELECT order_status,
       status_group,
       is_realised,
       is_leak,
       order_count,
       line_count,
       order_value,
       (order_value / NULLIF(sum(order_value) OVER (), 0) * 100)::numeric(6,2)  AS value_share_pct,
       (order_count / NULLIF(sum(order_count) OVER (), 0) * 100)::numeric(6,2)  AS order_share_pct,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM base
ORDER BY order_value DESC, order_status;
