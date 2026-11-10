-- =============================================================================
-- File:      sql/06_customers/02_load_mart_customer_rfm.sql
-- Business:  BQ-C-01..C-04 — who the customers are and where the value sits
-- Grain:     one row per customer_unique_id with >=1 delivered order in the window
-- KPIs:      KPI-C-10 (R), C-11 (F), C-12 (M), C-13 (scores), C-14 (segment)
-- Sources:   warehouse.fact_sales, dim_customer, dim_order_status, dim_date
-- Provenance: REAL
-- Assumes:   A-05 (person identity), A-12 (snapshot), A-13 (NTILE + tie rule),
--            A-14 (segment map uses R and F only), DR-08 (acquisition proxy)
-- Notes:     TIE RULE (A-13): NTILE(5) is applied to the DISTINCT VALUES of each
--            measure, then mapped back to customers, so equal values always share
--            a score. Applying NTILE directly to customers would silently split
--            the 90k+ customers who have exactly one order across all five F
--            buckets — one-time buyers would score F=5 and "Champions" would mean
--            nothing. Measured effect of the wrong version: F=1 share 20% instead
--            of ~97%. Scores remain relative to this snapshot (a new customer can
--            move a boundary), which is stated in docs/09 rather than hidden.
-- =============================================================================

INSERT INTO mart.customer_rfm (
    customer_unique_id, state, acquisition_month, first_order_date, last_order_date,
    recency_days, frequency, monetary_item_value, net_revenue, avg_order_value,
    r_score, f_score, m_score, r_band, f_band, rfm_cell, segment, is_repeat,
    provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
snap AS (
    -- A-12: measured across the whole dataset (orders, not lines), not the window
    SELECT coalesce(
             (SELECT max(param_value::date) FROM meta.parameters
              WHERE param_key = 'rfm_snapshot_date'),
             (SELECT max(purchase_date) + 1 FROM stg.orders)
           ) AS snapshot_date
),
orders AS (
    -- 1:N customer -> orders; collapsed first so line counts cannot inflate frequency
    SELECT f.customer_sk,
           f.order_id,
           min(d.full_date)                              AS purchase_date,
           sum(f.price)                                  AS item_value,
           sum(f.price + f.freight_value)                AS net_revenue
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY f.customer_sk, f.order_id
),
cust AS (
    SELECT customer_sk,
           count(*)               AS frequency,
           min(purchase_date)     AS first_order_date,
           max(purchase_date)     AS last_order_date,
           sum(item_value)        AS monetary_item_value,
           sum(net_revenue)       AS net_revenue
    FROM orders
    GROUP BY customer_sk
),
r_map AS (
    -- one row per distinct recency value; most recent = 5
    SELECT v AS val, (6 - ntile(5) OVER (ORDER BY v)) AS score
    FROM (SELECT DISTINCT sn.snapshot_date - c.last_order_date AS v
          FROM cust c CROSS JOIN snap sn) d
),
f_map AS (
    -- one row per distinct frequency value; highest = 5
    SELECT v AS val, (6 - ntile(5) OVER (ORDER BY v DESC)) AS score
    FROM (SELECT DISTINCT frequency AS v FROM cust) d
),
m_map AS (
    -- one row per distinct monetary value; highest = 5
    SELECT v AS val, (6 - ntile(5) OVER (ORDER BY v DESC)) AS score
    FROM (SELECT DISTINCT monetary_item_value AS v FROM cust) d
),
scored AS (
    SELECT cu.customer_unique_id,
           cu.state,
           c.first_order_date,
           c.last_order_date,
           (sn.snapshot_date - c.last_order_date) AS recency_days,
           c.frequency,
           c.monetary_item_value,
           c.net_revenue,
           rm.score AS r_score,
           fm.score AS f_score,
           mm.score AS m_score
    FROM cust c
    JOIN warehouse.dim_customer cu ON cu.customer_sk = c.customer_sk
    CROSS JOIN snap sn
    JOIN r_map rm ON rm.val = (sn.snapshot_date - c.last_order_date)
    JOIN f_map fm ON fm.val = c.frequency
    JOIN m_map mm ON mm.val = c.monetary_item_value
),
banded AS (
    SELECT s.*,
           CASE WHEN s.r_score >= 4 THEN 'Active'
                WHEN s.r_score = 3  THEN 'Cooling'
                WHEN s.r_score = 2  THEN 'Lapsing'
                ELSE 'Lapsed' END AS r_band,
           CASE WHEN s.f_score = 1 THEN 'F1'
                WHEN s.f_score = 2 THEN 'F2'
                WHEN s.f_score = 3 THEN 'F3'
                ELSE 'F4-5' END AS f_band
    FROM scored s
)
SELECT customer_unique_id,
       state,
       date_trunc('month', first_order_date)::date AS acquisition_month,
       first_order_date,
       last_order_date,
       recency_days,
       frequency,
       monetary_item_value::numeric(14,2),
       net_revenue::numeric(14,2),
       (net_revenue / NULLIF(frequency, 0))::numeric(12,2) AS avg_order_value,
       r_score::smallint,
       f_score::smallint,
       m_score::smallint,
       r_band,
       f_band,
       'R' || r_score || 'F' || f_score AS rfm_cell,
       CASE
           WHEN r_band = 'Active'  AND f_band = 'F1' THEN 'New Customers'
           WHEN r_band = 'Active'  AND f_band = 'F2' THEN 'Potential Loyalists'
           WHEN r_band = 'Active'  AND f_band = 'F3' THEN 'Loyal Customers'
           WHEN r_band = 'Active'                    THEN 'Champions'
           WHEN r_band = 'Cooling' AND f_band = 'F1' THEN 'Promising'
           WHEN r_band = 'Cooling' AND f_band = 'F2' THEN 'Need Attention'
           WHEN r_band = 'Cooling'                   THEN 'Cooling Loyal'
           WHEN r_band = 'Lapsing'                   THEN 'At Risk'
           WHEN f_band IN ('F1','F2')                THEN 'Lost'
           ELSE 'Cannot Lose Them'
       END AS segment,
       frequency > 1 AS is_repeat,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM banded
ORDER BY customer_unique_id;
