-- =============================================================================
-- File:      sql/06_funnel/14_load_mart_funnel_category.sql
-- Business:  BQ-F-02 — at which stage is drop-off largest, and does that differ
--            by category?
-- Grain:     one category x the sessions that touched it (A-55)
-- KPIs:      KPI-F-04, F-06, F-08 by category; F-05/F-09 remain BLOCKED.
-- Sources:   funnel.fact_funnel_events, funnel.dim_product
-- Provenance: REAL
-- Assumes:   A-55 (session-category pairs, non-additive), A-10 analog (unknown member)
-- Notes:     A session touching two categories contributes to both rows. The
--            per-category rates are valid; a sum over categories is not a total and
--            is explicitly tested against (DQ-funnel_mart-07).
-- =============================================================================

INSERT INTO mart.funnel_category (
    category_code, is_category_unknown, sessions_touching,
    view_sessions, cart_sessions, purchase_sessions,
    view_to_cart_pct, cart_to_purchase_pct, end_to_end_pct, load_run_id
)
WITH pairs AS (
    SELECT coalesce(p.category_code, 'unknown') AS category_code,
           e.user_session,
           bool_or(e.event_type = 'view')       AS has_view,
           bool_or(e.event_type = 'cart')       AS has_cart,
           bool_or(e.event_type = 'purchase')   AS has_purchase
    FROM funnel.fact_funnel_events e
    JOIN funnel.dim_product p ON p.product_sk = e.product_sk
    GROUP BY 1, 2
)
SELECT category_code,
       category_code = 'unknown',
       count(*)                                 AS sessions_touching,
       count(*) FILTER (WHERE has_view)         AS view_sessions,
       count(*) FILTER (WHERE has_cart)         AS cart_sessions,
       count(*) FILTER (WHERE has_purchase)     AS purchase_sessions,
       round(100.0 * count(*) FILTER (WHERE has_cart)
             / NULLIF(count(*) FILTER (WHERE has_view), 0), 3),
       round(100.0 * count(*) FILTER (WHERE has_purchase)
             / NULLIF(count(*) FILTER (WHERE has_cart), 0), 3),
       round(100.0 * count(*) FILTER (WHERE has_purchase)
             / NULLIF(count(*) FILTER (WHERE has_view), 0), 3),
       current_setting('app.run_id')::uuid
FROM pairs
GROUP BY 1
ORDER BY sessions_touching DESC;
