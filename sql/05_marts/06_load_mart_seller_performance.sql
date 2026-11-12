-- =============================================================================
-- File:      sql/05_marts/06_load_mart_seller_performance.sql
-- Business:  BQ-R-07 — seller revenue concentration and service quality
-- Grain:     one row per seller
-- KPIs:      KPI-R-01, R-04, R-07, R-08 (venue context); review score and
--            late-delivery rate are supporting quality measures, not KPIs
-- Sources:   warehouse.fact_sales, fact_reviews, dim_seller, dim_order_status, dim_date
-- Provenance: REAL
-- Assumes:   A-02, A-03
-- Notes:     Reviews are order-level, so they are aggregated per order BEFORE
--            joining to the seller's order set; joining the review fact to the
--            line fact would fan out revenue and duplicate reviews.
-- Output:    mart.seller_performance
-- =============================================================================

INSERT INTO mart.seller_performance (
    seller_id, state, line_count, order_count, item_revenue, net_revenue,
    revenue_rank, revenue_share_pct, avg_line_value, avg_delivery_days,
    late_delivery_pct, avg_review_score, review_count,
    provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
lines AS (
    SELECT f.seller_sk,
           count(*)                                         AS line_count,
           count(DISTINCT f.order_id)                       AS order_count,
           sum(f.price)::numeric(14,2)                      AS item_revenue,
           sum(f.price + f.freight_value)::numeric(14,2)    AS net_revenue,
           avg(f.price)::numeric(12,2)                      AS avg_line_value
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY f.seller_sk
),
seller_orders AS (
    -- 1:N seller -> order (a seller can ship several lines of one order)
    SELECT f.seller_sk,
           f.order_id,
           max(f.delivery_days)         AS delivery_days,
           bool_or(f.is_late_delivery)  AS is_late_delivery
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY f.seller_sk, f.order_id
),
seller_delivery AS (
    SELECT seller_sk,
           avg(delivery_days)::numeric(6,2) AS avg_delivery_days,
           round(count(*) FILTER (WHERE is_late_delivery) * 100.0
                 / NULLIF(count(*) FILTER (WHERE is_late_delivery IS NOT NULL), 0), 2)::numeric(6,2) AS late_delivery_pct
    FROM seller_orders
    GROUP BY seller_sk
),
order_reviews AS (
    -- 1:N order -> review; collapse to one score per order first
    SELECT order_id,
           avg(review_score)::numeric(3,2) AS review_score,
           count(*)                        AS review_count
    FROM warehouse.fact_reviews
    GROUP BY order_id
),
scores AS (
    SELECT so.seller_sk,
           avg(r.review_score)::numeric(3,2) AS avg_review_score,
           sum(r.review_count)::integer      AS review_count
    FROM seller_orders so
    JOIN order_reviews r ON r.order_id = so.order_id
    GROUP BY so.seller_sk
)
SELECT sl.seller_id,
       sl.state,
       l.line_count,
       l.order_count,
       l.item_revenue,
       l.net_revenue,
       row_number() OVER (ORDER BY l.item_revenue DESC, sl.seller_id)                 AS revenue_rank,
       (l.item_revenue / NULLIF(sum(l.item_revenue) OVER (), 0) * 100)::numeric(6,2) AS revenue_share_pct,
       l.avg_line_value,
       sd.avg_delivery_days,
       sd.late_delivery_pct,
       sc.avg_review_score,
       coalesce(sc.review_count, 0),
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM lines l
JOIN warehouse.dim_seller sl ON sl.seller_sk = l.seller_sk
JOIN seller_delivery sd ON sd.seller_sk = l.seller_sk
LEFT JOIN scores sc ON sc.seller_sk = l.seller_sk
ORDER BY l.item_revenue DESC, sl.seller_id;
