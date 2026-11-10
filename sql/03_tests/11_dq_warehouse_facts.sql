-- =============================================================================
-- File:        sql/03_tests/11_dq_warehouse_facts.sql
-- Purpose:     9 assertions on fact_sales, fact_payments, fact_reviews
-- Notes:       Every measure is reconciled back to staging, not merely counted.
-- =============================================================================

WITH m AS (
    SELECT count(*) AS n, count(DISTINCT (order_id, order_item_id)) AS uniq
    FROM warehouse.fact_sales
)
SELECT qa.record('DQ-fact_sales-01', 'warehouse.fact_sales', 'uniqueness', 'blocking',
                 'one row per (order_id, order_item_id)',
                 m.n || ' rows, ' || m.uniq || ' unique keys', m.n = m.uniq AND m.n = 112650) FROM m;

WITH m AS (
    SELECT round((SELECT sum(price) FROM warehouse.fact_sales), 2)  AS fact_sum,
           round((SELECT sum(price) FROM stg.order_items), 2)       AS stg_sum
)
SELECT qa.record('DQ-fact_sales-02', 'warehouse.fact_sales', 'reconciliation', 'blocking',
                 'sum(item revenue) equals staging to the cent',
                 m.fact_sum || ' vs ' || m.stg_sum, m.fact_sum = m.stg_sum) FROM m;

WITH m AS (
    SELECT round((SELECT sum(gross_line_value) FROM warehouse.fact_sales), 2) AS fact_sum,
           round((SELECT sum(gross_line_value) FROM stg.order_items), 2)      AS stg_sum
)
SELECT qa.record('DQ-fact_sales-03', 'warehouse.fact_sales', 'reconciliation', 'blocking',
                 'sum(gross_line_value) equals staging to the cent',
                 m.fact_sum || ' vs ' || m.stg_sum, m.fact_sum = m.stg_sum) FROM m;

WITH m AS (
    SELECT count(*) FILTER (WHERE s.status_group = 'realised')          AS realised,
           count(*) FILTER (WHERE f.price_index IS NOT NULL)            AS with_index,
           count(*) FILTER (WHERE s.status_group = 'realised'
                              AND f.price_index IS NULL)                AS missing_index
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
)
SELECT qa.record('DQ-fact_sales-04', 'warehouse.fact_sales', 'coverage', 'blocking',
                 'all 110,197 realised lines carry a price index',
                 m.realised || ' realised, ' || m.with_index || ' indexed, ' ||
                 m.missing_index || ' missing',
                 m.realised = 110197 AND m.missing_index = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM warehouse.fact_sales
    WHERE delivered_date_key IS NOT NULL AND delivered_date_key < purchase_date_key
)
SELECT qa.record('DQ-fact_sales-05', 'warehouse.fact_sales', 'temporal', 'blocking',
                 'no delivery date key before its purchase date key',
                 m.n || ' violations', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n,
           round((SELECT sum(payment_value) FROM warehouse.fact_payments), 2)  AS fact_sum,
           round((SELECT sum(payment_value) FROM stg.order_payments), 2)       AS stg_sum
    FROM warehouse.fact_payments
)
SELECT qa.record('DQ-fact_payments-01', 'warehouse.fact_payments', 'reconciliation', 'blocking',
                 '103,886 rows and sum(payment_value) equals staging',
                 m.n || ' rows, ' || m.fact_sum || ' vs ' || m.stg_sum,
                 m.n = 103886 AND m.fact_sum = m.stg_sum) FROM m;

WITH m AS (
    SELECT count(*) FILTER (WHERE NOT is_valid_installments) AS invalid
    FROM warehouse.fact_payments
)
SELECT qa.record('DQ-fact_payments-02', 'warehouse.fact_payments', 'business_rule', 'warning',
                 '2 records flagged installments < 1 (A-48)',
                 m.invalid || ' flagged', m.invalid = 2) FROM m;

WITH m AS (
    SELECT count(*) AS n,
           round((SELECT avg(review_score) FROM warehouse.fact_reviews), 4) AS fact_avg,
           round((SELECT avg(review_score) FROM stg.order_reviews), 4)      AS stg_avg
    FROM warehouse.fact_reviews
)
SELECT qa.record('DQ-fact_reviews-01', 'warehouse.fact_reviews', 'reconciliation', 'blocking',
                 '98,410 reviews and matching mean score',
                 m.n || ' rows, avg ' || m.fact_avg || ' vs ' || m.stg_avg,
                 m.n = 98410 AND m.fact_avg = m.stg_avg) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM warehouse.fact_reviews WHERE response_hours < 0
)
SELECT qa.record('DQ-fact_reviews-02', 'warehouse.fact_reviews', 'temporal', 'warning',
                 'no negative response time', m.n || ' violations', m.n = 0) FROM m;
