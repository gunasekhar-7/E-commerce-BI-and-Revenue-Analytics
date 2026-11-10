-- =============================================================================
-- File:      sql/04_warehouse/12_load_funnel_events.sql
-- Business:  BQ-F-01..F-08
-- Grain:     one row per deduplicated event (884,312)
-- KPIs:      KPI-F-01, KPI-F-02, KPI-F-03, KPI-F-04
-- Sources:   stg.events, funnel.dim_product, warehouse.dim_date
-- Provenance: REAL
-- Assumes:   A-19 (dedupe key), A-20 (no revenue from behavioural data)
-- =============================================================================

INSERT INTO funnel.fact_funnel_events (
    event_sk, event_ts, event_date_key, event_hour, event_type, product_id, product_sk,
    user_id, user_session, price,
    provenance_tag, is_synthetic, load_run_id
)
SELECT row_number() OVER (
           ORDER BY event_ts, user_session, coalesce(e.product_id, ''), event_type
       )::bigint,
       event_ts,
       to_char(event_date, 'YYYYMMDD')::integer,
       event_hour,
       event_type,
       e.product_id,
       p.product_sk,
       user_id,
       user_session,
       price,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM stg.events e
LEFT JOIN funnel.dim_product p ON p.product_id = e.product_id;
