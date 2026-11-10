-- =============================================================================
-- File:      sql/05_marts/04_load_mart_revenue_by_category.sql
-- Business:  BQ-R-04, BQ-R-06 — category revenue mix and concentration
-- Grain:     one row per product category (category_en)
-- KPIs:      KPI-R-01, R-02, R-04, R-07, R-08, R-11; KPI-D-01/D-02 context
-- Sources:   warehouse.fact_sales, dim_product, dim_order_status, dim_date
-- Provenance: REAL (avg_price_index is PROXY and named accordingly)
-- Assumes:   A-02, A-03, A-23 (38.63% of lines fall back to an all-time median)
-- Output:    mart.revenue_by_category
-- =============================================================================

INSERT INTO mart.revenue_by_category (
    category_en, line_count, order_count, item_revenue, freight_revenue, net_revenue,
    revenue_rank, n_categories, revenue_share_pct, cumulative_item_revenue,
    cumulative_share_pct, is_top20pct, avg_line_value, freight_intensity_pct,
    avg_price_index, price_index_fallback_pct,
    provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
base AS (
    -- 1:N dim_product -> fact_sales
    SELECT pr.category_en,
           count(*)                                            AS line_count,
           count(DISTINCT f.order_id)                          AS order_count,
           sum(f.price)::numeric(14,2)                         AS item_revenue,
           sum(f.freight_value)::numeric(14,2)                 AS freight_revenue,
           sum(f.price + f.freight_value)::numeric(14,2)       AS net_revenue,
           avg(f.price)::numeric(12,2)                         AS avg_line_value,
           avg(f.price_index)::numeric(10,4)                   AS avg_price_index,
           avg(CASE WHEN f.is_price_index_fallback THEN 1 ELSE 0 END)::numeric(6,4) * 100 AS price_index_fallback_pct
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    JOIN warehouse.dim_product pr ON pr.product_sk = f.product_sk
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY pr.category_en
),
ranked AS (
    SELECT b.*,
           row_number() OVER (ORDER BY b.item_revenue DESC, b.category_en) AS revenue_rank,
           count(*) OVER ()                                                AS n_categories,
           sum(b.item_revenue) OVER ()                                     AS total_item_revenue,
           sum(b.item_revenue) OVER (ORDER BY b.item_revenue DESC, b.category_en) AS cumulative_item_revenue
    FROM base b
)
SELECT category_en,
       line_count,
       order_count,
       item_revenue,
       freight_revenue,
       net_revenue,
       revenue_rank,
       n_categories,
       (item_revenue / NULLIF(total_item_revenue, 0) * 100)::numeric(6,2)               AS revenue_share_pct,
       cumulative_item_revenue,
       (cumulative_item_revenue / NULLIF(total_item_revenue, 0) * 100)::numeric(6,2)   AS cumulative_share_pct,
       revenue_rank <= ceil(0.2 * n_categories)                                        AS is_top20pct,
       avg_line_value,
       (freight_revenue / NULLIF(item_revenue, 0) * 100)::numeric(6,2)                 AS freight_intensity_pct,
       avg_price_index,
       price_index_fallback_pct::numeric(6,2),
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM ranked
ORDER BY revenue_rank;
