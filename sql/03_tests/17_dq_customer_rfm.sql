-- =============================================================================
-- File:      sql/03_tests/17_dq_customer_rfm.sql
-- Purpose:   9 assertions on the RFM customer base and its segments
-- Notes:     The gate for Phase 6 is "methodology hand-verified", so these check
--            the arithmetic of the method (recency, frequency, monetary, the
--            segment map) rather than just that the tables are populated.
-- =============================================================================

CREATE OR REPLACE TEMP VIEW v_cwin AS
SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
       max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1,
       (SELECT max(param_value::date) FROM meta.parameters
        WHERE param_key = 'rfm_snapshot_date')                                  AS snap
FROM meta.parameters;

-- 1. Base population = every customer with a delivered order in the window.
WITH star AS (
    SELECT count(DISTINCT f.customer_sk) AS customers
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN v_cwin w
    WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1
),
mart AS (SELECT count(*) AS customers FROM mart.customer_rfm)
SELECT qa.record('DQ-cust_rfm-01', 'mart.customer_rfm', 'completeness', 'blocking',
                 'one row per customer with a delivered order in the window',
                 mart.customers || ' vs ' || star.customers,
                 mart.customers = star.customers) FROM star, mart;

-- 2. Scores fill all five buckets in every dimension.
WITH m AS (
    SELECT min(r_score) r_min, max(r_score) r_max,
           min(f_score) f_min, max(f_score) f_max,
           min(m_score) m_min, max(m_score) m_max
    FROM mart.customer_rfm
)
SELECT qa.record('DQ-cust_rfm-02', 'mart.customer_rfm', 'business_rule', 'blocking',
                 'NTILE(5) produces buckets 1..5 in R, F and M',
                 format('R %s-%s, F %s-%s, M %s-%s',
                        m.r_min, m.r_max, m.f_min, m.f_max, m.m_min, m.m_max),
                 m.r_min = 1 AND m.r_max = 5 AND m.f_min = 1 AND m.f_max = 5
                 AND m.m_min = 1 AND m.m_max = 5) FROM m;

-- 3. Recency is measured to the frozen snapshot, not to wall clock.
WITH m AS (
    SELECT count(*) AS bad
    FROM mart.customer_rfm r
    CROSS JOIN v_cwin w
    WHERE r.recency_days <> (w.snap - r.last_order_date)
)
SELECT qa.record('DQ-cust_rfm-03', 'mart.customer_rfm', 'business_rule', 'blocking',
                 'recency_days = snapshot - last_order_date (A-12)',
                 m.bad || ' rows off', m.bad = 0) FROM m;

-- 4. Frequency sums back to the realised order count.
WITH star AS (
    SELECT count(DISTINCT f.order_id) AS orders
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN v_cwin w
    WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1
),
mart AS (SELECT sum(frequency) AS orders FROM mart.customer_rfm)
SELECT qa.record('DQ-cust_rfm-04', 'mart.customer_rfm', 'reconciliation', 'blocking',
                 'sum(frequency) = distinct delivered orders',
                 mart.orders || ' vs ' || star.orders, mart.orders = star.orders) FROM star, mart;

-- 5. Monetary (item value) and net revenue reconcile to the star separately.
WITH star AS (
    SELECT sum(f.price)::numeric(14,2)                   AS item,
           sum(f.price + f.freight_value)::numeric(14,2) AS net
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN v_cwin w
    WHERE s.is_realised AND d.full_date BETWEEN w.d0 AND w.d1
),
mart AS (
    SELECT sum(monetary_item_value)::numeric(14,2) AS item,
           sum(net_revenue)::numeric(14,2)         AS net
    FROM mart.customer_rfm
)
SELECT qa.record('DQ-cust_rfm-05', 'mart.customer_rfm', 'reconciliation', 'blocking',
                 'item value and net revenue each reconcile to the star',
                 'item ' || mart.item || '/' || star.item || ', net ' || mart.net || '/' || star.net,
                 mart.item = star.item AND mart.net = star.net) FROM star, mart;

