-- =============================================================================
-- File:        sql/03_tests/13_dq_funnel.sql
-- Purpose:     6 assertions on the funnel star
-- =============================================================================

WITH m AS (
    SELECT (SELECT count(*) FROM funnel.fact_funnel_events) AS fact_n,
           (SELECT count(*) FROM stg.events)                AS stg_n
)
SELECT qa.record('DQ-funnel_events-01', 'funnel.fact_funnel_events', 'volume', 'blocking',
                 'event count equals staging (884,312)',
                 m.fact_n || ' vs ' || m.stg_n, m.fact_n = m.stg_n AND m.fact_n = 884312) FROM m;

WITH a AS (
    SELECT event_type, count(*) AS n FROM funnel.fact_funnel_events GROUP BY 1
),
b AS (
    SELECT event_type, count(*) AS n FROM stg.events GROUP BY 1
),
m AS (
    SELECT count(*) AS mismatched
    FROM b FULL JOIN a USING (event_type)
    WHERE coalesce(a.n, -1) <> coalesce(b.n, -1)
)
SELECT qa.record('DQ-funnel_events-02', 'funnel.fact_funnel_events', 'reconciliation', 'blocking',
                 'per-event-type counts match staging',
                 m.mismatched || ' event types differ', m.mismatched = 0) FROM m;

WITH m AS (
    SELECT count(*) FILTER (WHERE product_sk IS NULL) AS no_product, count(*) AS total
    FROM funnel.fact_funnel_events
)
SELECT qa.record('DQ-funnel_events-03', 'funnel.fact_funnel_events', 'coverage', 'warning',
                 'events without a resolvable product <= 5%',
                 m.no_product || ' of ' || m.total || ' (' ||
                 round(100.0 * m.no_product / nullif(m.total, 0), 2) || '%)',
                 m.no_product::numeric / nullif(m.total, 0) <= 0.05) FROM m;

WITH m AS (
    SELECT (SELECT count(*) FROM funnel.fact_funnel_sessions)          AS fact_n,
           (SELECT count(DISTINCT user_session) FROM stg.events)       AS stg_n
)
SELECT qa.record('DQ-funnel_sessions-01', 'funnel.fact_funnel_sessions', 'volume', 'blocking',
                 'one row per session (490,398)',
                 m.fact_n || ' vs ' || m.stg_n, m.fact_n = m.stg_n AND m.fact_n = 490398) FROM m;

WITH m AS (
    SELECT count(*) AS n
    FROM funnel.fact_funnel_sessions
    WHERE stage_reached <> CASE WHEN has_purchase THEN 3
                                WHEN has_cart THEN 2
                                ELSE 1 END
)
SELECT qa.record('DQ-funnel_sessions-02', 'funnel.fact_funnel_sessions', 'business_rule', 'blocking',
                 'stage_reached agrees with the has_* flags',
                 m.n || ' inconsistent rows', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) FILTER (WHERE has_purchase) AS purchase,
           count(*) FILTER (WHERE has_cart)     AS cart,
           count(*) FILTER (WHERE has_view)     AS view
    FROM funnel.fact_funnel_sessions
)
SELECT qa.record('DQ-funnel_sessions-03', 'funnel.fact_funnel_sessions', 'monotonicity', 'blocking',
                 'purchase <= cart <= view sessions',
                 m.purchase || ' / ' || m.cart || ' / ' || m.view,
                 m.purchase <= m.cart AND m.cart <= m.view) FROM m;
