-- =============================================================================
-- File:      sql/03_tests/16_dq_mart_governance.sql
-- Purpose:   4 governance assertions, including the Phase 5 badge audit
-- =============================================================================

WITH actual AS (
    SELECT table_name FROM information_schema.tables
    WHERE table_schema = 'mart' AND table_type = 'BASE TABLE'
),
m AS (
    SELECT count(*) AS undocumented
    FROM actual a
    LEFT JOIN meta.table_catalogue c
           ON c.schema_name = 'mart' AND c.table_name = a.table_name
    WHERE c.table_name IS NULL OR c.grain_description IS NULL
)
SELECT qa.record('DQ-mart_meta-01', 'meta.table_catalogue', 'governance', 'blocking',
                 'every mart table is catalogued with a grain',
                 m.undocumented || ' undocumented mart tables', m.undocumented = 0) FROM m;

-- Badge audit: a modelled table must be 100% synthetic-flagged, a real one 0%.
WITH m AS (
    SELECT count(*) AS violations
    FROM (
        SELECT 'mart.discount_band_summary' AS t, count(*) AS n,
               count(*) FILTER (WHERE is_synthetic) AS flagged, 'MODELLED' AS expected
        FROM mart.discount_band_summary
        UNION ALL
        SELECT 'mart.margin_sensitivity', count(*), count(*) FILTER (WHERE is_synthetic), 'MODELLED'
        FROM mart.margin_sensitivity
        UNION ALL
        SELECT 'mart.profitability_category', count(*), count(*) FILTER (WHERE is_synthetic), 'MODELLED'
        FROM mart.profitability_category
        UNION ALL
        SELECT 'mart.revenue_monthly', count(*), count(*) FILTER (WHERE is_synthetic), 'REAL'
        FROM mart.revenue_monthly
        UNION ALL
        SELECT 'mart.revenue_by_category', count(*), count(*) FILTER (WHERE is_synthetic), 'REAL'
        FROM mart.revenue_by_category
        UNION ALL
        SELECT 'mart.revenue_by_state', count(*), count(*) FILTER (WHERE is_synthetic), 'REAL'
        FROM mart.revenue_by_state
        UNION ALL
        SELECT 'mart.seller_performance', count(*), count(*) FILTER (WHERE is_synthetic), 'REAL'
        FROM mart.seller_performance
        UNION ALL
        SELECT 'mart.order_status_summary', count(*), count(*) FILTER (WHERE is_synthetic), 'REAL'
        FROM mart.order_status_summary
        UNION ALL
        SELECT 'mart.installment_mix', count(*), count(*) FILTER (WHERE is_synthetic), 'REAL'
        FROM mart.installment_mix
    ) x
    WHERE (expected = 'MODELLED' AND flagged <> n)
       OR (expected = 'REAL' AND flagged <> 0)
)
SELECT qa.record('DQ-mart_meta-02', 'mart', 'governance', 'blocking',
                 'badge audit: modelled marts fully flagged, real marts unflagged',
                 m.violations || ' tables mis-badged', m.violations = 0) FROM m;

WITH m AS (
    SELECT count(*) AS empty_tables
    FROM (
        SELECT 'mart.discount_band_summary' AS t, count(*) AS n FROM mart.discount_band_summary
        UNION ALL SELECT 'mart.margin_sensitivity', count(*) FROM mart.margin_sensitivity
        UNION ALL SELECT 'mart.profitability_category', count(*) FROM mart.profitability_category
        UNION ALL SELECT 'mart.revenue_monthly', count(*) FROM mart.revenue_monthly
        UNION ALL SELECT 'mart.revenue_by_category', count(*) FROM mart.revenue_by_category
        UNION ALL SELECT 'mart.revenue_by_state', count(*) FROM mart.revenue_by_state
        UNION ALL SELECT 'mart.seller_performance', count(*) FROM mart.seller_performance
        UNION ALL SELECT 'mart.order_status_summary', count(*) FROM mart.order_status_summary
        UNION ALL SELECT 'mart.installment_mix', count(*) FROM mart.installment_mix
    ) x
    WHERE n = 0
)
SELECT qa.record('DQ-mart_meta-03', 'mart', 'completeness', 'blocking',
                 'no mart table is empty', m.empty_tables || ' empty tables', m.empty_tables = 0) FROM m;

-- A modelled row must never claim to be real, in either direction.
WITH m AS (
    SELECT count(*) AS n
    FROM (
        SELECT provenance_tag, is_synthetic FROM mart.profitability_category
        UNION ALL SELECT provenance_tag, is_synthetic FROM mart.margin_sensitivity
        UNION ALL SELECT provenance_tag, is_synthetic FROM mart.discount_band_summary
    ) x
    WHERE provenance_tag <> 'MODELLED' OR is_synthetic = false
)
SELECT qa.record('DQ-mart_meta-04', 'mart', 'governance', 'blocking',
                 'every modelled row says MODELLED and is_synthetic',
                 m.n || ' rows mislabelled', m.n = 0) FROM m;
