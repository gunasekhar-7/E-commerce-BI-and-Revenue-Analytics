-- =============================================================================
-- File:      sql/05_marts/10_load_mart_margin_sensitivity.sql
-- Business:  KPI-P-04 — margin is published as a range, never a point estimate
-- Grain:     one row per category
-- KPIs:      KPI-P-04 (sensitivity band), context for P-01..P-03
-- Sources:   mart.profitability_category
-- Provenance: MODELLED
-- Assumes:   A-21
-- Notes:     is_rank_stable answers a specific question: does the category keep
--            the same margin rank under all three cost scenarios? With the flat
--            A-21 anchor it is true for every category, which is the honest
--            result of an assumption that carries no category information — it is
--            NOT evidence that category margins are genuinely similar.
-- =============================================================================

INSERT INTO mart.margin_sensitivity (
    category_en, item_revenue, margin_pct_low, margin_pct_central, margin_pct_high,
    margin_spread_pct, is_rank_stable,
    provenance_tag, is_synthetic, load_run_id
)
WITH pivoted AS (
    SELECT category_en,
           max(item_revenue)                                    AS item_revenue,
           max(margin_pct) FILTER (WHERE scenario = 'low')      AS margin_low,
           max(margin_pct) FILTER (WHERE scenario = 'central')  AS margin_central,
           max(margin_pct) FILTER (WHERE scenario = 'high')     AS margin_high
    FROM mart.profitability_category
    GROUP BY category_en
),
ranked AS (
    SELECT pc.category_en,
           pc.scenario,
           row_number() OVER (PARTITION BY pc.scenario
                              ORDER BY pc.margin_pct DESC, pc.category_en) AS margin_rank
    FROM mart.profitability_category pc
),
stability AS (
    SELECT category_en,
           (min(margin_rank) = max(margin_rank)) AS is_rank_stable
    FROM ranked
    GROUP BY category_en
)
SELECT pv.category_en,
       pv.item_revenue,
       pv.margin_low,
       pv.margin_central,
       pv.margin_high,
       -- margin_low comes from the LOW cost scenario, so it is the HIGHEST margin
       (pv.margin_low - pv.margin_high)::numeric(6,2) AS margin_spread_pct,
       st.is_rank_stable,
       'MODELLED',
       true,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM pivoted pv
JOIN stability st ON st.category_en = pv.category_en
ORDER BY pv.item_revenue DESC, pv.category_en;
