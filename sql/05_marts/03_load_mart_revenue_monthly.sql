-- =============================================================================
-- File:      sql/05_marts/03_load_mart_revenue_monthly.sql
-- Business:  BQ-R-01, BQ-R-02 — monthly revenue trend inside the analysis window
-- Grain:     one row per calendar month
-- KPIs:      KPI-R-01, R-02, R-04, R-07, R-08, R-09, R-10, R-12, R-13, R-14
-- Sources:   warehouse.fact_sales, dim_order_status, dim_date, meta.parameters
-- Provenance: REAL
-- Assumes:   A-02 (window from meta.parameters, never CURRENT_DATE), A-03
-- Output:    mart.revenue_monthly
-- =============================================================================

INSERT INTO mart.revenue_monthly (
    month_date, month_label, order_count, gross_item_revenue, freight_revenue,
    net_revenue, aov, active_customers, revenue_per_active_customer,
    mom_pct, yoy_pct, revenue_ma3, is_window_complete,
    provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
monthly AS (
    -- 1:N dim_date -> fact_sales; one aggregate row per month
    SELECT date_trunc('month', d.full_date)::date               AS month_date,
           to_char(date_trunc('month', d.full_date), 'YYYY-MM') AS month_label,
           count(DISTINCT f.order_id)                            AS order_count,
           sum(f.price)::numeric(14,2)                           AS gross_item_revenue,
           sum(f.freight_value)::numeric(14,2)                   AS freight_revenue,
           sum(f.price + f.freight_value)::numeric(14,2)         AS net_revenue,
           count(DISTINCT f.customer_sk)                         AS active_customers
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY 1, 2
),
calc AS (
    SELECT m.*,
           (m.net_revenue / NULLIF(m.order_count, 0))::numeric(12,2)            AS aov,
           (m.net_revenue / NULLIF(m.active_customers, 0))::numeric(12,2)       AS revenue_per_active_customer,
           ((m.net_revenue - lag(m.net_revenue) OVER w)
             / NULLIF(lag(m.net_revenue) OVER w, 0) * 100)::numeric(8,2)        AS mom_pct,
           ((m.net_revenue - lag(m.net_revenue, 12) OVER w)
             / NULLIF(lag(m.net_revenue, 12) OVER w, 0) * 100)::numeric(8,2)    AS yoy_pct,
           CASE WHEN count(*) OVER (ORDER BY m.month_date ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) = 3
                THEN avg(m.net_revenue) OVER (ORDER BY m.month_date ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)::numeric(14,2)
           END                                                                  AS revenue_ma3
    FROM monthly m
    WINDOW w AS (ORDER BY m.month_date)
)
SELECT c.month_date,
       c.month_label,
       c.order_count,
       c.gross_item_revenue,
       c.freight_revenue,
       c.net_revenue,
       c.aov,
       c.active_customers,
       c.revenue_per_active_customer,
       c.mom_pct,
       c.yoy_pct,
       c.revenue_ma3,
       -- a month is complete only if every day of it sits inside the window
       (c.month_date >= date_trunc('month', p.d0)::date
        AND (c.month_date + INTERVAL '1 month' - INTERVAL '1 day')::date <= p.d1) AS is_window_complete,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM calc c
CROSS JOIN p
ORDER BY c.month_date;
