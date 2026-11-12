-- =============================================================================
-- File:      sql/04_warehouse/04_load_dim_product.sql
-- Grain:     one row per product (32,951)
-- Sources:   stg.products
-- Provenance: REAL
-- Assumes:   A-10 (unknown category member), A-33 (English category label)
-- Notes:     category_l1 is the leading stem of the underscore-separated Portuguese
--            category label, giving a coarser drill level above category_en.
-- =============================================================================

INSERT INTO warehouse.dim_product (
    product_sk, product_id, category_pt, category_en, category_l1,
    is_category_unknown, weight_g, length_cm, height_cm, width_cm, volume_cm3,
    photos_qty, name_length, description_length, is_dimension_complete,
    provenance_tag, is_synthetic, load_run_id
)
SELECT row_number() OVER (ORDER BY product_id)::bigint,
       product_id,
       category_pt,
       category_en,
       split_part(category_pt, '_', 1),
       is_category_unknown,
       weight_g,
       length_cm,
       height_cm,
       width_cm,
       volume_cm3,
       photos_qty,
       name_length,
       description_length,
       (weight_g IS NOT NULL AND length_cm IS NOT NULL
        AND height_cm IS NOT NULL AND width_cm IS NOT NULL),
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM stg.products;
