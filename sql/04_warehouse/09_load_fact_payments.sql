-- =============================================================================
-- File:      sql/04_warehouse/09_load_fact_payments.sql
-- Business:  BQ-R-05 (payment mix), BQ-R-08 (installment behaviour)
-- Grain:     one row per payment record (103,886)
-- KPIs:      KPI-R-03, KPI-R-15
-- Sources:   stg.order_payments, stg.orders, stg.customers
-- Provenance: REAL
-- Assumes:   A-08 (payment tail), A-48 (installments < 1 flagged, not repaired)
-- =============================================================================

INSERT INTO warehouse.fact_payments (
    order_id, payment_sequential, purchase_date_key, customer_sk, payment_type_sk,
    payment_value, installments, is_valid_installments,
    provenance_tag, is_synthetic, load_run_id
)
SELECT pay.order_id,
       pay.payment_sequential,
       to_char(o.purchase_date, 'YYYYMMDD')::integer,
       c.customer_sk,
       pt.payment_type_sk,
       pay.payment_value,
       pay.installments,
       pay.installments >= 1,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM stg.order_payments pay
JOIN stg.orders o             ON o.order_id = pay.order_id        -- N:1 payments -> orders
JOIN stg.customers cu         ON cu.customer_id = o.customer_id
JOIN warehouse.dim_customer c ON c.customer_unique_id = cu.customer_unique_id
JOIN warehouse.dim_payment_type pt ON pt.payment_type = pay.payment_type;
