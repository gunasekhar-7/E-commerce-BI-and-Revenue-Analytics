-- =============================================================================
-- File:      sql/06_customers/07_load_mart_customer_summary.sql
-- Business:  KPI-C-03..C-06, C-09 — the one-row customer scorecard
-- Grain:     one row (the snapshot)
-- KPIs:      KPI-C-03 repeat rate, C-04 frequency, C-05 median inter-purchase,
--            C-06 second-order conversion within 90 days (maturity guarded),
--            C-09 lapse proxy; plus the A-13 F=1 measurement and A-15 threshold
-- Sources:   mart.customer_rfm, warehouse.fact_sales, meta.parameters
-- Provenance: REAL (C-09 is a PROXY and is labelled as such in the dictionary)
-- Assumes:   A-12 (snapshot), A-16-style maturity guard on C-06, A-25 (no causality)
-- Notes:     C-06 denominator is customers whose first order is at least 90 days
--            before the window end. Recent acquirers are excluded rather than
--            counted as failures — without that guard the rate falls every time
--            the business acquires more customers, which is an artefact, not a
--            signal.
-- =============================================================================

INSERT INTO mart.customer_summary (
    snapshot_date, window_start, window_end, customer_count, order_count,
    net_revenue, orders_per_customer, repeat_rate_pct, second_order_90d_pct,
    second_order_eligible_customers, median_interpurchase_days, lapse_rate_pct,
    mean_recency_days, f1_share_pct, min_cohort_size_threshold,
    provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
snap AS (
    SELECT coalesce(
             (SELECT max(param_value::date) FROM meta.parameters
              WHERE param_key = 'rfm_snapshot_date'),
             (SELECT max(purchase_date) + 1 FROM stg.orders)
           ) AS snapshot_date
),
orders AS (
    SELECT f.customer_sk,
           f.order_id,
           min(d.full_date) AS purchase_date
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY f.customer_sk, f.order_id
),
firsts AS (
    SELECT customer_sk, min(purchase_date) AS first_order
    FROM orders
    GROUP BY customer_sk
),
ranked AS (
    SELECT customer_sk, purchase_date,
           row_number() OVER (PARTITION BY customer_sk ORDER BY purchase_date, order_id) AS rn
    FROM orders
),
seconds AS (
    SELECT customer_sk, purchase_date FROM ranked WHERE rn = 2
),
conversion AS (
    SELECT count(*) FILTER (WHERE p.d1 - 90 >= f.first_order) AS eligible,
           count(*) FILTER (WHERE p.d1 - 90 >= f.first_order
                              AND s.purchase_date <= f.first_order + 90) AS converted
    FROM firsts f
    LEFT JOIN seconds s ON s.customer_sk = f.customer_sk
    CROSS JOIN p
),
gaps AS (
    SELECT purchase_date - lag(purchase_date) OVER (PARTITION BY customer_sk ORDER BY purchase_date, order_id) AS gap_days
    FROM orders
),
kpi AS (
    SELECT count(*)                                    AS customer_count,
           sum(r.frequency)                            AS order_count,
           sum(r.net_revenue)                          AS net_revenue,
           count(*) FILTER (WHERE r.frequency > 1)     AS repeaters,
           count(*) FILTER (WHERE r.f_score = 1)       AS f1_customers,
           avg(r.recency_days)                         AS mean_recency_days,
           count(*) FILTER (WHERE r.last_order_date < sn.snapshot_date - 180) AS lapsed
    FROM mart.customer_rfm r
    CROSS JOIN snap sn
)
SELECT sn.snapshot_date,
       p.d0,
       p.d1,
       k.customer_count,
       k.order_count,
       k.net_revenue::numeric(14,2),
       (k.order_count::numeric / NULLIF(k.customer_count, 0))::numeric(8,2),
       (k.repeaters * 100.0 / NULLIF(k.customer_count, 0))::numeric(6,2),
       (c.converted * 100.0 / NULLIF(c.eligible, 0))::numeric(6,2),
       c.eligible,
       (SELECT round(percentile_cont(0.5) WITHIN GROUP (ORDER BY gap_days)::numeric, 2)
        FROM gaps WHERE gap_days IS NOT NULL),
       (k.lapsed * 100.0 / NULLIF(k.customer_count, 0))::numeric(6,2),
       k.mean_recency_days::numeric(8,2),
       (k.f1_customers * 100.0 / NULLIF(k.customer_count, 0))::numeric(6,2),
       30,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM kpi k
CROSS JOIN conversion c
CROSS JOIN p
CROSS JOIN snap sn;
