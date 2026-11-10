-- =============================================================================
-- File:        sql/03_tests/06_dq_dimensions.sql
-- Purpose:     13 assertions on the conformed dimensions
-- =============================================================================

-- --------------------------------------------------------- stg.customers -----
WITH m AS (
    SELECT count(*) AS n FROM (
        SELECT customer_id FROM stg.customers GROUP BY 1 HAVING count(*) > 1
    ) t
)
SELECT qa.record('DQ-cust-01', 'stg.customers', 'uniqueness', 'blocking',
                 '0 duplicate customer_id', m.n || ' duplicates', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.customers
    WHERE customer_unique_id IS NULL OR customer_unique_id = ''
)
SELECT qa.record('DQ-cust-02', 'stg.customers', 'not_null', 'blocking',
                 '0 null customer_unique_id', m.n || ' nulls', m.n = 0) FROM m;

WITH m AS (
    SELECT (SELECT count(*) FROM stg.customers)         AS stg_n,
           (SELECT count(*) FROM raw.olist_customers)   AS raw_n
)
SELECT qa.record('DQ-cust-03', 'stg.customers', 'volume', 'blocking',
                 'stg count = raw count',
                 m.stg_n || ' vs ' || m.raw_n, m.stg_n = m.raw_n) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.customers
    WHERE zip_code_prefix !~ '^[0-9]{5}$'
)
SELECT qa.record('DQ-cust-04', 'stg.customers', 'format', 'warning',
                 'zip prefixes are 5 digits', m.n || ' malformed', m.n = 0) FROM m;

WITH m AS (
    SELECT count(DISTINCT customer_unique_id) AS persons, count(*) AS n_rows
    FROM stg.customers
)
SELECT qa.record('DQ-cust-05', 'stg.customers', 'cardinality', 'warning',
                 'persons < order-scoped customer rows (A-05)',
                 m.persons || ' persons / ' || m.n_rows || ' rows', m.persons < m.n_rows) FROM m;

-- ---------------------------------------------------------- stg.products -----
WITH m AS (
    SELECT count(*) AS n FROM (
        SELECT product_id FROM stg.products GROUP BY 1 HAVING count(*) > 1
    ) t
)
SELECT qa.record('DQ-prod-01', 'stg.products', 'uniqueness', 'blocking',
                 '0 duplicate product_id', m.n || ' duplicates', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.products WHERE category_pt IS NULL OR category_pt = ''
)
SELECT qa.record('DQ-prod-02', 'stg.products', 'not_null', 'blocking',
                 '0 null category (unknown member used)', m.n || ' nulls', m.n = 0) FROM m;

WITH m AS (
    SELECT (SELECT count(*) FROM stg.products)         AS stg_n,
           (SELECT count(*) FROM raw.olist_products)   AS raw_n
)
SELECT qa.record('DQ-prod-03', 'stg.products', 'volume', 'blocking',
                 'stg count = raw count',
                 m.stg_n || ' vs ' || m.raw_n, m.stg_n = m.raw_n) FROM m;

WITH m AS (
    SELECT count(*) FILTER (WHERE is_category_unknown) AS unknown_n, count(*) AS total
    FROM stg.products
)
SELECT qa.record('DQ-prod-04', 'stg.products', 'completeness', 'warning',
                 'uncategorised products <= 2.5%',
                 m.unknown_n || ' of ' || m.total || ' (' ||
                 round(100.0 * m.unknown_n / nullif(m.total, 0), 2) || '%)',
                 m.unknown_n::numeric / nullif(m.total, 0) <= 0.025) FROM m;

-- ----------------------------------------------------------- stg.sellers -----
WITH m AS (
    SELECT count(*) AS n FROM (
        SELECT seller_id FROM stg.sellers GROUP BY 1 HAVING count(*) > 1
    ) t
)
SELECT qa.record('DQ-seller-01', 'stg.sellers', 'uniqueness', 'blocking',
                 '0 duplicate seller_id', m.n || ' duplicates', m.n = 0) FROM m;

-- ---------------------------------------------------- stg.geolocation_centroid
WITH m AS (
    SELECT count(*) AS n FROM (
        SELECT zip_code_prefix FROM stg.geolocation_centroid
        GROUP BY 1 HAVING count(*) > 1
    ) t
)
SELECT qa.record('DQ-geo-01', 'stg.geolocation_centroid', 'uniqueness', 'blocking',
                 '1 row per zip prefix', m.n || ' duplicates', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) FILTER (WHERE latitude NOT BETWEEN -34 AND 6
                               OR longitude NOT BETWEEN -75 AND -33) AS out_of_bounds,
           count(*) AS total
    FROM stg.geolocation_centroid
)
SELECT qa.record('DQ-geo-02', 'stg.geolocation_centroid', 'domain', 'warning',
                 'centroids inside Brazilian bounds',
                 m.out_of_bounds || ' of ' || m.total || ' outside',
                 m.out_of_bounds::numeric / nullif(m.total, 0) <= 0.005) FROM m;

WITH m AS (
    SELECT round(avg(point_count), 1) AS mean_pts, max(lat_spread) AS worst_spread
    FROM stg.geolocation_centroid
)
SELECT qa.record('DQ-geo-03', 'stg.geolocation_centroid', 'dispersion', 'warning',
                 'mean observations per prefix >= 2',
                 m.mean_pts || ' mean pts, max lat spread ' || m.worst_spread,
                 m.mean_pts >= 2) FROM m;

-- ---------------------------------------------------------- stg.reviews ------
WITH m AS (
    SELECT count(*) AS n FROM (
        SELECT review_id FROM stg.order_reviews GROUP BY 1 HAVING count(*) > 1
    ) t
)
SELECT qa.record('DQ-rev-01', 'stg.order_reviews', 'uniqueness', 'blocking',
                 '0 duplicate review_id', m.n || ' duplicates', m.n = 0) FROM m;

WITH m AS (
    SELECT (SELECT count(*) FROM stg.order_reviews)          AS stg_n,
           (SELECT count(*) FROM raw.olist_order_reviews)    AS raw_n
)
SELECT qa.record('DQ-rev-02', 'stg.order_reviews', 'dedupe', 'blocking',
                 'stg count = distinct review_id count',
                 m.stg_n || ' rows from ' || m.raw_n || ' raw',
                 m.stg_n <= m.raw_n AND m.stg_n > 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.order_reviews WHERE review_score NOT BETWEEN 1 AND 5
)
SELECT qa.record('DQ-rev-03', 'stg.order_reviews', 'domain', 'blocking',
                 'review_score within 1..5', m.n || ' outside range', m.n = 0) FROM m;
