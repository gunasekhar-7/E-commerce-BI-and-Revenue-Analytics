-- =============================================================================
-- File:        sql/03_tests/19_dq_funnel_marts.sql
-- Purpose:     14 assertions on the Phase 7 funnel marts
-- Assumes:     A-45 (three stages), A-52 (monotonicity asserted), A-54 (2,038
--              sessions without a view), A-55 (non-additive categories),
--              A-56 (prior-purchase proxy), A-57 (relative price bands), ADR-0001
-- =============================================================================

-- 1. Stage counts are the star's independent flags, not a sequential filter.
WITH m AS (
    SELECT (SELECT session_count     FROM mart.funnel_summary) AS s_all,
           (SELECT view_sessions      FROM mart.funnel_summary) AS s_view,
           (SELECT cart_sessions      FROM mart.funnel_summary) AS s_cart,
           (SELECT purchase_sessions  FROM mart.funnel_summary) AS s_pur,
           (SELECT count(*) FROM funnel.fact_funnel_sessions) AS f_all,
           (SELECT count(*) FILTER (WHERE has_view)     FROM funnel.fact_funnel_sessions) AS f_view,
           (SELECT count(*) FILTER (WHERE has_cart)     FROM funnel.fact_funnel_sessions) AS f_cart,
           (SELECT count(*) FILTER (WHERE has_purchase) FROM funnel.fact_funnel_sessions) AS f_pur
)
SELECT qa.record('DQ-funnel_mart-01', 'mart.funnel_summary', 'reconciliation', 'blocking',
                 'summary stage counts equal the session flags',
                 m.s_all || ' / ' || m.s_view || ' / ' || m.s_cart || ' / ' || m.s_pur || ' vs '
                 || m.f_all || ' / ' || m.f_view || ' / ' || m.f_cart || ' / ' || m.f_pur,
                 m.s_all = m.f_all AND m.s_view = m.f_view
                 AND m.s_cart = m.f_cart AND m.s_pur = m.f_pur) FROM m;

-- 2. A-52: monotonicity is asserted here, not enforced by a CHECK that would
--    abort the load and hide row-level detail.
WITH m AS (
    SELECT session_count, view_sessions, cart_sessions, purchase_sessions
    FROM mart.funnel_summary
)
SELECT qa.record('DQ-funnel_mart-02', 'mart.funnel_summary', 'business_rule', 'blocking',
                 'sessions >= view >= cart >= purchase (monotone funnel)',
                 m.session_count || ' >= ' || m.view_sessions || ' >= '
                 || m.cart_sessions || ' >= ' || m.purchase_sessions
                 || ' (drop at view: ' || (m.session_count - m.view_sessions) || ')',
                 m.session_count >= m.view_sessions
                 AND m.view_sessions >= m.cart_sessions
                 AND m.cart_sessions >= m.purchase_sessions) FROM m;

-- 3. The stage table and the scorecard cannot disagree, and stage conversion
--    recomputes from the counts beside it.
WITH x AS (
    SELECT stage_order, session_count, stage_conversion_pct,
           lag(session_count) OVER (ORDER BY stage_order) AS prev_count
    FROM mart.funnel_stage_summary
),
m AS (
    SELECT count(*) AS stages,
           count(*) FILTER (WHERE stage_order > 1
                            AND abs(stage_conversion_pct
                                    - round(100.0 * session_count / NULLIF(prev_count, 0), 3)) > 0.001) AS bad_conv,
           max(session_count) FILTER (WHERE stage_order = 1) AS v,
           max(session_count) FILTER (WHERE stage_order = 2) AS c,
           max(session_count) FILTER (WHERE stage_order = 3) AS p,
           (SELECT view_sessions     FROM mart.funnel_summary) AS s_view,
           (SELECT cart_sessions     FROM mart.funnel_summary) AS s_cart,
           (SELECT purchase_sessions FROM mart.funnel_summary) AS s_pur
    FROM x
)
SELECT qa.record('DQ-funnel_mart-03', 'mart.funnel_stage_summary', 'reconciliation', 'blocking',
                 '3 stages, conversion recomputes, counts agree with the scorecard',
                 m.stages || ' stages, ' || m.bad_conv || ' wrong conversion rates',
                 m.stages = 3 AND m.bad_conv = 0
                 AND m.v = m.s_view AND m.c = m.s_cart AND m.p = m.s_pur) FROM m;

