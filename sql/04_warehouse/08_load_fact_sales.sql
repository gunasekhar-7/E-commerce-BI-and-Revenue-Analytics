-- =============================================================================
-- File:      sql/04_warehouse/08_load_fact_sales.sql
-- Business:  BQ-R-01..R-08, BQ-P-01..P-03, BQ-D-01..D-03
-- Grain:     one row per order line (112,650)
-- KPIs:      KPI-R-01, KPI-R-02, KPI-R-03, KPI-R-06, KPI-D-01, KPI-D-02
-- Sources:   stg.order_items, stg.orders, stg.customers, stg.order_item_price_index
-- Provenance: REAL; price_index columns are PROXY (A-23)
-- Assumes:   A-03 (realised), A-06 (one line = one unit), A-08 (payment tail)
-- Notes:     All order lines are kept, including cancelled ones, so the status
--            dimension can filter them; revenue measures filter on is_realised.
-- =============================================================================

INSERT INTO warehouse.fact_sales (
    order_id, order_item_id, purchase_date_key, delivered_date_key, estimated_date_key,
    customer_sk, product_sk, seller_sk, status_sk, item_qty,
    price, freight_value, gross_line_value, delivery_days, estimated_days,
    is_late_delivery, price_index, is_price_index_fallback,
    provenance_tag, is_synthetic, load_run_id
)
SELECT i.order_id,
       i.order_item_id,
       to_char(o.purchase_date, 'YYYYMMDD')::integer,
       to_char(o.delivered_customer_at::date, 'YYYYMMDD')::integer,
       to_char(o.estimated_delivery_at::date, 'YYYYMMDD')::integer,
       c.customer_sk,
       p.product_sk,
       s.seller_sk,
       st.status_sk,
       1,
       i.price,
       i.freight_value,
       i.gross_line_value,
       o.delivery_days,
       o.estimated_days,
       o.is_late_delivery,
       pi.price_index,
       pi.is_fallback,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM stg.order_items i
JOIN stg.orders o            ON o.order_id = i.order_id          -- N:1 items -> orders
JOIN stg.customers cu        ON cu.customer_id = o.customer_id   -- N:1 orders -> order-scoped customer
JOIN warehouse.dim_customer c ON c.customer_unique_id = cu.customer_unique_id
JOIN warehouse.dim_product p  ON p.product_id = i.product_id
JOIN warehouse.dim_seller s   ON s.seller_id = i.seller_id
JOIN warehouse.dim_order_status st ON st.order_status = o.order_status
LEFT JOIN stg.order_item_price_index pi
       ON pi.order_id = i.order_id AND pi.order_item_id = i.order_item_id;
