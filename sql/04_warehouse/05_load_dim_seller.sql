-- =============================================================================
-- File:      sql/04_warehouse/05_load_dim_seller.sql
-- Grain:     one row per seller (3,095)
-- Sources:   stg.sellers, warehouse.dim_geography
-- Provenance: REAL
-- =============================================================================

INSERT INTO warehouse.dim_seller (
    seller_sk, seller_id, zip_code_prefix, city, state, geo_sk,
    provenance_tag, is_synthetic, load_run_id
)
SELECT row_number() OVER (ORDER BY s.seller_id)::bigint,
       s.seller_id,
       s.zip_code_prefix,
       s.city,
       s.state,
       g.geo_sk,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM stg.sellers s
LEFT JOIN warehouse.dim_geography g ON g.zip_code_prefix = s.zip_code_prefix;
