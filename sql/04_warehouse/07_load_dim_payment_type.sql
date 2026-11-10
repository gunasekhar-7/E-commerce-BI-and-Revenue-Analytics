-- =============================================================================
-- File:      sql/04_warehouse/07_load_dim_payment_type.sql
-- Grain:     one row per payment type (5)
-- Sources:   stg.order_payments
-- Provenance: REAL
-- =============================================================================

INSERT INTO warehouse.dim_payment_type (
    payment_type_sk, payment_type, provenance_tag, is_synthetic, load_run_id
)
SELECT row_number() OVER (ORDER BY payment_type)::integer,
       payment_type,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM (SELECT DISTINCT payment_type FROM stg.order_payments) t;
