-- =============================================================================
-- File:      sql/04_warehouse/03_load_dim_customer.sql
-- Grain:     one row per customer_unique_id (96,096)
-- Sources:   stg.customers, warehouse.dim_geography
-- Provenance: REAL
-- Assumes:   A-05 (customer_unique_id is the person), A-14 (Type 1 dimension)
-- Notes:     Address attributes come from the highest order-scoped customer_id.
--            That is a deterministic tie-break, not a slowly-changing history:
--            Olist only exposes the address attached to each order.
-- =============================================================================

INSERT INTO warehouse.dim_customer (
    customer_sk, customer_unique_id, zip_code_prefix, city, state, geo_sk,
    order_scoped_id_count, provenance_tag, is_synthetic, load_run_id
)
WITH latest_address AS (
    SELECT DISTINCT ON (customer_unique_id)
           customer_unique_id, zip_code_prefix, city, state
    FROM stg.customers
    ORDER BY customer_unique_id, customer_id DESC
),
id_counts AS (
    SELECT customer_unique_id, count(*) AS id_count
    FROM stg.customers
    GROUP BY customer_unique_id
)
SELECT row_number() OVER (ORDER BY a.customer_unique_id)::bigint,
       a.customer_unique_id,
       a.zip_code_prefix,
       a.city,
       a.state,
       g.geo_sk,
       c.id_count,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM latest_address a
JOIN id_counts c USING (customer_unique_id)
LEFT JOIN warehouse.dim_geography g ON g.zip_code_prefix = a.zip_code_prefix;
