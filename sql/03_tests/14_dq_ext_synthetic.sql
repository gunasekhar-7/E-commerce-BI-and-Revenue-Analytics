-- =============================================================================
-- File:      sql/03_tests/14_dq_ext_synthetic.sql
-- Purpose:   8 assertions on the badged synthetic extension
-- =============================================================================

WITH m AS (
    SELECT (SELECT count(*) FROM ext.product_cost)                              AS ext_rows,
           (SELECT 3 * count(DISTINCT category_pt) FROM warehouse.dim_product)  AS expected_rows
)
SELECT qa.record('DQ-ext_cost-01', 'ext.product_cost', 'completeness', 'blocking',
                 '3 scenarios for every product category',
                 m.ext_rows || ' rows vs expected ' || m.expected_rows,
                 m.ext_rows = m.expected_rows) FROM m;

WITH m AS (
    SELECT count(*) AS incomplete
    FROM (
        SELECT category_pt FROM ext.product_cost
        GROUP BY category_pt
        HAVING count(DISTINCT scenario) <> 3
    ) x
)
SELECT qa.record('DQ-ext_cost-02', 'ext.product_cost', 'completeness', 'blocking',
                 'every category carries low, central and high',
                 m.incomplete || ' categories incomplete', m.incomplete = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM ext.product_cost WHERE NOT is_synthetic
)
SELECT qa.record('DQ-ext_cost-03', 'ext.product_cost', 'governance', 'blocking',
                 '100% of rows are badged synthetic (ADR-0002)',
                 m.n || ' unbadged rows', m.n = 0) FROM m;

WITH m AS (
    SELECT count(DISTINCT scenario) AS scenarios,
           count(DISTINCT cost_ratio) AS distinct_ratios,
           string_agg(DISTINCT scenario || '=' || cost_ratio::text, ', ' ORDER BY scenario || '=' || cost_ratio::text) AS mapping
    FROM ext.product_cost
)
SELECT qa.record('DQ-ext_cost-04', 'ext.product_cost', 'business_rule', 'blocking',
                 'one anchor per scenario, identical across categories (no invented ranking)',
                 m.scenarios || ' scenarios, ' || m.distinct_ratios || ' distinct ratios: ' || m.mapping,
                 m.scenarios = 3 AND m.distinct_ratios = 3) FROM m;

WITH m AS (
    SELECT count(*) AS n,
           count(DISTINCT (order_id, order_item_id)) AS uniq
    FROM ext.discount_register
)
SELECT qa.record('DQ-ext_disc-01', 'ext.discount_register', 'uniqueness', 'blocking',
                 'one register row per order line (112,650)',
                 m.n || ' rows, ' || m.uniq || ' unique', m.n = 112650 AND m.n = m.uniq) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM ext.discount_register WHERE NOT is_synthetic
)
SELECT qa.record('DQ-ext_disc-02', 'ext.discount_register', 'governance', 'blocking',
                 '100% of rows are badged synthetic (A-22)',
                 m.n || ' unbadged rows', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n
    FROM ext.discount_register
    WHERE band <> CASE WHEN discount_pct = 0        THEN '0'
                       WHEN discount_pct <= 10      THEN '1-10'
                       WHEN discount_pct <= 20      THEN '11-20'
                       WHEN discount_pct <= 30      THEN '21-30'
                       ELSE '>30' END
)
SELECT qa.record('DQ-ext_disc-03', 'ext.discount_register', 'business_rule', 'blocking',
                 'band agrees with discount_pct for every row',
                 m.n || ' inconsistent rows', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM ext.discount_register
    WHERE discount_pct < 0 OR discount_pct > 70
)
SELECT qa.record('DQ-ext_disc-04', 'ext.discount_register', 'range', 'blocking',
                 'discount_pct within the documented 0-70 band',
                 m.n || ' out of range', m.n = 0) FROM m;
