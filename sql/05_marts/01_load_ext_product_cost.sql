-- =============================================================================
-- File:      sql/05_marts/01_load_ext_product_cost.sql
-- Business:  KPI-P-01..P-04 — the documented COGS scenario band (A-21)
-- Grain:     one row per (category_pt, scenario)
-- Provenance: MODELLED — every row is_synthetic = true (enforced by CHECK)
-- Assumes:   A-21 (category-level low/central/high band)
-- Notes:     THE RATIOS ARE NOT ESTIMATES. No cost data exists in either dataset.
--            One anchor per scenario is applied to every category, i.e. the
--            assumption deliberately carries NO category information. That is
--            the point: a per-category ratio would decide the category margin
--            ranking by construction, so the "finding" would be this file read
--            back. With a flat anchor, modelled margin is identical everywhere
--            and the honest conclusion is that category margin cannot be ranked
--            without carrier/manufacturer cost data (KPI-P-06 stays BLOCKED).
-- =============================================================================

TRUNCATE ext.product_cost;

INSERT INTO ext.product_cost (
    category_pt, scenario, cost_ratio,
    assumption_source, assumption_version, is_synthetic
)
SELECT c.category_pt,
       s.scenario,
       s.cost_ratio,
       'A-21 anchor band; category-invariant by design (no cost data in source)',
       'v1.0-phase5',
       true
FROM (SELECT DISTINCT category_pt FROM warehouse.dim_product) c
CROSS JOIN (VALUES ('low',     0.5500),
                   ('central', 0.6500),
                   ('high',    0.7500)) AS s(scenario, cost_ratio)
ORDER BY c.category_pt, s.cost_ratio;
