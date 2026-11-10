-- =============================================================================
-- File:        sql/02_staging/05_stg_products.sql
-- Grain:       one row per product
-- Provenance:  REAL
-- Assumes:     A-10 — a null category becomes the 'unknown' member so joins never
--              drop revenue. is_category_unknown keeps that visible.
-- =============================================================================

TRUNCATE stg.products;

WITH typed AS (
    SELECT trim(p.product_id)                          AS product_id,
           lower(trim(p.product_category_name))        AS category_pt_raw,
           stg.safe_num(p.product_weight_g)            AS weight_g_raw,
           stg.safe_num(p.product_length_cm)           AS length_raw,
           stg.safe_num(p.product_height_cm)           AS height_raw,
           stg.safe_num(p.product_width_cm)            AS width_raw,
           stg.safe_num(p.product_photos_qty)          AS photos_raw,
           stg.safe_num(p.product_name_lenght)         AS name_len_raw,
           stg.safe_num(p.product_description_lenght)  AS desc_len_raw
    FROM raw.olist_products p
)
INSERT INTO stg.products
       (product_id, category_pt, category_en, is_category_unknown,
        weight_g, length_cm, height_cm, width_cm, volume_cm3,
        photos_qty, name_length, description_length)
SELECT p.product_id,
       coalesce(p.category_pt_raw, 'unknown')                      AS category_pt,
       coalesce(t.product_category_en, p.category_pt_raw, 'unknown') AS category_en,
       p.category_pt_raw IS NULL                                   AS is_category_unknown,
       p.weight_g_raw::int,
       p.length_raw::int,
       p.height_raw::int,
       p.width_raw::int,
       round(p.length_raw * p.height_raw * p.width_raw, 2)         AS volume_cm3,
       p.photos_raw::int,
       p.name_len_raw::int,
       p.desc_len_raw::int
FROM typed p
LEFT JOIN stg.category_translation t
       ON t.product_category_name = p.category_pt_raw
WHERE p.product_id IS NOT NULL
GROUP BY p.product_id, p.category_pt_raw, t.product_category_en,
         p.weight_g_raw, p.length_raw, p.height_raw, p.width_raw,
         p.photos_raw, p.name_len_raw, p.desc_len_raw;
