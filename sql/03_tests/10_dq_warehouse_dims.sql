-- =============================================================================
-- File:        sql/03_tests/10_dq_warehouse_dims.sql
-- Purpose:     10 assertions on the star-schema dimensions
-- =============================================================================

WITH m AS (
    SELECT count(*) AS n FROM warehouse.dim_date
    WHERE date_key <> year * 10000 + month * 100 + day_of_month
)
SELECT qa.record('DQ-dim_date-01', 'warehouse.dim_date', 'key_integrity', 'blocking',
                 'date_key = YYYYMMDD of full_date', m.n || ' mismatches', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS rows, max(full_date) - min(full_date) + 1 AS span_days
    FROM warehouse.dim_date
)
SELECT qa.record('DQ-dim_date-02', 'warehouse.dim_date', 'completeness', 'blocking',
                 'no gaps in the calendar', m.rows || ' rows over ' || m.span_days || ' days',
                 m.rows::numeric = m.span_days) FROM m;

WITH m AS (
    SELECT (SELECT min(full_date) FROM warehouse.dim_date)               AS dim_min,
           (SELECT max(full_date) FROM warehouse.dim_date)               AS dim_max,
           (SELECT min(purchase_date) FROM stg.orders)                   AS olist_min,
           (SELECT max(event_date) FROM stg.events)                      AS rees_max
)
SELECT qa.record('DQ-dim_date-03', 'warehouse.dim_date', 'coverage', 'blocking',
                 'dimension spans both retailers'' periods',
                 m.dim_min || ' .. ' || m.dim_max || ' vs needed ' || m.olist_min || ' .. ' || m.rees_max,
                 m.dim_min <= m.olist_min AND m.dim_max >= m.rees_max) FROM m;

WITH m AS (
    SELECT count(*) AS n, count(DISTINCT customer_unique_id) AS uniq
    FROM warehouse.dim_customer
)
SELECT qa.record('DQ-dim_customer-01', 'warehouse.dim_customer', 'uniqueness', 'blocking',
                 'one row per customer_unique_id, 96,096 rows',
                 m.n || ' rows, ' || m.uniq || ' unique', m.n = m.uniq AND m.n = 96096) FROM m;

WITH m AS (
    SELECT count(*) FILTER (WHERE geo_sk IS NOT NULL) AS with_geo, count(*) AS total
    FROM warehouse.dim_customer
)
SELECT qa.record('DQ-dim_customer-02', 'warehouse.dim_customer', 'coverage', 'warning',
                 'customers with a resolvable geo_sk >= 95%',
                 m.with_geo || ' of ' || m.total || ' (' ||
                 round(100.0 * m.with_geo / nullif(m.total, 0), 2) || '%)',
                 m.with_geo::numeric / nullif(m.total, 0) >= 0.95) FROM m;

WITH m AS (
    SELECT count(*) AS n,
           count(*) FILTER (WHERE category_l1 IS NULL OR category_l1 = '') AS bad_l1
    FROM warehouse.dim_product
)
SELECT qa.record('DQ-dim_product-01', 'warehouse.dim_product', 'not_null', 'blocking',
                 '32,951 products, every one with a category_l1',
                 m.n || ' rows, ' || m.bad_l1 || ' missing l1',
                 m.n = 32951 AND m.bad_l1 = 0) FROM m;

WITH m AS (
    SELECT count(*) AS unknown_rows FROM warehouse.dim_product WHERE is_category_unknown
)
SELECT qa.record('DQ-dim_product-02', 'warehouse.dim_product', 'business_rule', 'blocking',
                 'unknown category member exists (A-10)', m.unknown_rows || ' rows', m.unknown_rows > 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM warehouse.dim_seller
)
SELECT qa.record('DQ-dim_seller-01', 'warehouse.dim_seller', 'volume', 'blocking',
                 '3,095 sellers', m.n || ' rows', m.n = 3095) FROM m;

WITH m AS (
    SELECT count(*) AS n, count(*) FILTER (WHERE is_realised) AS realised
    FROM warehouse.dim_order_status
)
SELECT qa.record('DQ-dim_order_status-01', 'warehouse.dim_order_status', 'business_rule', 'blocking',
                 '8 statuses, exactly one realised',
                 m.n || ' statuses, ' || m.realised || ' realised',
                 m.n = 8 AND m.realised = 1) FROM m;

WITH m AS (
    SELECT count(*) AS n, count(DISTINCT zip_code_prefix) AS uniq
    FROM warehouse.dim_geography
)
SELECT qa.record('DQ-dim_geography-01', 'warehouse.dim_geography', 'uniqueness', 'blocking',
                 '19,015 zip prefixes, one row each',
                 m.n || ' rows, ' || m.uniq || ' unique', m.n = m.uniq AND m.n = 19015) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM warehouse.dim_payment_type
)
SELECT qa.record('DQ-dim_payment_type-01', 'warehouse.dim_payment_type', 'volume', 'blocking',
                 '5 payment types', m.n || ' rows', m.n = 5) FROM m;
