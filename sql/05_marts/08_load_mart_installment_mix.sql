-- =============================================================================
-- File:      sql/05_marts/08_load_mart_installment_mix.sql
-- Business:  KPI-D-07 — the one real discount/financing lever in the dataset
-- Grain:     one row per installment band
-- KPIs:      KPI-D-07 (AOV by installment band); supporting KPI-R-04, R-08
-- Sources:   warehouse.fact_sales, fact_payments, dim_order_status, dim_date
-- Provenance: REAL
-- Assumes:   A-25 — association only. Installments are a recorded field, but the
--            data has no experiment, so no causal claim about financing is made.
-- Notes:     Payments are a separate fact (1:N per order), so installments are
--            collapsed to one value per order before joining to revenue. The two
--            A-48 records with installments = 0 are excluded from the max rather
--            than being read as "one installment".
-- =============================================================================

INSERT INTO mart.installment_mix (
    installment_band, order_count, order_share_pct, net_revenue,
    revenue_share_pct, aov, provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
orders AS (
    -- 1:N fact_sales (line) -> order aggregate
    SELECT f.order_id,
           sum(f.price + f.freight_value)::numeric(14,2) AS net_revenue
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    JOIN warehouse.dim_date d ON d.date_key = f.purchase_date_key
    CROSS JOIN p
    WHERE s.is_realised
      AND d.full_date BETWEEN p.d0 AND p.d1
    GROUP BY f.order_id
),
inst AS (
    SELECT order_id,
           max(installments) FILTER (WHERE installments >= 1) AS max_installments
    FROM warehouse.fact_payments
    GROUP BY order_id
),
banded AS (
    SELECT o.net_revenue,
           CASE WHEN i.max_installments IS NULL THEN 'no_payment'
                WHEN i.max_installments = 1      THEN '1'
                WHEN i.max_installments <= 3     THEN '2-3'
                WHEN i.max_installments <= 6     THEN '4-6'
                WHEN i.max_installments <= 12    THEN '7-12'
                ELSE '13+'
           END AS installment_band
    FROM orders o
    LEFT JOIN inst i ON i.order_id = o.order_id
),
base AS (
    SELECT installment_band,
           count(*)                       AS order_count,
           sum(net_revenue)::numeric(14,2) AS net_revenue,
           avg(net_revenue)::numeric(12,2) AS aov
    FROM banded
    GROUP BY installment_band
)
SELECT installment_band,
       order_count,
       (order_count / NULLIF(sum(order_count) OVER (), 0) * 100)::numeric(6,2)   AS order_share_pct,
       net_revenue,
       (net_revenue / NULLIF(sum(net_revenue) OVER (), 0) * 100)::numeric(6,2)   AS revenue_share_pct,
       aov,
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM base
ORDER BY CASE installment_band
             WHEN '1' THEN 1 WHEN '2-3' THEN 2 WHEN '4-6' THEN 3
             WHEN '7-12' THEN 4 WHEN '13+' THEN 5 ELSE 6
         END;
