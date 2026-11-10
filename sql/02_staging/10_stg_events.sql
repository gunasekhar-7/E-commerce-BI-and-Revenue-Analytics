-- =============================================================================
-- File:        sql/02_staging/10_stg_events.sql
-- Grain:       one row per deduplicated behavioural event
-- Provenance:  REAL
-- Assumes:     A-19 (exact duplicate events removed), A-44 (period is measured,
--              not the publisher's description), A-45 (no remove_from_cart events)
-- Notes:       event_time arrives as '2020-09-24 11:57:06 UTC'; the suffix is
--              stripped before casting. category_l1 is the first segment of
--              category_code and the only category level available for ~73% of rows.
-- =============================================================================

TRUNCATE stg.events;

WITH typed AS (
    SELECT stg.safe_ts(replace(event_time, ' UTC', ''))  AS event_ts,
           lower(trim(event_type))                       AS event_type,
           trim(product_id)                              AS product_id,
           trim(category_id)                             AS category_id,
           nullif(trim(category_code), '')                AS category_code,
           nullif(lower(trim(brand)), '')                 AS brand,
           stg.safe_num(price)                           AS price,
           trim(user_id)                                 AS user_id,
           trim(user_session)                            AS user_session,
           CASE
               WHEN stg.safe_ts(replace(event_time, ' UTC', '')) IS NULL THEN 'unparseable event_time'
               WHEN lower(trim(event_type)) NOT IN ('view','cart','purchase') THEN 'unknown event_type'
               WHEN user_id IS NULL OR trim(user_id) = '' THEN 'null user_id'
               WHEN user_session IS NULL OR trim(user_session) = '' THEN 'null user_session'
               WHEN stg.safe_num(price) < 0 THEN 'negative price'
           END AS reject_reason
    FROM raw.rees46_events
),
deduped AS (
    SELECT DISTINCT ON (user_id, user_session, product_id, event_type, event_ts) *
    FROM typed
    ORDER BY user_id, user_session, product_id, event_type, event_ts, reject_reason NULLS FIRST
),
rejected AS (
    INSERT INTO qa.rejected_rows (source_table, reason, row_data, run_id)
    SELECT 'stg.events', reject_reason, to_jsonb(d),
           nullif(current_setting('app.run_id', true), '')::uuid
    FROM deduped d
    WHERE reject_reason IS NOT NULL
    RETURNING 1
)
INSERT INTO stg.events
       (event_ts, event_type, product_id, category_id, category_code,
        category_l1, brand, price, user_id, user_session, event_date, event_hour)
SELECT event_ts,
       event_type,
       product_id,
       category_id,
       category_code,
       split_part(category_code, '.', 1)  AS category_l1,
       brand,
       price,
       user_id,
       user_session,
       event_ts::date                     AS event_date,
       extract(hour FROM event_ts)::int   AS event_hour
FROM deduped
WHERE reject_reason IS NULL;
