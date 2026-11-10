-- =============================================================================
-- File:        sql/02_staging/01_stg_category_translation.sql
-- Grain:       one row per Portuguese category label
-- Provenance:  REAL
-- Idempotent:  yes (truncate + insert)
-- =============================================================================

TRUNCATE stg.category_translation;

INSERT INTO stg.category_translation (product_category_name, product_category_en)
SELECT DISTINCT ON (trim(product_category_name))
       trim(product_category_name)              AS product_category_name,
       initcap(replace(trim(product_category_name_english), '_', ' ')) AS product_category_en
FROM raw.olist_category_translation
WHERE product_category_name IS NOT NULL
ORDER BY trim(product_category_name);
