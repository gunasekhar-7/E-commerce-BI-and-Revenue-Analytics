-- =============================================================================
-- File:        sql/02_staging/09_stg_order_reviews.sql
-- Grain:       one row per review_id
-- Provenance:  REAL
-- Assumes:     A-29 — 98,410 distinct review_ids across 99,224 rows; where a
--              review_id repeats, the latest answer timestamp wins.
-- Notes:       FINDING F1: the source has 104,720 physical lines because comments
--              contain quoted newlines; the record count is 99,224 (A-47).
-- =============================================================================

TRUNCATE stg.order_reviews;

WITH parsed AS (
    SELECT trim(review_id)                           AS review_id,
           trim(order_id)                            AS order_id,
           stg.safe_num(review_score)                AS review_score_num,
           nullif(trim(review_comment_title), '')    AS comment_title,
           nullif(trim(review_comment_message), '')  AS comment_message,
           stg.safe_ts(review_creation_date)         AS created_at,
           stg.safe_ts(review_answer_timestamp)      AS answered_at
    FROM raw.olist_order_reviews
),
typed AS (
    SELECT review_id,
           order_id,
           review_score_num::int                     AS review_score,
           comment_title,
           comment_message,
           created_at,
           answered_at,
           CASE
               WHEN review_id IS NULL OR review_id = '' THEN 'null review_id'
               WHEN order_id IS NULL OR order_id = '' THEN 'null order_id'
               WHEN review_score_num IS NULL OR review_score_num NOT BETWEEN 1 AND 5 THEN 'invalid review_score'
           END AS reject_reason
    FROM parsed
),
deduped AS (
    SELECT DISTINCT ON (review_id) *
    FROM typed
    ORDER BY review_id, answered_at DESC NULLS LAST, reject_reason NULLS FIRST
),
rejected AS (
    INSERT INTO qa.rejected_rows (source_table, source_file, reason, row_data, run_id)
    SELECT 'stg.order_reviews', 'olist_order_reviews_dataset.csv', d.reject_reason, to_jsonb(d),
           nullif(current_setting('app.run_id', true), '')::uuid
    FROM deduped d
    WHERE d.reject_reason IS NOT NULL
    RETURNING 1
)
INSERT INTO stg.order_reviews
       (review_id, order_id, review_score, comment_title, comment_message,
        created_at, answered_at)
SELECT review_id, order_id, review_score, comment_title, comment_message,
       created_at, answered_at
FROM deduped
WHERE reject_reason IS NULL;
