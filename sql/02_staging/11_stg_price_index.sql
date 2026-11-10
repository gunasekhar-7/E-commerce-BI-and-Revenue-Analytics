-- =============================================================================
-- File:        sql/02_staging/11_stg_price_index.sql
-- Grain:       one row per realised order line
-- Provenance:  PROXY (real prices, derived construct)
-- Assumes:     A-23 — reference price is the product's trailing-90-day median,
--              excluding the current order. Where no prior order exists in the
--              window, the all-time product median is used and is_fallback is set,
--              so the fragile share is measurable rather than hidden.
-- Notes:       This is the feasibility test for KPI-D-01/D-02 (flagged AT RISK in
--              docs/06_feasibility_lock.md). The fallback share is reported in
--              reports/02_data_quality_report.md.
-- =============================================================================

TRUNCATE stg.order_item_price_index;

WITH base AS (
    SELECT i.order_id,
           i.order_item_id,
           i.product_id,
           i.price,
           o.purchase_at
    FROM stg.order_items i
    JOIN stg.orders o USING (order_id)
    WHERE o.is_realised
),
windowed AS (
    SELECT b.order_id,
           b.order_item_id,
           b.product_id,
           b.price,
           percentile_cont(0.5) WITHIN GROUP (ORDER BY p.price) AS median_90,
           count(p.order_id)                                    AS window_orders
    FROM base b
    LEFT JOIN base p
           ON p.product_id = b.product_id
          AND p.purchase_at <  b.purchase_at
          AND p.purchase_at >= b.purchase_at - INTERVAL '90 days'
    GROUP BY b.order_id, b.order_item_id, b.product_id, b.price
),
all_time AS (
    SELECT product_id, percentile_cont(0.5) WITHIN GROUP (ORDER BY price) AS median_all
    FROM base
    GROUP BY product_id
)
INSERT INTO stg.order_item_price_index
       (order_id, order_item_id, product_id, price, reference_price,
        price_index, is_fallback, window_orders)
SELECT w.order_id,
       w.order_item_id,
       w.product_id,
       w.price,
       round(coalesce(w.median_90, a.median_all)::numeric, 2)              AS reference_price,
       round(w.price / nullif(coalesce(w.median_90, a.median_all)::numeric, 0), 4) AS price_index,
       w.median_90 IS NULL                                              AS is_fallback,
       w.window_orders::int
FROM windowed w
JOIN all_time a USING (product_id);
