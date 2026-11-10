-- =============================================================================
-- File:      sql/04_warehouse/10_load_fact_reviews.sql
-- Business:  BQ-C-05, BQ-R-06 (satisfaction), BQ-R-07 (delivery vs score)
-- Grain:     one row per review (98,410)
-- KPIs:      KPI-C-04, KPI-C-05, KPI-R-09
-- Sources:   stg.order_reviews, stg.orders, stg.customers
-- Provenance: REAL
-- Assumes:   A-29 (latest answer kept per review_id)
-- =============================================================================

INSERT INTO warehouse.fact_reviews (
    review_id, order_id, purchase_date_key, review_date_key, customer_sk,
    review_score, response_hours, has_comment,
    provenance_tag, is_synthetic, load_run_id
)
SELECT r.review_id,
       r.order_id,
       to_char(o.purchase_date, 'YYYYMMDD')::integer,
       to_char(r.created_at::date, 'YYYYMMDD')::integer,
       c.customer_sk,
       r.review_score,
       round(extract(epoch FROM (r.answered_at - r.created_at)) / 3600.0, 2),
       coalesce(r.comment_message, '') <> '',
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM stg.order_reviews r
JOIN stg.orders o             ON o.order_id = r.order_id          -- N:1 reviews -> orders
JOIN stg.customers cu         ON cu.customer_id = o.customer_id
JOIN warehouse.dim_customer c ON c.customer_unique_id = cu.customer_unique_id;
