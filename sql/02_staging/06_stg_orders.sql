-- =============================================================================
-- File:        sql/02_staging/06_stg_orders.sql
-- Grain:       one row per order
-- Provenance:  REAL
-- Assumes:     A-03 (delivered = realised), A-07 (cancellations retained)
-- Notes:       Dates are cast with stg.safe_ts; a row whose purchase timestamp
--              cannot be parsed is routed to qa.rejected_rows, never silently
--              defaulted. purchase_month is materialised because cohort work
--              groups by it repeatedly.
-- =============================================================================

TRUNCATE stg.orders;

WITH typed AS (
    SELECT trim(order_id)                          AS order_id,
           trim(customer_id)                       AS customer_id,
           lower(trim(order_status))               AS order_status,
           stg.safe_ts(order_purchase_timestamp)      AS purchase_at,
           stg.safe_ts(order_approved_at)             AS approved_at,
           stg.safe_ts(order_delivered_carrier_date)  AS delivered_carrier_at,
           stg.safe_ts(order_delivered_customer_date) AS delivered_customer_at,
           stg.safe_ts(order_estimated_delivery_date) AS estimated_delivery_at,
           CASE
               WHEN order_id IS NULL OR trim(order_id) = '' THEN 'null order_id'
               WHEN customer_id IS NULL OR trim(customer_id) = '' THEN 'null customer_id'
               WHEN stg.safe_ts(order_purchase_timestamp) IS NULL THEN 'unparseable purchase timestamp'
               WHEN lower(trim(order_status)) NOT IN
                    ('delivered','shipped','canceled','unavailable','invoiced',
                     'processing','created','approved') THEN 'unknown order_status'
           END AS reject_reason
    FROM raw.olist_orders
),
deduped AS (
    SELECT DISTINCT ON (order_id) * FROM typed ORDER BY order_id, purchase_at NULLS LAST
),
rejected AS (
    INSERT INTO qa.rejected_rows (source_table, source_file, reason, row_data, run_id)
    SELECT 'stg.orders', 'olist_orders_dataset.csv', d.reject_reason, to_jsonb(d),
           nullif(current_setting('app.run_id', true), '')::uuid
    FROM deduped d
    WHERE d.reject_reason IS NOT NULL
    RETURNING 1
)
INSERT INTO stg.orders
       (order_id, customer_id, order_status, is_realised, is_cancelled,
        purchase_at, approved_at, delivered_carrier_at, delivered_customer_at,
        estimated_delivery_at, purchase_date, purchase_month,
        delivery_days, estimated_days, is_late_delivery)
SELECT order_id,
       customer_id,
       order_status,
       order_status = 'delivered'                         AS is_realised,
       order_status IN ('canceled','unavailable')          AS is_cancelled,
       purchase_at,
       approved_at,
       delivered_carrier_at,
       delivered_customer_at,
       estimated_delivery_at,
       purchase_at::date                                   AS purchase_date,
       date_trunc('month', purchase_at)::date              AS purchase_month,
       (delivered_customer_at::date - purchase_at::date)   AS delivery_days,
       (estimated_delivery_at::date - purchase_at::date)   AS estimated_days,
       (delivered_customer_at::date > estimated_delivery_at::date) AS is_late_delivery
FROM deduped
WHERE reject_reason IS NULL;
