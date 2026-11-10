-- =============================================================================
-- File:      sql/06_funnel/22_load_mart_funnel_session_depth.sql
-- Business:  BQ-F-08 — do short sessions convert differently from deep ones?
-- Grain:     one session-depth bucket
-- KPIs:      KPI-F-06 support; no KPI ID of its own
-- Sources:   funnel.fact_funnel_sessions
-- Provenance: REAL
-- Assumes:   A-45. Buckets partition all sessions exactly once (asserted).
-- =============================================================================

INSERT INTO mart.funnel_session_depth (
    depth_bucket, bucket_order, sessions, sessions_share_pct,
    cart_sessions, purchase_sessions, purchase_rate_pct, load_run_id
)
WITH b AS (
    SELECT CASE WHEN event_count = 1        THEN 1
                WHEN event_count = 2        THEN 2
                WHEN event_count <= 5       THEN 3
                WHEN event_count <= 10      THEN 4
                WHEN event_count <= 20      THEN 5
                ELSE 6 END AS bucket_order,
           has_cart, has_purchase
    FROM funnel.fact_funnel_sessions
),
tot AS (SELECT count(*) AS all_sessions FROM b)
SELECT CASE bucket_order WHEN 1 THEN '1 event'
                         WHEN 2 THEN '2 events'
                         WHEN 3 THEN '3-5 events'
                         WHEN 4 THEN '6-10 events'
                         WHEN 5 THEN '11-20 events'
                         ELSE '21+ events' END,
       bucket_order,
       count(*),
       round(100.0 * count(*) / NULLIF(max(tot.all_sessions), 0), 3),
       count(*) FILTER (WHERE has_cart),
       count(*) FILTER (WHERE has_purchase),
       round(100.0 * count(*) FILTER (WHERE has_purchase) / NULLIF(count(*), 0), 3),
       current_setting('app.run_id')::uuid
FROM b CROSS JOIN tot
GROUP BY bucket_order
ORDER BY bucket_order;
