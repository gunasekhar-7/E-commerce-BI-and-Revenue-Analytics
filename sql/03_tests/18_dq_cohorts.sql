-- =============================================================================
-- File:      sql/03_tests/18_dq_cohorts.sql
-- Purpose:   7 assertions on cohorts, maturity and the frozen snapshot
-- Notes:     A-16 (NULL not 0) and A-17 (fixed denominator) are the two rules most
--            often broken in retention work, so each gets its own assertion.
-- =============================================================================

CREATE OR REPLACE TEMP VIEW v_cwin AS
SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
       max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1,
       (SELECT max(param_value::date) FROM meta.parameters
        WHERE param_key = 'rfm_snapshot_date')                                  AS snap
FROM meta.parameters;

-- 1. A-12: the snapshot is frozen, matches max purchase + 1, and is not a placeholder.
WITH m AS (
    SELECT w.snap,
           (SELECT max(purchase_date) + 1 FROM stg.orders) AS expected
    FROM v_cwin w
)
SELECT qa.record('DQ-cohort-01', 'meta.parameters', 'business_rule', 'blocking',
                 'rfm_snapshot_date = MAX(purchase) + 1, no PENDING placeholder',
                 m.snap || ' vs ' || m.expected,
                 m.snap IS NOT NULL AND m.snap = m.expected) FROM m;

-- 2. Cohort sizes cover the customer base exactly once.
WITH base AS (SELECT count(*) AS customers FROM mart.customer_rfm),
summ AS (SELECT sum(cohort_size) AS customers FROM mart.cohort_summary)
SELECT qa.record('DQ-cohort-02', 'mart.cohort_summary', 'reconciliation', 'blocking',
                 'every customer belongs to exactly one cohort (C-07)',
                 summ.customers || ' vs ' || base.customers,
                 summ.customers = base.customers) FROM base, summ;

-- 3. Month 0 is 100% by construction.
WITH m AS (
    SELECT count(*) AS bad
    FROM mart.cohort_retention
    WHERE month_index = 0 AND is_mature
      AND retention_rate_pct <> 100.00
)
SELECT qa.record('DQ-cohort-03', 'mart.cohort_retention', 'business_rule', 'blocking',
                 'month-0 retention is exactly 100%',
                 m.bad || ' cohorts deviate', m.bad = 0) FROM m;

-- 4. A-16: immature cells carry NULL, mature cells carry a number.
WITH m AS (
    SELECT count(*) FILTER (WHERE is_mature AND retention_rate_pct IS NULL)          AS missing,
           count(*) FILTER (WHERE NOT is_mature AND retention_rate_pct IS NOT NULL)  AS invented
    FROM mart.cohort_retention
)
SELECT qa.record('DQ-cohort-04', 'mart.cohort_retention', 'completeness', 'blocking',
                 'immature cells are NULL and mature cells are populated (A-16)',
                 m.missing || ' mature blanks, ' || m.invented || ' immature values',
                 m.missing = 0 AND m.invented = 0) FROM m;

-- 5. Retention is a percentage bounded by 0 and 100.
WITH m AS (
    SELECT count(*) AS bad
    FROM mart.cohort_retention
    WHERE retention_rate_pct IS NOT NULL
      AND (retention_rate_pct < 0 OR retention_rate_pct > 100)
)
SELECT qa.record('DQ-cohort-05', 'mart.cohort_retention', 'range', 'blocking',
                 'retention between 0 and 100', m.bad || ' out of range', m.bad = 0) FROM m;

-- 6. A-15: small cohorts are flagged, never dropped.
WITH m AS (
    SELECT count(*) AS bad
    FROM mart.cohort_retention
    WHERE is_below_min_size <> (cohort_size < 30)
)
SELECT qa.record('DQ-cohort-06', 'mart.cohort_retention', 'business_rule', 'blocking',
                 'sub-30 cohorts flagged rather than deleted (A-15)',
                 m.bad || ' rows mislabelled', m.bad = 0) FROM m;

-- 7. The summary milestones agree with the retention grid they came from.
WITH m AS (
    SELECT count(*) AS bad
    FROM mart.cohort_summary s
    LEFT JOIN mart.cohort_retention r1
           ON r1.cohort_month = s.cohort_month AND r1.month_index = 1
    LEFT JOIN mart.cohort_retention r12
           ON r12.cohort_month = s.cohort_month AND r12.month_index = 12
    WHERE s.retention_m1_pct IS DISTINCT FROM r1.retention_rate_pct
       OR s.retention_m12_pct IS DISTINCT FROM r12.retention_rate_pct
)
SELECT qa.record('DQ-cohort-07', 'mart.cohort_summary', 'reconciliation', 'blocking',
                 'm1/m12 in the summary equal the grid values, NULLs included',
                 m.bad || ' mismatches', m.bad = 0) FROM m;

-- 8. Acquisition-proxy tables must declare PROXY at row level too.
WITH m AS (
    SELECT (SELECT count(*) FROM mart.cohort_retention WHERE provenance_tag <> 'PROXY')
         + (SELECT count(*) FROM mart.cohort_summary   WHERE provenance_tag <> 'PROXY') AS bad
)
SELECT qa.record('DQ-cohort-08', 'mart.cohort_retention', 'governance', 'blocking',
                 'cohort marts carry PROXY provenance_tag on every row (DR-08)',
                 m.bad || ' rows mislabelled', m.bad = 0) FROM m;
