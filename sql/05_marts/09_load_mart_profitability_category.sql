-- =============================================================================
-- File:      sql/05_marts/09_load_mart_profitability_category.sql
-- Business:  KPI-P-01..P-03 — modelled gross margin under the A-21 cost band
-- Grain:     one row per (category_en, scenario)
-- KPIs:      KPI-P-01, KPI-P-02, KPI-P-03
-- Sources:   warehouse.fact_sales, dim_product, dim_order_status, dim_date, ext.product_cost
-- Provenance: MODELLED — revenue is real, cost is invented, so the row is badged
-- Assumes:   A-21 (band), ADR-0002 (badge)
-- Notes:     Margin basis is ITEM SALES (price), freight excluded from both sides
--            (KPI-P-03). Because the cost ratio carries no category information,
--            margin_pct is identical across categories by construction; the
--            revenue and gross-profit columns still differ, because revenue does.
--            No category margin ranking may be quoted from this table.
-- =============================================================================

INSERT INTO mart.profitability_category (
    category_en, scenario, cost_ratio, item_revenue, modelled_cogs,
    modelled_gross_profit, margin_pct, assumption_version,
    provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
revenue AS (
    SELECT pr.category_pt,
           pr.category_en,
           sum(f.price)::numeric(14,2) AS item_revenue
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    JOIN warehouse.dim_product pr ON pr.product_sk = f.product_sk
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY pr.category_pt, pr.category_en
)
SELECT r.category_en,
       c.scenario,
       c.cost_ratio,
       r.item_revenue,
       round(r.item_revenue * c.cost_ratio, 2)::numeric(14,2)                 AS modelled_cogs,
       (r.item_revenue - round(r.item_revenue * c.cost_ratio, 2))::numeric(14,2) AS modelled_gross_profit,
       round((1 - c.cost_ratio) * 100, 2)::numeric(6,2)                       AS margin_pct,
       c.assumption_version,
       'MODELLED',
       true,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM revenue r
JOIN ext.product_cost c ON c.category_pt = r.category_pt
ORDER BY r.category_en, c.cost_ratio;
