-- =============================================================================
-- File:      sql/06_funnel/16_load_mart_funnel_price_band.sql
-- Business:  BQ-F-06 — does product price band affect session conversion?
-- Grain:     one relative price quintile (A-57)
-- KPIs:      KPI-F-06, F-08 by band
-- Sources:   funnel.fact_funnel_sessions
-- Provenance: PROXY — bands are relative quintiles of an undocumented unit price (A-46)
-- Assumes:   A-57 — quintiles are formed over DISTINCT max_price values so equal
--            prices share a band (the same tie rule as Phase 6). Sessions with no
--            price (no product-bearing event) are excluded and counted by assertion.
-- =============================================================================

INSERT INTO mart.funnel_price_band (
    band_order, band_label, price_min, price_max, sessions,
    cart_sessions, purchase_sessions, cart_rate_pct, purchase_rate_pct, load_run_id
)
WITH q AS (
    SELECT max_price,
           ntile(5) OVER (ORDER BY max_price) AS band_order
    FROM (SELECT DISTINCT max_price
          FROM funnel.fact_funnel_sessions
          WHERE max_price IS NOT NULL) d
),
b AS (
    SELECT q.band_order,
           s.has_cart,
           s.has_purchase,
           s.max_price
    FROM funnel.fact_funnel_sessions s
    JOIN q ON q.max_price = s.max_price
)
SELECT band_order,
       'Q' || band_order || CASE band_order WHEN 1 THEN ' (lowest)'
                                           WHEN 5 THEN ' (highest)'
                                           ELSE '' END,
       min(max_price), max(max_price),
       count(*),
       count(*) FILTER (WHERE has_cart),
       count(*) FILTER (WHERE has_purchase),
       round(100.0 * count(*) FILTER (WHERE has_cart)     / NULLIF(count(*), 0), 3),
       round(100.0 * count(*) FILTER (WHERE has_purchase) / NULLIF(count(*), 0), 3),
       current_setting('app.run_id')::uuid
FROM b
GROUP BY band_order
ORDER BY band_order;
