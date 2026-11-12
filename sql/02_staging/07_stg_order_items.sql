-- =============================================================================
-- File:        sql/02_staging/07_stg_order_items.sql
-- Grain:       one row per order line
-- Provenance:  REAL
-- Assumes:     A-06 (one line = one unit; no quantity field exists)
-- Notes:       Negative prices would break margin logic, so they are rejected
--              rather than clipped. Measured: 0 such rows (V-04).
-- =============================================================================

TRUNCATE stg.order_items;

WITH parsed AS (
    SELECT trim(order_id)                     AS order_id,
           stg.safe_num(order_item_id)        AS order_item_id_num,
           trim(product_id)                   AS product_id,
           trim(seller_id)                    AS seller_id,
           stg.safe_ts(shipping_limit_date)   AS shipping_limit_at,
           stg.safe_num(price)                AS price,
           stg.safe_num(freight_value)        AS freight_value
    FROM raw.olist_order_items
),
typed AS (
    SELECT order_id,
           order_item_id_num::int             AS order_item_id,
           product_id,
           seller_id,
           shipping_limit_at,
           price,
           freight_value,
           CASE
               WHEN order_id IS NULL OR order_id = '' THEN 'null order_id'
               WHEN price IS NULL THEN 'unparseable price'
               WHEN freight_value IS NULL THEN 'unparseable freight_value'
               WHEN price < 0 THEN 'negative price'
               WHEN freight_value < 0 THEN 'negative freight_value'
               WHEN product_id IS NULL OR product_id = '' THEN 'null product_id'
               WHEN seller_id IS NULL OR seller_id = '' THEN 'null seller_id'
               WHEN order_item_id_num IS NULL THEN 'unparseable order_item_id'
           END AS reject_reason
    FROM parsed
),
rejected AS (
    INSERT INTO qa.rejected_rows (source_table, reason, row_data, run_id)
    SELECT 'stg.order_items', reject_reason, to_jsonb(t),
           nullif(current_setting('app.run_id', true), '')::uuid
    FROM typed t
    WHERE reject_reason IS NOT NULL
    RETURNING 1
)
INSERT INTO stg.order_items
       (order_id, order_item_id, product_id, seller_id, shipping_limit_at,
        price, freight_value, gross_line_value)
SELECT order_id, order_item_id, product_id, seller_id, shipping_limit_at,
       price, freight_value, round(price + freight_value, 2) AS gross_line_value
FROM typed
WHERE reject_reason IS NULL
ON CONFLICT (order_id, order_item_id) DO NOTHING;