-- 4. Daily grain adds up to the scorecard exactly.
WITH m AS (
    SELECT sum(sessions)          AS d_all,
           sum(view_sessions)     AS d_view,
           sum(cart_sessions)     AS d_cart,
           sum(purchase_sessions) AS d_pur,
           sum(event_count)       AS d_events,
           (SELECT session_count     FROM mart.funnel_summary) AS s_all,
           (SELECT view_sessions     FROM mart.funnel_summary) AS s_view,
           (SELECT cart_sessions     FROM mart.funnel_summary) AS s_cart,
           (SELECT purchase_sessions FROM mart.funnel_summary) AS s_pur,
           (SELECT count(*) FROM funnel.fact_funnel_events)    AS f_events
    FROM mart.funnel_daily
)
SELECT qa.record('DQ-funnel_mart-04', 'mart.funnel_daily', 'reconciliation', 'blocking',
                 'daily sessions and events sum to the scorecard and the fact table',
                 m.d_all || '/' || m.d_events || ' daily vs ' || m.s_all || '/' || m.f_events || ' total',
                 m.d_all = m.s_all AND m.d_view = m.s_view
                 AND m.d_cart = m.s_cart AND m.d_pur = m.s_pur
                 AND m.d_events = m.f_events) FROM m;

-- 5. Every day in the file is present, and each day's rate recomputes.
WITH m AS (
    SELECT (SELECT count(*) FROM mart.funnel_daily) AS days,
           (SELECT count(DISTINCT event_ts::date) FROM funnel.fact_funnel_events) AS fact_days,
           (SELECT count(*) FROM mart.funnel_daily
            WHERE abs(session_conversion_pct
                      - round(100.0 * purchase_sessions / NULLIF(sessions, 0), 3)) > 0.001) AS bad,
           (SELECT count(*) FROM mart.funnel_daily WHERE is_edge_day) AS edge_days
    FROM (SELECT 1) z
)
SELECT qa.record('DQ-funnel_mart-05', 'mart.funnel_daily', 'completeness', 'blocking',
                 'one row per event day and conversion recomputes on every day',
                 m.days || ' days vs ' || m.fact_days || ' in fact, ' || m.bad
                 || ' bad rates, ' || m.edge_days || ' edge days',
                 m.days = m.fact_days AND m.bad = 0 AND m.edge_days = 2) FROM m;

-- 6. A-55: category rows are session-category pairs. Rates must recompute; the
--    pair total may exceed the session total, and that overlap is the documented
--    property, not an error. The unknown member must exist (A-10 analog).
WITH m AS (
    SELECT count(*) AS categories,
           count(*) FILTER (WHERE is_category_unknown) AS unknown_rows,
           count(*) FILTER (WHERE abs(view_to_cart_pct
                                    - round(100.0 * cart_sessions / NULLIF(view_sessions, 0), 3)) > 0.001
                              OR abs(cart_to_purchase_pct
                                    - round(100.0 * purchase_sessions / NULLIF(cart_sessions, 0), 3)) > 0.001) AS bad,
           sum(sessions_touching) AS pairs,
           (SELECT session_count FROM mart.funnel_summary) AS total_sessions
    FROM mart.funnel_category
)
SELECT qa.record('DQ-funnel_mart-06', 'mart.funnel_category', 'business_rule', 'blocking',
                 'category rates recompute, unknown member exists, pairs >= sessions (A-55)',
                 m.categories || ' categories, ' || m.unknown_rows || ' unknown, '
                 || m.bad || ' bad rates, ' || m.pairs || ' pairs for '
                 || m.total_sessions || ' sessions',
                 m.unknown_rows = 1 AND m.bad = 0 AND m.pairs >= m.total_sessions) FROM m;

-- 7. A-57: the five bands partition every priced session exactly once.
WITH m AS (
    SELECT count(*) AS bands,
           sum(sessions) AS banded,
           (SELECT count(*) FROM funnel.fact_funnel_sessions WHERE max_price IS NOT NULL) AS priced,
           (SELECT count(*) FROM funnel.fact_funnel_sessions WHERE max_price IS NULL) AS unpriced,
           count(*) FILTER (WHERE cart_sessions > sessions OR purchase_sessions > sessions) AS impossible,
           count(*) FILTER (WHERE abs(cart_rate_pct
                                    - round(100.0 * cart_sessions / NULLIF(sessions, 0), 3)) > 0.001) AS bad,
           count(*) FILTER (WHERE price_min > price_max) AS bad_range
    FROM mart.funnel_price_band
)
SELECT qa.record('DQ-funnel_mart-07', 'mart.funnel_price_band', 'completeness', 'blocking',
                 '5 bands partition all priced sessions, rates recompute',
                 m.bands || ' bands covering ' || m.banded || ' of ' || m.priced
                 || ' priced sessions (' || m.unpriced || ' unpriced), ' || m.impossible
                 || ' impossible, ' || m.bad || ' bad rates, ' || m.bad_range || ' bad ranges',
                 m.bands = 5 AND m.banded = m.priced
                 AND m.impossible = 0 AND m.bad = 0 AND m.bad_range = 0) FROM m;

