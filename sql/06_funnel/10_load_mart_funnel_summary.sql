-- =============================================================================
-- File:      sql/06_funnel/10_load_mart_funnel_summary.sql
-- Business:  BQ-F-01, BQ-F-09 — what is session-level conversion, and how far does
--            user-level conversion diverge from it?
-- Grain:     mart.funnel_summary  one row;  mart.funnel_stage_summary  one stage
-- KPIs:      KPI-F-01..F-04, F-06..F-08.  F-05 and F-09 are BLOCKED and named, not zero.
-- Sources:   funnel.fact_funnel_sessions, funnel.fact_funnel_events
-- Provenance: REAL
-- Assumes:   A-45 (three stages), A-49, A-52, A-54 (2,038 sessions without a view)
-- Notes:     Stage counts come from the independent has_* flags, not from a
--            sequential filter. A session that buys without a view exists (F5), so
--            "view sessions" is 488,360 of 490,398 — not 100% by construction.
-- =============================================================================

INSERT INTO mart.funnel_summary (
    summary_id, observation_start, observation_end,
    session_count, identified_user_count, purchase_user_count,
    view_sessions, cart_sessions, purchase_sessions, sessions_without_view,
    sessions_with_multiple_users,
    view_rate_pct, add_to_cart_pct, cart_to_purchase_pct,
    session_conversion_pct, user_conversion_pct, events_per_session,
    stage_count, blocked_kpis, load_run_id
)
WITH s AS (
    SELECT count(*)                                              AS sessions,
           count(*) FILTER (WHERE has_view)                      AS view_sessions,
           count(*) FILTER (WHERE has_cart)                      AS cart_sessions,
           count(*) FILTER (WHERE has_purchase)                  AS purchase_sessions,
           count(*) FILTER (WHERE NOT has_view)                  AS sessions_without_view
    FROM funnel.fact_funnel_sessions
),
u AS (
    SELECT count(DISTINCT user_id)                                        AS users,
           count(DISTINCT user_id) FILTER (WHERE event_type = 'purchase') AS purchase_users
    FROM funnel.fact_funnel_events
),
e AS (
    SELECT count(*) AS events,
           min(event_ts)::date AS d0,
           max(event_ts)::date AS d1
    FROM funnel.fact_funnel_events
),
-- A-56 precondition: a session that carries more than one user_id cannot be
-- assigned a user type, so it is counted here and excluded from that split.
mu AS (
    SELECT count(*) AS n
    FROM (SELECT user_session FROM funnel.fact_funnel_events
          GROUP BY 1 HAVING count(DISTINCT user_id) > 1) x
)
SELECT 1, e.d0, e.d1,
       s.sessions, u.users, u.purchase_users,
       s.view_sessions, s.cart_sessions, s.purchase_sessions, s.sessions_without_view,
       mu.n,
       round(100.0 * s.view_sessions     / NULLIF(s.sessions, 0), 3),
       round(100.0 * s.cart_sessions     / NULLIF(s.view_sessions, 0), 3),
       round(100.0 * s.purchase_sessions / NULLIF(s.cart_sessions, 0), 3),
       round(100.0 * s.purchase_sessions / NULLIF(s.sessions, 0), 3),
       round(100.0 * u.purchase_users    / NULLIF(u.users, 0), 3),
       round(e.events::numeric          / NULLIF(s.sessions, 0), 3),
       3,
       'KPI-F-05 (no checkout event); KPI-F-09 (0 remove_from_cart events)',
       current_setting('app.run_id')::uuid
FROM s CROSS JOIN u CROSS JOIN e CROSS JOIN mu;

-- Stage rows. stage_conversion_pct and drop_off_sessions are NULL for stage 1
-- because there is no stage 0: the denominator is all sessions (F5).
INSERT INTO mart.funnel_stage_summary (
    stage_order, stage_key, stage_label, stage_definition,
    session_count, sessions_share_pct, stage_conversion_pct, drop_off_sessions, load_run_id
)
WITH s AS (
    SELECT count(*)                             AS sessions,
           count(*) FILTER (WHERE has_view)     AS view_sessions,
           count(*) FILTER (WHERE has_cart)     AS cart_sessions,
           count(*) FILTER (WHERE has_purchase) AS purchase_sessions
    FROM funnel.fact_funnel_sessions
)
SELECT 1, 'view', 'Product view',
       'Session with at least one view event',
       s.view_sessions,
       round(100.0 * s.view_sessions / NULLIF(s.sessions, 0), 3),
       NULL::numeric(7,3), NULL::bigint, current_setting('app.run_id')::uuid
FROM s
UNION ALL
SELECT 2, 'cart', 'Add to cart',
       'Session with at least one cart event',
       s.cart_sessions,
       round(100.0 * s.cart_sessions / NULLIF(s.sessions, 0), 3),
       round(100.0 * s.cart_sessions / NULLIF(s.view_sessions, 0), 3),
       s.view_sessions - s.cart_sessions, current_setting('app.run_id')::uuid
FROM s
UNION ALL
SELECT 3, 'purchase', 'Purchase',
       'Session with at least one purchase event',
       s.purchase_sessions,
       round(100.0 * s.purchase_sessions / NULLIF(s.sessions, 0), 3),
       round(100.0 * s.purchase_sessions / NULLIF(s.cart_sessions, 0), 3),
       s.cart_sessions - s.purchase_sessions, current_setting('app.run_id')::uuid
FROM s;
