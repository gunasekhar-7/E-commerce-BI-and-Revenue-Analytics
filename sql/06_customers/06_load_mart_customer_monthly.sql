-- =============================================================================
-- File:      sql/06_customers/06_load_mart_customer_monthly.sql
-- Business:  KPI-C-01/C-02 — new customers and how much revenue they bring
-- Grain:     one row per month in the window
-- KPIs:      KPI-C-01, C-02, C-03 context
-- Sources:   warehouse.fact_sales, dim_order_status, dim_date, meta.parameters
-- Provenance: REAL
-- Assumes:   A-02 (window), DR-08 (first delivered order = acquisition proxy)
-- Notes:     "New" is decided over the whole window, not per month: a customer is
--            new only in their first purchase month and returning in every later
--            one. Revenue split therefore sums back to KPI-R-04 per month.
-- =============================================================================

INSERT INTO mart.customer_monthly (
    month_date, month_label, active_customers, new_customers, returning_customers,
    net_revenue, new_customer_revenue, returning_customer_revenue,
    new_customer_revenue_share_pct,
    provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
orders AS (
    SELECT f.customer_sk,
           date_trunc('month', d.full_date)::date        AS month_date,
           sum(f.price + f.freight_value)::numeric(14,2) AS net_revenue
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY f.customer_sk, date_trunc('month', d.full_date)::date
),
firsts AS (
    SELECT customer_sk, min(month_date) AS first_month
    FROM orders
    GROUP BY customer_sk
),
monthly AS (
    SELECT o.month_date,
           count(DISTINCT o.customer_sk)                                              AS active_customers,
           count(DISTINCT o.customer_sk) FILTER (WHERE f.first_month = o.month_date)  AS new_customers,
           sum(o.net_revenue)                                                          AS net_revenue,
           coalesce(sum(o.net_revenue) FILTER (WHERE f.first_month = o.month_date), 0) AS new_customer_revenue
    FROM orders o
    JOIN firsts f ON f.customer_sk = o.customer_sk
    GROUP BY o.month_date
)
SELECT month_date,
       to_char(month_date, 'YYYY-MM')                                   AS month_label,
       active_customers,
       new_customers,
       (active_customers - new_customers)                               AS returning_customers,
       net_revenue::numeric(14,2),
       new_customer_revenue::numeric(14,2),
       (net_revenue - new_customer_revenue)::numeric(14,2)              AS returning_customer_revenue,
       (new_customer_revenue / NULLIF(net_revenue, 0) * 100)::numeric(6,2) AS new_customer_revenue_share_pct,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM monthly
ORDER BY month_date;