-- 6. The segment map is a function of (R band, F band).
--    Not every one of the 16 cells need be occupied: with 97% one-time buyers,
--    combinations such as Active x F4-5 simply do not occur. What must hold is that
--    no cell maps to two labels, and that all 10 documented labels are reachable.
WITH m AS (
    SELECT (SELECT count(*) FROM (
                SELECT r_band, f_band, count(DISTINCT segment) AS labels
                FROM mart.customer_rfm GROUP BY r_band, f_band
            ) x WHERE labels <> 1) AS ambiguous,
           (SELECT count(DISTINCT segment) FROM mart.customer_rfm) AS segments
)
SELECT qa.record('DQ-cust_rfm-06', 'mart.customer_rfm', 'business_rule', 'blocking',
                 'each (R,F) cell maps to one segment and all 10 labels occur (A-14)',
                 m.ambiguous || ' ambiguous cells, ' || m.segments || ' labels present',
                 m.ambiguous = 0 AND m.segments = 10) FROM m;

-- 7. Segment summary is exhaustive and reconciles to KPI-R-04.
WITH base AS (SELECT count(*) AS customers, sum(net_revenue)::numeric(14,2) AS rev FROM mart.customer_rfm),
summ AS (SELECT count(*) AS segments, sum(customer_count) AS customers,
                sum(net_revenue)::numeric(14,2) AS rev FROM mart.rfm_segment_summary)
SELECT qa.record('DQ-cust_rfm-07', 'mart.rfm_segment_summary', 'reconciliation', 'blocking',
                 '10 segments cover the base and sum to realised revenue (C-15)',
                 summ.segments || ' segments, ' || summ.customers || '/' || base.customers ||
                 ' customers, ' || summ.rev || '/' || base.rev || ' revenue',
                 summ.segments = 10 AND summ.customers = base.customers AND summ.rev = base.rev)
FROM base, summ;

-- 8. A-13: the F=1 concentration is measured, not assumed (96.9% expected).
WITH m AS (
    SELECT round(count(*) FILTER (WHERE f_score = 1) * 100.0 / count(*), 2) AS f1_share
    FROM mart.customer_rfm
)
SELECT qa.record('DQ-cust_rfm-08', 'mart.customer_rfm', 'observation', 'warning',
                 'F=1 share recorded for the A-13 tie discussion',
                 m.f1_share || '% of customers score F=1',
                 m.f1_share BETWEEN 80 AND 100) FROM m;

-- 9. A-13 tie rule: equal measure values must share exactly one score.
WITH m AS (
    SELECT (SELECT count(*) FROM (SELECT frequency, count(DISTINCT f_score) c
                                  FROM mart.customer_rfm GROUP BY 1) f WHERE c <> 1) AS f_bad,
           (SELECT count(*) FROM (SELECT recency_days, count(DISTINCT r_score) c
                                  FROM mart.customer_rfm GROUP BY 1) r WHERE c <> 1) AS r_bad,
           (SELECT count(*) FROM (SELECT monetary_item_value, count(DISTINCT m_score) c
                                  FROM mart.customer_rfm GROUP BY 1) mo WHERE c <> 1) AS m_bad
)
SELECT qa.record('DQ-cust_rfm-09', 'mart.customer_rfm', 'business_rule', 'blocking',
                 'ties are never split: equal value -> equal score in R, F and M (A-13)',
                 m.f_bad || '/' || m.r_bad || '/' || m.m_bad || ' split values',
                 m.f_bad = 0 AND m.r_bad = 0 AND m.m_bad = 0) FROM m;

-- 10. Monthly new-customer counts sum to the base exactly once each.
WITH base AS (SELECT count(*) AS customers FROM mart.customer_rfm),
mth AS (SELECT sum(new_customers) AS new_customers, sum(active_customers) AS active_slots
        FROM mart.customer_monthly)
SELECT qa.record('DQ-cust_monthly-01', 'mart.customer_monthly', 'reconciliation', 'blocking',
                 'new customers are counted exactly once across months (C-01)',
                 mth.new_customers || '/' || base.customers || ' new; '
                 || mth.active_slots || ' active slots',
                 mth.new_customers = base.customers AND mth.active_slots >= base.customers)
FROM base, mth;
