-- =============================================================================
-- File:        sql/02_staging/08_stg_order_payments.sql
-- Grain:       one row per payment record
-- Provenance:  REAL
-- Notes:       Used for installment analysis (KPI-D-07) and as a reconciliation
--              cross-check against items; revenue is NOT taken from here (A-08).
-- =============================================================================

TRUNCATE stg.order_payments;

WITH typed AS (
    SELECT trim(order_id)                              AS order_id,
           stg.safe_num(payment_sequential)::int         AS payment_sequential,
           lower(trim(payment_type))                     AS payment_type,
           coalesce(stg.safe_num(payment_installments), 1)::int AS installments,
           stg.safe_num(payment_value)                   AS payment_value,
           CASE
               WHEN stg.safe_num(payment_sequential) IS NULL THEN 'unparseable payment_sequential'
               WHEN stg.safe_num(payment_value) IS NULL THEN 'unparseable payment_value'
               WHEN stg.safe_num(payment_value) < 0 THEN 'negative payment_value'
               WHEN lower(trim(payment_type)) IS NULL OR lower(trim(payment_type)) = '' THEN 'null payment_type'
           END AS reject_reason
    FROM raw.olist_order_payments
),
rejected AS (
    INSERT INTO qa.rejected_rows (source_table, reason, row_data, run_id)
    SELECT 'stg.order_payments', reject_reason, to_jsonb(t),
           nullif(current_setting('app.run_id', true), '')::uuid
    FROM typed t
    WHERE reject_reason IS NOT NULL
    RETURNING 1
)
INSERT INTO stg.order_payments
       (order_id, payment_sequential, payment_type, installments, payment_value)
SELECT order_id, payment_sequential, payment_type, installments, payment_value
FROM typed
WHERE reject_reason IS NULL
ON CONFLICT (order_id, payment_sequential) DO NOTHING;
