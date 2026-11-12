-- =============================================================================
-- File:      sql/06_customers/05_load_mart_cohort_summary.sql
-- Business:  KPI-C-07/C-08 at cohort grain — the one-line view per cohort
-- Grain:     one row per acquisition-proxy cohort month
-- Sources:   mart.customer_rfm, mart.cohort_retention
-- Provenance: PROXY (acquisition proxy, DR-08)
-- Assumes:   A-15 (flag small cohorts), A-16 (NULL where immature)
-- Notes:     m1/m3/m6/m12 come from the retention grid, so an immature milestone
--            is NULL rather than missing — a chart shows a gap, not a drop to 0.
-- =============================================================================

INSERT INTO mart.cohort_summary (
    cohort_month, cohort_size, is_below_min_size, net_revenue, revenue_share_pct,
    repeat_rate_pct, retention_m1_pct, retention_m3_pct, retention_m6_pct,
    retention_m12_pct, provenance_tag, is_synthetic, load_run_id
)
WITH cohort_customers AS (
    SELECT date_trunc('month', r.first_order_date)::date AS cohort_month,
           r.customer_unique_id,
           r.net_revenue,
           r.frequency
    FROM mart.customer_rfm r
),
base AS (
    SELECT cohort_month,
           count(*)                            AS cohort_size,
           sum(net_revenue)::numeric(14,2)      AS net_revenue,
           count(*) FILTER (WHERE frequency > 1) AS repeaters
    FROM cohort_customers
    GROUP BY cohort_month
),
milestones AS (
    SELECT cohort_month,
           max(retention_rate_pct) FILTER (WHERE month_index = 1)  AS m1,
           max(retention_rate_pct) FILTER (WHERE month_index = 3)  AS m3,
           max(retention_rate_pct) FILTER (WHERE month_index = 6)  AS m6,
           max(retention_rate_pct) FILTER (WHERE month_index = 12) AS m12
    FROM mart.cohort_retention
    GROUP BY cohort_month
)
SELECT b.cohort_month,
       b.cohort_size,
       (b.cohort_size < 30),
       b.net_revenue,
       (b.net_revenue / NULLIF(sum(b.net_revenue) OVER (), 0) * 100)::numeric(6,2)      AS revenue_share_pct,
       (b.repeaters * 100.0 / NULLIF(b.cohort_size, 0))::numeric(6,2)                    AS repeat_rate_pct,
       m.m1,
       m.m3,
       m.m6,
       m.m12,
       'PROXY',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM base b
LEFT JOIN milestones m ON m.cohort_month = b.cohort_month
ORDER BY b.cohort_month;
