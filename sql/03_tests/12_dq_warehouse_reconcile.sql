-- =============================================================================
-- File:        sql/03_tests/12_dq_warehouse_reconcile.sql
-- Purpose:     5 governance and cross-fact assertions
-- =============================================================================

-- Payments must still cover items + freight after the star build, at fact grain.
WITH per_order AS (
    SELECT f.order_id,
           sum(f.gross_line_value) AS billed,
           coalesce((SELECT sum(p.payment_value) FROM warehouse.fact_payments p
                     WHERE p.order_id = f.order_id), 0) AS paid
    FROM warehouse.fact_sales f
    JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
    WHERE s.status_group = 'realised'
    GROUP BY f.order_id
),
m AS (
    SELECT count(*) FILTER (WHERE billed > 0)                            AS orders,
           count(*) FILTER (WHERE billed > 0 AND abs(paid - billed) <= 0.01) AS ok
    FROM per_order
)
SELECT qa.record('DQ-recon-01', 'warehouse.fact_sales', 'reconciliation', 'warning',
                 '>= 99% of realised orders have payments == items+freight',
                 m.ok || ' of ' || m.orders || ' (' ||
                 round(100.0 * m.ok / nullif(m.orders, 0), 2) || '%)',
                 m.ok::numeric / nullif(m.orders, 0) >= 0.99) FROM m;

-- ADR-0002 enforcement: the real star schemas must contain no synthetic rows.
WITH m AS (
    SELECT (SELECT count(*) FROM warehouse.fact_sales       WHERE is_synthetic) AS sales,
           (SELECT count(*) FROM warehouse.fact_payments    WHERE is_synthetic) AS payments,
           (SELECT count(*) FROM warehouse.fact_reviews     WHERE is_synthetic) AS reviews,
           (SELECT count(*) FROM funnel.fact_funnel_events  WHERE is_synthetic) AS events,
           (SELECT count(*) FROM funnel.fact_funnel_sessions WHERE is_synthetic) AS sessions
)
SELECT qa.record('DQ-recon-02', 'warehouse', 'governance', 'blocking',
                 'zero synthetic rows in warehouse/funnel (ADR-0002)',
                 (m.sales + m.payments + m.reviews + m.events + m.sessions) || ' synthetic rows',
                 (m.sales + m.payments + m.reviews + m.events + m.sessions) = 0) FROM m;

-- Every physical table must be declared in the catalogue with a grain.
WITH actual AS (
    SELECT table_schema AS schema_name, table_name
    FROM information_schema.tables
    WHERE table_schema IN ('warehouse', 'funnel') AND table_type = 'BASE TABLE'
),
m AS (
    SELECT count(*) AS n
    FROM actual a
    LEFT JOIN meta.table_catalogue c
           ON c.schema_name = a.schema_name AND c.table_name = a.table_name
    WHERE c.table_name IS NULL OR c.grain_description IS NULL
)
SELECT qa.record('DQ-recon-03', 'meta.table_catalogue', 'governance', 'blocking',
                 'every warehouse/funnel table has a catalogue entry with a grain',
                 m.n || ' undocumented tables', m.n = 0) FROM m;

-- Referential orphans, asserted rather than trusted to the constraints.
WITH m AS (
    SELECT count(*) AS n
    FROM warehouse.fact_sales f
    LEFT JOIN warehouse.dim_customer c USING (customer_sk)
    WHERE c.customer_sk IS NULL
)
SELECT qa.record('DQ-recon-04', 'warehouse.fact_sales', 'referential', 'blocking',
                 '0 orphan customer keys', m.n || ' orphans', m.n = 0) FROM m;

-- The headline revenue measure, realised only, must equal staging.
WITH m AS (
    SELECT round((SELECT sum(f.price) FROM warehouse.fact_sales f
                  JOIN warehouse.dim_order_status s ON s.status_sk = f.status_sk
                  WHERE s.status_group = 'realised'), 2)                  AS fact_sum,
           round((SELECT sum(i.price) FROM stg.order_items i
                  JOIN stg.orders o USING (order_id)
                  WHERE o.is_realised), 2)                                AS stg_sum
)
SELECT qa.record('DQ-recon-05', 'warehouse.fact_sales', 'reconciliation', 'blocking',
                 'realised item revenue equals staging realised revenue',
                 m.fact_sum || ' vs ' || m.stg_sum, m.fact_sum = m.stg_sum) FROM m;
