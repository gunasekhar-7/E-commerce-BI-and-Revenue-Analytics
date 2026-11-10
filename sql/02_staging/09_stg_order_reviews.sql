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

INSERT INTO stg.order_reviews
       (review_id, order_id, review_score, comment_title, comment_message,
        created_at, answered_at)
SELECT DISTINCT ON (trim(review_id))
       trim(review_id)                                  AS review_id,
       trim(order_id)                                   AS order_id,
       coalesce(stg.safe_num(review_score), 0)::int      AS review_score,
       nullif(trim(review_comment_title), '')            AS comment_title,
       nullif(trim(review_comment_message), '')          AS comment_message,
       stg.safe_ts(review_creation_date)                 AS created_at,
       stg.safe_ts(review_answer_timestamp)              AS answered_at
FROM raw.olist_order_reviews
WHERE review_id IS NOT NULL AND trim(review_id) <> ''
ORDER BY trim(review_id), stg.safe_ts(review_answer_timestamp) DESC NULLS LAST;
