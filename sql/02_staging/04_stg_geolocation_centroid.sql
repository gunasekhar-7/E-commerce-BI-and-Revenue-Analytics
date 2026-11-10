-- =============================================================================
-- File:        sql/02_staging/04_stg_geolocation_centroid.sql
-- Grain:       one row per zip_code_prefix
-- Provenance:  REAL (derived centroid)
-- Assumes:     A-09 — 1,000,163 observations collapse to one centroid per prefix;
--              lat_spread records dispersion so the approximation is visible and
--              can be excluded downstream if it is ever too wide.
-- =============================================================================

TRUNCATE stg.geolocation_centroid;

WITH typed AS (
    SELECT lpad(trim(geolocation_zip_code_prefix), 5, '0') AS zip_code_prefix,
           stg.safe_num(geolocation_lat)                    AS lat,
           stg.safe_num(geolocation_lng)                    AS lng,
           lower(trim(geolocation_city))                    AS city,
           upper(trim(geolocation_state))                   AS state
    FROM raw.olist_geolocation
)
INSERT INTO stg.geolocation_centroid
       (zip_code_prefix, latitude, longitude, city, state, point_count, lat_spread)
SELECT zip_code_prefix,
       round(avg(lat), 7)                                   AS latitude,
       round(avg(lng), 7)                                   AS longitude,
       mode() WITHIN GROUP (ORDER BY city)                  AS city,
       mode() WITHIN GROUP (ORDER BY state)                 AS state,
       count(*)                                             AS point_count,
       round(max(lat) - min(lat), 7)                        AS lat_spread
FROM typed
WHERE zip_code_prefix IS NOT NULL AND lat IS NOT NULL AND lng IS NOT NULL
GROUP BY zip_code_prefix;
