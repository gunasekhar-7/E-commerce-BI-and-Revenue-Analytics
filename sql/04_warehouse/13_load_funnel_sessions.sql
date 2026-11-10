-- =============================================================================
-- File:      sql/04_warehouse/13_load_funnel_sessions.sql
-- Business:  BQ-F-02..F-06 (where sessions stop)
-- Grain:     one row per session (488,360)
-- KPIs:      KPI-F-05, KPI-F-06, KPI-F-07, KPI-F-08
-- Sources:   stg.events
-- Provenance: REAL
-- Assumes:   A-17 (three stages; no removal events, F3), A-18 (session = user_session)
-- Notes:     stage_reached is derived from observed events, not from a model.
--            A session that purchased necessarily has a cart event in this data,
--            which DQ-funnel-sessions-04 verifies rather than assumes.
-- =============================================================================

INSERT INTO funnel.fact_funnel_sessions (
    user_session, session_date_key, first_event_at, last_event_at, event_count,
    view_count, cart_count, purchase_count, has_view, has_cart, has_purchase,
    stage_reached, max_price, provenance_tag, is_synthetic, load_run_id
)
SELECT user_session,
       to_char(min(event_date), 'YYYYMMDD')::integer,
       min(event_ts),
       max(event_ts),
       count(*),
       count(*) FILTER (WHERE event_type = 'view'),
       count(*) FILTER (WHERE event_type = 'cart'),
       count(*) FILTER (WHERE event_type = 'purchase'),
       bool_or(event_type = 'view'),
       bool_or(event_type = 'cart'),
       bool_or(event_type = 'purchase'),
       CASE WHEN bool_or(event_type = 'purchase') THEN 3
            WHEN bool_or(event_type = 'cart')     THEN 2
            ELSE 1 END,
       max(price),
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM stg.events
GROUP BY user_session;
