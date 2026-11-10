-- =============================================================================
-- File:      sql/06_customers/01_set_rfm_snapshot.sql
-- Business:  A-12 — the RFM reference date, measured and then frozen
-- Grain:     one parameter row
-- Provenance: REAL
-- Notes:     Snapshot = MAX(order_purchase_date) + 1 day, computed from the data.
--            It is written to meta.parameters so every later query (and Power BI)
--            reads the same value instead of CURRENT_DATE, which would make
--            yesterday's screenshot unreproducible today.
-- =============================================================================

UPDATE meta.parameters
SET param_value = (
        -- order-level, not line-level: the final taper orders carry no items, so
        -- deriving this from fact_sales would freeze the wrong date (2018-09-04)
        SELECT (max(purchase_date) + 1)::text
        FROM stg.orders
    ),
    description = 'RFM reference date = MAX(order_purchase_timestamp) + 1 day (A-12). '
                  'Set by src/pipeline/run_customers.py, never CURRENT_DATE.',
    updated_at = now()
WHERE param_key = 'rfm_snapshot_date';
