-- =============================================================================
-- File:      sql/05_marts/11_load_mart_discount_band_summary.sql
-- Business:  KPI-D-05, D-06 — modelled discount bands, with the A-24 mix-shift guard
-- Grain:     one row per synthetic discount band
-- KPIs:      KPI-D-03, D-04, D-05, D-06
-- Sources:   warehouse.fact_sales, dim_product, dim_order_status, dim_date,
--            ext.discount_register, ext.product_cost
-- Provenance: MODELLED — the band is invented, so every figure grouped by it is badged
-- Assumes:   A-22 (register proves method), A-24 (mix-shift check), A-25 (no causality)
-- Notes:     mix_shift_check is the total-variation distance between the band's
--            category revenue mix and the overall mix: 0 = identical composition,
--            1 = disjoint. It exists because a band can look "better" purely by
--            carrying a different category mix (Simpson's paradox); the flag at
--            0.10 tells a reader to distrust a band-level comparison.
--            Item revenue and AOV are real numbers grouped by a synthetic label;
--            they are not evidence that discounts existed or had an effect.
-- =============================================================================

INSERT INTO mart.discount_band_summary (
    band, order_count, line_count, order_share_pct, item_revenue, revenue_share_pct,
    aov, modelled_margin_pct, mix_shift_check, mix_shift_flag,
    provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
lines AS (
    SELECT r.band,
           pr.category_en,
           c.cost_ratio,
           f.order_id,
           f.price::numeric(14,2)                       AS price,
           (f.price + f.freight_value)::numeric(14,2)   AS net_revenue
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    JOIN warehouse.dim_product pr ON pr.product_sk = f.product_sk
    JOIN ext.discount_register r
      ON r.order_id = f.order_id AND r.order_item_id = f.order_item_id
    JOIN ext.product_cost c
      ON c.category_pt = pr.category_pt AND c.scenario = 'central'
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
),
band_tot AS (
    SELECT band,
           count(DISTINCT order_id)                        AS order_count,
           count(*)                                        AS line_count,
           sum(price)::numeric(14,2)                       AS item_revenue,
           sum(net_revenue)::numeric(14,2)                 AS net_revenue,
           avg(net_revenue)::numeric(12,2)                 AS aov,
           sum(price * cost_ratio)                         AS band_cogs
    FROM lines
    GROUP BY band
),
band_cat AS (
    SELECT band, category_en, sum(price) AS category_revenue
    FROM lines
    GROUP BY band, category_en
),
cat_tot AS (
    SELECT category_en, sum(price) AS category_revenue
    FROM lines
    GROUP BY category_en
),
grand AS (
    SELECT sum(category_revenue) AS total_revenue FROM cat_tot
),
mix AS (
    -- total-variation distance between band mix and overall mix
    SELECT bc.band,
           0.5 * sum(abs(bc.category_revenue / NULLIF(bt.item_revenue, 0)
                         - ct.category_revenue / NULLIF(g.total_revenue, 0)))::numeric(6,4) AS mix_shift_check
    FROM band_cat bc
    JOIN band_tot bt ON bt.band = bc.band
    JOIN cat_tot ct ON ct.category_en = bc.category_en
    CROSS JOIN grand g
    GROUP BY bc.band
)
SELECT bt.band,
       bt.order_count,
       bt.line_count,
       (bt.order_count / NULLIF(sum(bt.order_count) OVER (), 0) * 100)::numeric(6,2)   AS order_share_pct,
       bt.item_revenue,
       (bt.item_revenue / NULLIF(sum(bt.item_revenue) OVER (), 0) * 100)::numeric(6,2) AS revenue_share_pct,
       bt.aov,
       round((1 - bt.band_cogs / NULLIF(bt.item_revenue, 0)) * 100, 2)::numeric(6,2)   AS modelled_margin_pct,
       mx.mix_shift_check,
       (mx.mix_shift_check >= 0.10)                                                     AS mix_shift_flag,
       'MODELLED',
       true,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM band_tot bt
JOIN mix mx ON mx.band = bt.band
ORDER BY CASE bt.band
             WHEN '0' THEN 1 WHEN '1-10' THEN 2 WHEN '11-20' THEN 3
             WHEN '21-30' THEN 4 ELSE 5
         END;