-- 8. A-56: two user types plus the documented exclusions partition all sessions.
WITH m AS (
    SELECT count(*) AS types,
           sum(sessions) AS split_sessions,
           (SELECT session_count FROM mart.funnel_summary)                AS total_sessions,
           (SELECT sessions_with_multiple_users FROM mart.funnel_summary) AS excluded,
           abs(sum(session_share_pct) - 100) > 0.01 AS bad_share
    FROM mart.funnel_user_type
)
SELECT qa.record('DQ-funnel_mart-08', 'mart.funnel_user_type', 'completeness', 'blocking',
                 'two user types + excluded multi-user sessions = all sessions',
                 m.types || ' types, ' || m.split_sessions || ' + ' || m.excluded
                 || ' excluded = ' || m.total_sessions || ' total',
                 m.types = 2 AND m.split_sessions + m.excluded = m.total_sessions
                 AND NOT m.bad_share) FROM m;

-- 9. The multi-user sessions are counted on the scorecard, not silently assigned
--    to one of their users (the A-56 precondition, handled rather than assumed).
WITH m AS (
    SELECT (SELECT count(*) FROM (SELECT user_session FROM funnel.fact_funnel_events
                                  GROUP BY 1 HAVING count(DISTINCT user_id) > 1) x) AS fact_n,
           (SELECT sessions_with_multiple_users FROM mart.funnel_summary) AS summary_n
)
SELECT qa.record('DQ-funnel_mart-09', 'mart.funnel_summary', 'business_rule', 'blocking',
                 'multi-user sessions counted on the scorecard and excluded from the split (A-56)',
                 m.fact_n || ' measured vs ' || m.summary_n || ' recorded',
                 m.fact_n = m.summary_n) FROM m;

-- 10. Event mix adds up to the fact table, three types per day.
WITH m AS (
    SELECT count(DISTINCT event_type) AS types,
           sum(event_count) AS events,
           (SELECT count(*) FROM funnel.fact_funnel_events) AS fact_events,
           count(*) FILTER (WHERE abs(share_of_day_pct
                                    - round(100.0 * event_count / NULLIF(
                                        (SELECT sum(x.event_count) FROM mart.event_type_daily x
                                         WHERE x.full_date = a.full_date), 0), 3)) > 0.001) AS bad
    FROM mart.event_type_daily a
)
SELECT qa.record('DQ-funnel_mart-10', 'mart.event_type_daily', 'reconciliation', 'blocking',
                 'event mix sums to the fact table with three types and recomputed shares',
                 m.types || ' types, ' || m.events || ' of ' || m.fact_events
                 || ' events, ' || m.bad || ' bad shares',
                 m.types = 3 AND m.events = m.fact_events AND m.bad = 0) FROM m;

-- 11. Depth buckets partition all sessions exactly once.
WITH m AS (
    SELECT count(*) AS buckets,
           sum(sessions) AS bucketed,
           (SELECT session_count FROM mart.funnel_summary) AS total_sessions,
           count(*) FILTER (WHERE purchase_sessions > sessions) AS impossible
    FROM mart.funnel_session_depth
)
SELECT qa.record('DQ-funnel_mart-11', 'mart.funnel_session_depth', 'completeness', 'blocking',
                 'depth buckets partition all sessions exactly once',
                 m.buckets || ' buckets, ' || m.bucketed || ' of ' || m.total_sessions
                 || ' sessions, ' || m.impossible || ' impossible',
                 m.bucketed = m.total_sessions AND m.impossible = 0) FROM m;

-- 12. ADR-0001, enforced in the catalogue rather than in prose: no funnel or
--     funnel-mart object may reference a warehouse FACT. dim_date is allowed
--     because it is a conformed calendar, not a population (A-50).
WITH m AS (
    SELECT count(*) AS funnel_to_wh_fact,
           count(*) FILTER (WHERE src.relname LIKE 'funnel%' OR src.relname LIKE 'event_type_daily'
                            OR src.relname LIKE '%session_depth') AS mart_violations
    FROM pg_constraint con
    JOIN pg_class src     ON src.oid  = con.conrelid
    JOIN pg_namespace s_n ON s_n.oid  = src.relnamespace
    JOIN pg_class tgt     ON tgt.oid  = con.confrelid
    JOIN pg_namespace t_n ON t_n.oid  = tgt.relnamespace
    WHERE con.contype = 'f'
      AND s_n.nspname IN ('mart', 'funnel')
      AND t_n.nspname = 'warehouse'
      AND tgt.relname LIKE 'fact%'
)
SELECT qa.record('DQ-funnel_mart-12', 'mart.funnel_summary', 'architecture', 'blocking',
                 'no funnel or funnel-mart object references a warehouse fact (ADR-0001)',
                 m.funnel_to_wh_fact || ' such foreign keys',
                 m.funnel_to_wh_fact = 0) FROM m;

