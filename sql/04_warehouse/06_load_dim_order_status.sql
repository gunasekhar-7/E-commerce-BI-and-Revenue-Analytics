-- =============================================================================
-- File:      sql/04_warehouse/06_load_dim_order_status.sql
-- Grain:     one row per distinct order status (8)
-- Sources:   stg.orders
-- Provenance: REAL
-- Assumes:   A-03 (delivered = realised), A-07 (cancelled rows retained)
-- =============================================================================

INSERT INTO warehouse.dim_order_status (
    status_sk, order_status, is_realised, is_cancelled, status_group,
    provenance_tag, is_synthetic, load_run_id
)
SELECT row_number() OVER (ORDER BY order_status)::integer,
       order_status,
       is_realised,
       is_cancelled,
       CASE WHEN is_realised THEN 'realised'
            WHEN is_cancelled THEN 'lost'
            ELSE 'in_flight' END,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM (
    SELECT DISTINCT order_status, is_realised, is_cancelled
    FROM stg.orders
) s;
