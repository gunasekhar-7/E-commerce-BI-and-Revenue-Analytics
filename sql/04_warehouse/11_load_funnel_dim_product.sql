-- =============================================================================
-- File:      sql/04_warehouse/11_load_funnel_dim_product.sql
-- Grain:     one row per REES46 product observed in events
-- Sources:   stg.events
-- Provenance: REAL
-- Notes:     Attributes come from the product's latest event, because REES46 has
--            no product master. Deliberately separate from warehouse.dim_product:
--            different retailer, overlapping but unrelated id space (ADR-0001).
--            category_code is kept raw because funnel brands use REES46 taxonomy.
-- =============================================================================

INSERT INTO funnel.dim_product (
    product_sk, product_id, category_id, category_code, category_l1, brand,
    is_category_unknown, provenance_tag, is_synthetic, load_run_id
)
SELECT row_number() OVER (ORDER BY product_id)::bigint,
       product_id,
       category_id,
       category_code,
       category_l1,
       brand,
       category_code IS NULL,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM (
    SELECT DISTINCT ON (product_id)
           product_id, category_id, category_code, category_l1, brand
    FROM stg.events
    WHERE product_id IS NOT NULL
    ORDER BY product_id, event_ts DESC
) latest;
