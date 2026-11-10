-- =============================================================================
-- File:      sql/04_warehouse/02_load_dim_geography.sql
-- Grain:     one row per zip prefix (19,015)
-- Sources:   stg.geolocation_centroid
-- Provenance: REAL
-- Assumes:   A-09 (mean coordinates; dispersion retained)
-- =============================================================================

INSERT INTO warehouse.dim_geography (
    geo_sk, zip_code_prefix, latitude, longitude, city, state, point_count,
    lat_spread, is_single_observation, provenance_tag, is_synthetic, load_run_id
)
SELECT row_number() OVER (ORDER BY zip_code_prefix)::bigint,
       zip_code_prefix,
       latitude,
       longitude,
       city,
       state,
       point_count,
       lat_spread,
       point_count = 1,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM stg.geolocation_centroid;
