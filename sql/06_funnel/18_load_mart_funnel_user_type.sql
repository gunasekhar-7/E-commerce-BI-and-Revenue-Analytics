-- =============================================================================
-- File:      sql/06_funnel/18_load_mart_funnel_user_type.sql
-- Business:  BQ-F-03 — how does conversion differ between users with and without
--            a prior purchase in the period?
-- Grain:     one of two user types
-- KPIs:      KPI-F-07 support (user-level conversion by type)
-- Sources:   funnel.fact_funnel_sessions, funnel.fact_funnel_events
-- Provenance: PROXY — "prior purchase" is bounded by the file's five months (A-56)
-- Assumes:   A-56. A user's first purchase timestamp comes from the events; a
--            session is "returning" only if it starts strictly after that timestamp.
--            Sessions have no user column, so the session's user is derived from its
--            events and asserted to be unique per session (DQ-funnel_mart-09).
-- =============================================================================

INSERT INTO mart.funnel_user_type (
    user_type, user_type_label, sessions, session_share_pct, users,
    cart_sessions, purchase_sessions, session_conversion_pct, load_run_id
)
WITH sess_user AS (
    SELECT user_session, min(user_id) AS user_id, count(DISTINCT user_id) AS n_users
    FROM funnel.fact_funnel_events
    GROUP BY 1
),
-- 214 sessions in this file carry more than one user_id. They are excluded from
-- the split and counted on the scorecard, rather than silently assigned to
-- min(user_id) — an arbitrary choice that would misstate A-56 at the margin.
unambiguous AS (
    SELECT su.user_session, su.user_id
    FROM sess_user su
    WHERE su.n_users = 1
),
first_purchase AS (
    SELECT user_id, min(event_ts) AS first_purchase_ts
    FROM funnel.fact_funnel_events
    WHERE event_type = 'purchase'
    GROUP BY 1
),
typed AS (
    SELECT CASE WHEN fp.first_purchase_ts IS NOT NULL
                 AND fp.first_purchase_ts < s.first_event_at
                THEN 'prior_purchase' ELSE 'no_prior_purchase' END AS user_type,
           su.user_id,
           s.has_cart,
           s.has_purchase
    FROM funnel.fact_funnel_sessions s
    JOIN unambiguous su ON su.user_session = s.user_session
    LEFT JOIN first_purchase fp ON fp.user_id = su.user_id
),
tot AS (SELECT count(*) AS all_sessions FROM typed)
SELECT t.user_type,
       CASE t.user_type WHEN 'prior_purchase' THEN 'Purchased earlier in the period'
                        ELSE 'No prior purchase in the period' END,
       count(*),
       round(100.0 * count(*) / NULLIF(max(tot.all_sessions), 0), 3),
       count(DISTINCT t.user_id),
       count(*) FILTER (WHERE t.has_cart),
       count(*) FILTER (WHERE t.has_purchase),
       round(100.0 * count(*) FILTER (WHERE t.has_purchase) / NULLIF(count(*), 0), 3),
       current_setting('app.run_id')::uuid
FROM typed t CROSS JOIN tot
GROUP BY t.user_type
ORDER BY t.user_type;
