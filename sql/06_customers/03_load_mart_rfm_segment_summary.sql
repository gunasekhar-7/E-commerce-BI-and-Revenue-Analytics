-- =============================================================================
-- File:      sql/06_customers/03_load_mart_rfm_segment_summary.sql
-- Business:  KPI-C-14/C-15 — segment sizes and the value each segment holds
-- Grain:     mart.rfm_segment_summary: one row per segment
--            mart.rfm_segment_m_band:   one row per (segment, monetary band)
-- KPIs:      KPI-C-14, C-15
-- Sources:   mart.customer_rfm
-- Provenance: REAL
-- Assumes:   A-14 (labels from R and F only; Monetary reported within segment)
-- Notes:     Segment revenue is net revenue (price + freight) so the shares
--            reconcile to KPI-R-04 exactly. Monetary scoring itself uses item
--            value (C-12) — the two bases are deliberately different and both
--            are named in the column, because mixing them is how margin work
--            silently changes basis.
-- =============================================================================

INSERT INTO mart.rfm_segment_summary (
    segment, customer_count, customer_share_pct, order_count, net_revenue,
    revenue_share_pct, avg_recency_days, avg_frequency, avg_monetary,
    provenance_tag, is_synthetic, load_run_id
)
SELECT r.segment,
       count(*)                                            AS customer_count,
       (count(*) / NULLIF(sum(count(*)) OVER (), 0) * 100)::numeric(6,2)      AS customer_share_pct,
       sum(r.frequency)                                    AS order_count,
       sum(r.net_revenue)::numeric(14,2)                    AS net_revenue,
       (sum(r.net_revenue) / NULLIF(sum(sum(r.net_revenue)) OVER (), 0) * 100)::numeric(6,2) AS revenue_share_pct,
       avg(r.recency_days)::numeric(8,2),
       avg(r.frequency)::numeric(8,2),
       avg(r.monetary_item_value)::numeric(14,2),
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM mart.customer_rfm r
GROUP BY r.segment
ORDER BY net_revenue DESC;

INSERT INTO mart.rfm_segment_m_band (
    segment, m_band, customer_count, net_revenue, revenue_share_pct,
    provenance_tag, is_synthetic, load_run_id
)
SELECT segment,
       CASE WHEN m_score = 1 THEN 'M1'
            WHEN m_score = 2 THEN 'M2'
            WHEN m_score = 3 THEN 'M3'
            ELSE 'M4-5' END AS m_band,
       count(*),
       sum(net_revenue)::numeric(14,2),
       (sum(net_revenue) / NULLIF(sum(sum(net_revenue)) OVER (), 0) * 100)::numeric(6,2),
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM mart.customer_rfm
GROUP BY 1, 2
ORDER BY 1, 2;
