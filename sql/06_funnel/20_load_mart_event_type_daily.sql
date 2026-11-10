-- =============================================================================
-- File:      sql/06_funnel/20_load_mart_event_type_daily.sql
-- Business:  BQ-F-08 — do cart-but-no-purchase sessions show a different event mix?
-- Grain:     one day x event type
-- KPIs:      event-mix support for KPI-F-04 / F-08; no KPI ID of its own
-- Sources:   funnel.fact_funnel_events
-- Provenance: REAL
-- Assumes:   A-45 — three event types only; a fourth would appear here rather than
--            being silently dropped.
-- =============================================================================

INSERT INTO mart.event_type_daily (
    date_key, full_date, event_type, event_count, sessions, users,
    share_of_day_pct, load_run_id
)
WITH agg AS (
    SELECT event_date_key AS date_key,
           event_type,
           count(*)                      AS event_count,
           count(DISTINCT user_session)  AS sessions,
           count(DISTINCT user_id)       AS users
    FROM funnel.fact_funnel_events
    GROUP BY 1, 2
),
day AS (
    SELECT date_key, sum(event_count) AS day_events FROM agg GROUP BY 1
)
SELECT a.date_key,
       d.full_date,
       a.event_type,
       a.event_count,
       a.sessions,
       a.users,
       round(100.0 * a.event_count / NULLIF(day.day_events, 0), 3),
       current_setting('app.run_id')::uuid
FROM agg a
JOIN day ON day.date_key = a.date_key
JOIN warehouse.dim_date d ON d.date_key = a.date_key
ORDER BY a.date_key, a.event_type;
