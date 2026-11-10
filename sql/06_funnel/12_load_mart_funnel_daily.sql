-- =============================================================================
-- File:      sql/06_funnel/12_load_mart_funnel_daily.sql
-- Business:  BQ-F-05 — is funnel conversion improving or deteriorating across
--            the observation window?
-- Grain:     one calendar day
-- KPIs:      KPI-F-01, F-03, F-04, F-06 (daily decomposition)
-- Sources:   funnel.fact_funnel_sessions, funnel.fact_funnel_events, warehouse.dim_date
-- Provenance: REAL
-- Assumes:   A-50 — dim_date is the conformed calendar, used for labels only. No
--            warehouse fact is read, so this is not a cross-source join (ADR-0001).
-- =============================================================================

INSERT INTO mart.funnel_daily (
    date_key, full_date, sessions, view_sessions, cart_sessions, purchase_sessions,
    session_conversion_pct, event_count, view_events, cart_events, purchase_events,
    is_edge_day, load_run_id
)
WITH obs AS (
    SELECT min(event_ts)::date AS d0, max(event_ts)::date AS d1
    FROM funnel.fact_funnel_events
),
s AS (
    SELECT session_date_key AS date_key,
           count(*)                            AS sessions,
           count(*) FILTER (WHERE has_view)     AS view_sessions,
           count(*) FILTER (WHERE has_cart)     AS cart_sessions,
           count(*) FILTER (WHERE has_purchase) AS purchase_sessions
    FROM funnel.fact_funnel_sessions
    GROUP BY 1
),
e AS (
    SELECT event_date_key AS date_key,
           count(*)                                  AS event_count,
           count(*) FILTER (WHERE event_type = 'view')     AS view_events,
           count(*) FILTER (WHERE event_type = 'cart')     AS cart_events,
           count(*) FILTER (WHERE event_type = 'purchase') AS purchase_events
    FROM funnel.fact_funnel_events
    GROUP BY 1
)
SELECT s.date_key,
       d.full_date,
       s.sessions, s.view_sessions, s.cart_sessions, s.purchase_sessions,
       round(100.0 * s.purchase_sessions / NULLIF(s.sessions, 0), 3),
       coalesce(e.event_count, 0), coalesce(e.view_events, 0),
       coalesce(e.cart_events, 0), coalesce(e.purchase_events, 0),
       d.full_date IN (obs.d0, obs.d1),
       current_setting('app.run_id')::uuid
FROM s
JOIN warehouse.dim_date d ON d.date_key = s.date_key
LEFT JOIN e ON e.date_key = s.date_key
CROSS JOIN obs
ORDER BY s.date_key;
