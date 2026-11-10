-- =============================================================================
-- File:      sql/05_marts/02_load_ext_discount_register.sql
-- Business:  KPI-D-03..D-06 — the badged discount scenario (A-22)
-- Grain:     one row per order line (112,650)
-- Provenance: MODELLED — every row is_synthetic = true (enforced by CHECK)
-- Assumes:   A-22 (register proves band methodology only), A-25 (no causal claim)
-- Notes:     Olist has no discount, list-price or promotion field (DR-04). This
--            register is a deterministic md5 draw, not an observation:
--              band draw  : 55% no discount, 25% 1-10, 12% 11-20, 6% 21-30, 2% >30
--              depth draw : uniform inside each band, from a separate md5 slice
--            Determinism matters for two reasons: a rebuild must be byte-identical
--            (idempotency), and any reader can recompute the same register from
--            the same order ids. No row is tuned to produce a flattering band.
--            Nothing downstream may describe these as recorded discounts.
-- =============================================================================

TRUNCATE ext.discount_register;

INSERT INTO ext.discount_register (
    order_id, order_item_id, discount_pct, band, scenario,
    assumption_source, is_synthetic
)
WITH draw AS (
    SELECT f.order_id,
           f.order_item_id,
           ('x' || substr(md5(f.order_id || '|' || f.order_item_id || '|band'), 1, 8))::bit(32)::bigint  AS h_band,
           ('x' || substr(md5(f.order_id || '|' || f.order_item_id || '|depth'), 1, 8))::bit(32)::bigint AS h_depth
    FROM warehouse.fact_sales f
),
banded AS (
    SELECT order_id,
           order_item_id,
           h_depth,
           CASE WHEN h_band % 100 < 55 THEN '0'
                WHEN h_band % 100 < 80 THEN '1-10'
                WHEN h_band % 100 < 92 THEN '11-20'
                WHEN h_band % 100 < 98 THEN '21-30'
                ELSE '>30'
           END AS band
    FROM draw
)
SELECT order_id,
       order_item_id,
       (CASE band
            WHEN '0'     THEN 0
            WHEN '1-10'  THEN 1  + (h_depth % 10)
            WHEN '11-20' THEN 11 + (h_depth % 10)
            WHEN '21-30' THEN 21 + (h_depth % 10)
            ELSE              31 + (h_depth % 40)
        END)::numeric(7,4) AS discount_pct,
       band,
       'central',
       'A-22 illustrative register: deterministic md5 draw; proves band methodology only',
       true
FROM banded;
