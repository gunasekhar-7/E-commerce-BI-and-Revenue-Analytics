-- =============================================================================
-- File:        sql/02_staging/03_stg_sellers.sql
-- Grain:       one row per seller
-- Provenance:  REAL
-- =============================================================================

TRUNCATE stg.sellers;

INSERT INTO stg.sellers (seller_id, zip_code_prefix, city, state)
SELECT trim(seller_id),
       lpad(trim(seller_zip_code_prefix), 5, '0'),
       lower(trim(seller_city)),
       upper(trim(seller_state))
FROM raw.olist_sellers
WHERE seller_id IS NOT NULL
GROUP BY 1, 2, 3, 4;
