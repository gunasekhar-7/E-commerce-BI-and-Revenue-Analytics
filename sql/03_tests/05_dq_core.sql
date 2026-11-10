-- =============================================================================
-- File:        sql/03_tests/05_dq_core.sql
-- Purpose:     18 assertions on stg.orders, stg.order_items, stg.order_payments
-- Severity:    blocking = the warehouse must not be built on this layer
-- =============================================================================

-- ------------------------------------------------------------ stg.orders -----
WITH m AS (
    SELECT count(*) AS n FROM (
        SELECT order_id FROM stg.orders GROUP BY 1 HAVING count(*) > 1
    ) t
)
SELECT qa.record('DQ-orders-01', 'stg.orders', 'uniqueness', 'blocking',
                 '0 duplicate order_id', m.n || ' duplicates', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.orders WHERE purchase_at IS NULL
)
SELECT qa.record('DQ-orders-02', 'stg.orders', 'not_null', 'blocking',
                 '0 null purchase_at', m.n || ' nulls', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.orders
    WHERE order_status NOT IN ('delivered','shipped','canceled','unavailable',
                               'invoiced','processing','created','approved')
)
SELECT qa.record('DQ-orders-03', 'stg.orders', 'domain', 'blocking',
                 'status within documented 8-value set', m.n || ' outside set', m.n = 0) FROM m;

WITH m AS (
    SELECT (SELECT count(*) FROM stg.orders)         AS stg_n,
           (SELECT count(*) FROM raw.olist_orders)   AS raw_n
)
SELECT qa.record('DQ-orders-04', 'stg.orders', 'volume', 'blocking',
                 'stg count = raw count',
                 m.stg_n || ' vs ' || m.raw_n, m.stg_n = m.raw_n) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.orders
    WHERE delivered_customer_at IS NOT NULL AND delivered_customer_at < purchase_at
)
SELECT qa.record('DQ-orders-05', 'stg.orders', 'temporal', 'blocking',
                 '0 deliveries before purchase', m.n || ' violations', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.orders
    WHERE approved_at IS NOT NULL AND approved_at < purchase_at
)
SELECT qa.record('DQ-orders-06', 'stg.orders', 'temporal', 'warning',
                 '0 approvals before purchase', m.n || ' violations', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.orders
    WHERE estimated_delivery_at IS NOT NULL AND estimated_delivery_at < purchase_at
)
SELECT qa.record('DQ-orders-07', 'stg.orders', 'temporal', 'blocking',
                 '0 estimates before purchase', m.n || ' violations', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) FILTER (WHERE is_realised AND delivered_customer_at IS NULL) AS missing,
           count(*) FILTER (WHERE is_realised)                                  AS delivered
    FROM stg.orders
)
SELECT qa.record('DQ-orders-08', 'stg.orders', 'completeness', 'warning',
                 'delivered orders missing delivery date <= 0.05%',
                 m.missing || ' of ' || m.delivered || ' (' ||
                 round(100.0 * m.missing / nullif(m.delivered, 0), 4) || '%)',
                 m.missing::numeric / nullif(m.delivered, 0) <= 0.0005) FROM m;

-- --------------------------------------------------------- stg.order_items --
WITH m AS (
    SELECT count(*) AS n FROM (
        SELECT order_id, order_item_id FROM stg.order_items
        GROUP BY 1, 2 HAVING count(*) > 1
    ) t
)
SELECT qa.record('DQ-items-01', 'stg.order_items', 'uniqueness', 'blocking',
                 '0 duplicate (order_id, order_item_id)', m.n || ' duplicates', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.order_items WHERE price < 0
)
SELECT qa.record('DQ-items-02', 'stg.order_items', 'domain', 'blocking',
                 '0 negative prices', m.n || ' negatives', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.order_items WHERE freight_value < 0
)
SELECT qa.record('DQ-items-03', 'stg.order_items', 'domain', 'blocking',
                 '0 negative freight', m.n || ' negatives', m.n = 0) FROM m;

WITH m AS (
    SELECT (SELECT count(*) FROM stg.order_items)         AS stg_n,
           (SELECT count(*) FROM raw.olist_order_items)   AS raw_n
)
SELECT qa.record('DQ-items-04', 'stg.order_items', 'volume', 'blocking',
                 'stg count = raw count',
                 m.stg_n || ' vs ' || m.raw_n, m.stg_n = m.raw_n) FROM m;

WITH m AS (
    SELECT round((SELECT sum(price) FROM stg.order_items), 2)                    AS stg_sum,
           round((SELECT sum(stg.safe_num(price)) FROM raw.olist_order_items), 2) AS raw_sum
)
SELECT qa.record('DQ-items-05', 'stg.order_items', 'reconciliation', 'blocking',
                 'sum(price) equals source to the cent',
                 m.stg_sum || ' vs ' || m.raw_sum, m.stg_sum = m.raw_sum) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.order_items
    WHERE product_id IS NULL OR product_id = ''
)
SELECT qa.record('DQ-items-06', 'stg.order_items', 'not_null', 'blocking',
                 '0 null product_id', m.n || ' nulls', m.n = 0) FROM m;

-- ------------------------------------------------------ stg.order_payments --
WITH m AS (
    SELECT count(*) AS n FROM (
        SELECT order_id, payment_sequential FROM stg.order_payments
        GROUP BY 1, 2 HAVING count(*) > 1
    ) t
)
SELECT qa.record('DQ-pay-01', 'stg.order_payments', 'uniqueness', 'blocking',
                 '0 duplicate (order_id, payment_sequential)', m.n || ' duplicates', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.order_payments
    WHERE payment_type NOT IN ('credit_card','boleto','voucher','debit_card','not_defined')
)
SELECT qa.record('DQ-pay-02', 'stg.order_payments', 'domain', 'blocking',
                 'payment_type within 5-value set', m.n || ' outside set', m.n = 0) FROM m;

WITH m AS (
    SELECT (SELECT count(*) FROM stg.order_payments)         AS stg_n,
           (SELECT count(*) FROM raw.olist_order_payments)   AS raw_n
)
SELECT qa.record('DQ-pay-03', 'stg.order_payments', 'volume', 'blocking',
                 'stg count = raw count',
                 m.stg_n || ' vs ' || m.raw_n, m.stg_n = m.raw_n) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.order_payments WHERE installments < 1
)
SELECT qa.record('DQ-pay-04', 'stg.order_payments', 'domain', 'warning',
                 '0 installments below 1', m.n || ' violations', m.n = 0) FROM m;

-- Makes the one imputation in this layer visible instead of buried (A-48).
WITH m AS (
    SELECT count(*) FILTER (WHERE stg.safe_num(payment_installments) IS NULL) AS nulls,
           count(*) FILTER (WHERE stg.safe_num(payment_installments) = 0)     AS zeros,
           count(*)                                                           AS total
    FROM raw.olist_order_payments
)
SELECT qa.record('DQ-pay-05', 'stg.order_payments', 'imputation', 'warning',
                 'NULL installments (coalesced to 1, A-48) <= 1% of rows',
                 m.nulls || ' NULL (' || round(100.0 * m.nulls / nullif(m.total, 0), 4) ||
                 '%), ' || m.zeros || ' explicit zeros',
                 m.nulls::numeric / nullif(m.total, 0) <= 0.01) FROM m;
