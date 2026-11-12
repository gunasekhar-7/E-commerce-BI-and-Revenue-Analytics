-- =============================================================================
-- File:      sql/06_customers/04_load_mart_cohort_retention.sql
-- Business:  KPI-C-07/C-08 — cohort retention with an honest recent edge
-- Grain:     cohort month x month index (0..12)
-- KPIs:      KPI-C-07 (cohort size), C-08 (retention rate)
-- Sources:   warehouse.fact_sales, dim_order_status, dim_date, meta.parameters
-- Provenance: PROXY — acquisition is first delivered order (DR-08), not signup
-- Assumes:   A-16 (immature = NULL), A-17 (fixed month-0 denominator), A-15 (flag)
-- Notes:     The grid is materialised for 13 indices per cohort, then LEFT JOINed
--            to actual activity. A mature month with no purchases must appear as
--            0 (real churn), while a month the data cannot yet cover must appear
--            as NULL — the distinction the whole table exists to preserve.
--            Cohorts are flagged at < 30 customers: below that a single customer
--            moves the rate by > 3pp and the line is noise.
-- =============================================================================

INSERT INTO mart.cohort_retention (
    cohort_month, month_index, activity_month, cohort_size, retained_customers,
    retention_rate_pct, is_mature, is_below_min_size,
    provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
orders AS (
    SELECT DISTINCT f.customer_sk,
           date_trunc('month', d.full_date)::date AS month_date
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
),
cohort AS (
    SELECT customer_sk, min(month_date) AS cohort_month
    FROM orders
    GROUP BY customer_sk
),
sizes AS (
    SELECT cohort_month, count(*) AS cohort_size
    FROM cohort
    GROUP BY cohort_month
),
grid AS (
    SELECT s.cohort_month,
           s.cohort_size,
           g.n AS month_index,
           (s.cohort_month + (g.n || ' months')::interval)::date AS activity_month
    FROM sizes s
    CROSS JOIN generate_series(0, 12) AS g(n)
),
retained AS (
    SELECT c.cohort_month,
           o.month_date AS activity_month,
           count(DISTINCT o.customer_sk) AS retained
    FROM cohort c
    JOIN orders o ON o.customer_sk = c.customer_sk
    GROUP BY c.cohort_month, o.month_date
),
window_end AS (
    SELECT date_trunc('month', p.d1)::date AS end_month FROM p
)
SELECT g.cohort_month,
       g.month_index,
       g.activity_month,
       g.cohort_size,
       CASE WHEN g.activity_month <= w.end_month THEN coalesce(r.retained, 0) END,
       CASE WHEN g.activity_month <= w.end_month
            THEN (coalesce(r.retained, 0) * 100.0 / NULLIF(g.cohort_size, 0))::numeric(6,2) END,
       (g.activity_month <= w.end_month),
       (g.cohort_size < 30),
       'PROXY',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM grid g
CROSS JOIN window_end w
LEFT JOIN retained r
       ON r.cohort_month = g.cohort_month
      AND r.activity_month = g.activity_month
ORDER BY g.cohort_month, g.month_index;
