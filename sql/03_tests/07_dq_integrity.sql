-- =============================================================================
-- File:        sql/03_tests/07_dq_integrity.sql
-- Purpose:     7 referential-integrity assertions across the staging layer
-- Notes:       Orphans here would silently drop revenue further downstream, so
--              these are blocking. Measured zero orphans in Phase 2.
-- =============================================================================

WITH m AS (
    SELECT count(*) AS n
    FROM stg.order_items i
    LEFT JOIN stg.orders o USING (order_id)
    WHERE o.order_id IS NULL
)
SELECT qa.record('DQ-ref-01', 'stg.order_items', 'referential', 'blocking',
                 '0 item lines without an order', m.n || ' orphans', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n
    FROM stg.order_items i
    LEFT JOIN stg.products p USING (product_id)
    WHERE p.product_id IS NULL
)
SELECT qa.record('DQ-ref-02', 'stg.order_items', 'referential', 'blocking',
                 '0 item lines without a product', m.n || ' orphans', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n
    FROM stg.order_items i
    LEFT JOIN stg.sellers s USING (seller_id)
    WHERE s.seller_id IS NULL
)
SELECT qa.record('DQ-ref-03', 'stg.order_items', 'referential', 'blocking',
                 '0 item lines without a seller', m.n || ' orphans', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n
    FROM stg.orders o
    LEFT JOIN stg.customers c USING (customer_id)
    WHERE c.customer_id IS NULL
)
SELECT qa.record('DQ-ref-04', 'stg.orders', 'referential', 'blocking',
                 '0 orders without a customer', m.n || ' orphans', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n
    FROM stg.order_payments p
    LEFT JOIN stg.orders o USING (order_id)
    WHERE o.order_id IS NULL
)
SELECT qa.record('DQ-ref-05', 'stg.order_payments', 'referential', 'blocking',
                 '0 payments without an order', m.n || ' orphans', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n
    FROM stg.order_reviews r
    LEFT JOIN stg.orders o USING (order_id)
    WHERE o.order_id IS NULL
)
SELECT qa.record('DQ-ref-06', 'stg.order_reviews', 'referential', 'blocking',
                 '0 reviews without an order', m.n || ' orphans', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) FILTER (WHERE g.zip_code_prefix IS NOT NULL) AS matched,
           count(*)                                             AS total
    FROM stg.orders o
    JOIN stg.customers c USING (customer_id)
    LEFT JOIN stg.geolocation_centroid g USING (zip_code_prefix)
)
SELECT qa.record('DQ-ref-07', 'stg.orders', 'coverage', 'warning',
                 'orders with a resolvable geo centroid >= 95%',
                 m.matched || ' of ' || m.total || ' (' ||
                 round(100.0 * m.matched / nullif(m.total, 0), 2) || '%)',
                 m.matched::numeric / nullif(m.total, 0) >= 0.95) FROM m;