-- 13. No revenue-shaped column exists anywhere in the funnel marts (A-20, DR-05).
WITH m AS (
    SELECT count(*) AS revenue_columns
    FROM information_schema.columns
    WHERE table_schema = 'mart'
      AND table_name LIKE 'funnel%'
      AND column_name ~ '(revenue|aov|gmv|profit|margin|order_value|currency)'
)
SELECT qa.record('DQ-funnel_mart-13', 'mart.funnel_summary', 'architecture', 'blocking',
                 'no revenue, AOV, margin or currency column in any funnel mart',
                 m.revenue_columns || ' revenue-shaped columns',
                 m.revenue_columns = 0) FROM m;

-- 14. A-58: a rate whose denominator is zero is NULL, not 0. (37 categories in
--     this file are viewed but never carted; a stored 0.00 would claim nobody
--     converts, when in fact the rate is undefined.)
WITH m AS (
    SELECT count(*) FILTER (WHERE cart_sessions = 0 AND cart_to_purchase_pct IS NOT NULL) AS wrong_null,
           count(*) FILTER (WHERE cart_sessions = 0 AND cart_to_purchase_pct = 0)          AS fake_zero,
           count(*) FILTER (WHERE cart_sessions > 0 AND cart_to_purchase_pct IS NULL)      AS missing,
           count(*) FILTER (WHERE view_sessions > 0 AND view_to_cart_pct IS NULL)          AS missing_view
    FROM mart.funnel_category
)
SELECT qa.record('DQ-funnel_mart-14', 'mart.funnel_category', 'business_rule', 'blocking',
                 'a 0/0 conversion rate is NULL, never 0 (A-58)',
                 m.wrong_null || ' wrong-null, ' || m.fake_zero || ' fake-zero, '
                 || m.missing || ' missing, ' || m.missing_view || ' missing view rate',
                 m.wrong_null = 0 AND m.fake_zero = 0
                 AND m.missing = 0 AND m.missing_view = 0) FROM m;

-- 15. Blocked KPIs are named as blocked, never left to read as zero.
WITH m AS (
    SELECT stage_count, blocked_kpis
    FROM mart.funnel_summary
)
SELECT qa.record('DQ-funnel_mart-15', 'mart.funnel_summary', 'documentation', 'blocking',
                 'three stages and KPI-F-05 / KPI-F-09 recorded as blocked',
                 m.stage_count || ' stages; blocked: ' || m.blocked_kpis,
                 m.stage_count = 3
                 AND m.blocked_kpis LIKE '%KPI-F-05%'
                 AND m.blocked_kpis LIKE '%KPI-F-09%') FROM m;

-- 16. A per-category rate above 100% is legitimate but must be explained: it can
--     only occur when the numerator exceeds the denominator in that category, i.e.
--     sessions that buy without viewing or without carting (F5). Measured here:
--     one category, computers.peripherals.vr, at 125% cart->purchase (4 carts,
--     5 purchases). An unexplained >100% would be a defect.
WITH m AS (
    SELECT count(*) FILTER (WHERE view_to_cart_pct > 100)     AS v2c_over,
           count(*) FILTER (WHERE cart_to_purchase_pct > 100) AS c2p_over,
           count(*) FILTER (WHERE end_to_end_pct > 100)       AS e2e_over,
           count(*) FILTER (WHERE view_to_cart_pct > 100
                              AND cart_sessions <= view_sessions)     AS v2c_bad,
           count(*) FILTER (WHERE cart_to_purchase_pct > 100
                              AND purchase_sessions <= cart_sessions) AS c2p_bad,
           count(*) FILTER (WHERE end_to_end_pct > 100
                              AND purchase_sessions <= view_sessions) AS e2e_bad,
           round(max(cart_to_purchase_pct), 2) AS c2p_max
    FROM mart.funnel_category
)
SELECT qa.record('DQ-funnel_mart-16', 'mart.funnel_category', 'business_rule', 'blocking',
                 'a rate above 100% only where its numerator exceeds its denominator (F5)',
                 m.v2c_over || '/' || m.c2p_over || '/' || m.e2e_over || ' above 100%, '
                 || (m.v2c_bad + m.c2p_bad + m.e2e_bad) || ' unexplained, max cart->purchase '
                 || m.c2p_max || '%',
                 m.v2c_bad + m.c2p_bad + m.e2e_bad = 0) FROM m;
