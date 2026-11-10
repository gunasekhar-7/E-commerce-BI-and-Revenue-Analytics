-- =============================================================================
-- File:        sql/03_tests/09_dq_business.sql
-- Purpose:     5 cross-entity and business-rule assertions
-- =============================================================================

-- Payments should cover items + freight; A-08 allows a small documented tail.
WITH per_order AS (
    SELECT o.order_id,
           coalesce((SELECT sum(payment_value) FROM stg.order_payments p WHERE p.order_id = o.order_id), 0) AS paid,
           coalesce((SELECT sum(gross_line_value) FROM stg.order_items i WHERE i.order_id = o.order_id), 0) AS billed
    FROM stg.orders o
    WHERE o.is_realised
)
SELECT m.paid_orders_n, m.matched
FROM (
    SELECT count(*) FILTER (WHERE billed > 0)                              AS paid_orders_n,
           count(*) FILTER (WHERE billed > 0 AND abs(paid - billed) <= 0.01) AS matched
    FROM per_order
) m
WHERE qa.record('DQ-biz-01', 'stg.order_payments', 'reconciliation', 'warning',
                'payments equal items+freight within 0.01 for >= 99% of realised orders',
                m.matched || ' of ' || m.paid_orders_n || ' (' ||
                round(100.0 * m.matched / nullif(m.paid_orders_n, 0), 2) || '%)',
                m.matched::numeric / nullif(m.paid_orders_n, 0) >= 0.99) IS NOT NULL;

WITH m AS (
    SELECT round((SELECT sum(gross_line_value) FROM stg.order_items), 2) AS stg_sum,
           round((SELECT sum(coalesce(stg.safe_num(price), 0)
                             + coalesce(stg.safe_num(freight_value), 0))
                  FROM raw.olist_order_items), 2)                         AS raw_sum
)
SELECT qa.record('DQ-biz-02', 'stg.order_items', 'reconciliation', 'blocking',
                 'gross_line_value total equals source price+freight',
                 m.stg_sum || ' vs ' || m.raw_sum, m.stg_sum = m.raw_sum) FROM m;

WITH m AS (
    SELECT count(*) FILTER (WHERE is_realised) AS realised, count(*) AS total
    FROM stg.orders
)
SELECT qa.record('DQ-biz-03', 'stg.orders', 'business_rule', 'warning',
                 'realised share >= 95% (A-03)',
                 m.realised || ' of ' || m.total || ' (' ||
                 round(100.0 * m.realised / nullif(m.total, 0), 2) || '%)',
                 m.realised::numeric / nullif(m.total, 0) >= 0.95) FROM m;

WITH m AS (
    SELECT count(*) FILTER (WHERE is_fallback) AS fallbacks,
           count(*)                           AS total,
           count(*) FILTER (WHERE window_orders = 0) AS no_history
    FROM stg.order_item_price_index
)
SELECT qa.record('DQ-biz-04', 'stg.order_item_price_index', 'capability', 'warning',
                 'price-index fallback share <= 50% (A-23, KPI-D-01 AT RISK)',
                 m.fallbacks || ' of ' || m.total || ' (' ||
                 round(100.0 * m.fallbacks / nullif(m.total, 0), 2) ||
                 '%) fell back; ' || m.no_history || ' had no history',
                 m.fallbacks::numeric / nullif(m.total, 0) <= 0.50) FROM m;

WITH m AS (
    SELECT count(*) AS n
    FROM stg.order_item_price_index
    WHERE price_index IS NOT NULL AND (price_index < 0.05 OR price_index > 20)
)
SELECT qa.record('DQ-biz-05', 'stg.order_item_price_index', 'domain', 'warning',
                 'price_index within 0.05..20 (outside = data error)',
                 m.n || ' extreme values', m.n = 0) FROM m;
