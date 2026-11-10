-- =============================================================================
-- File:      sql/04_warehouse/00_truncate_stars.sql
-- Purpose:   Clear all star tables in one statement so the rebuild is idempotent
-- Grain:     n/a
-- Provenance: n/a
-- Notes:     One TRUNCATE listing every table avoids foreign-key ordering
--            problems between dim_customer/dim_geography and the facts.
-- =============================================================================

TRUNCATE funnel.fact_funnel_events,
         funnel.fact_funnel_sessions,
         funnel.dim_product,
         warehouse.fact_sales,
         warehouse.fact_payments,
         warehouse.fact_reviews,
         warehouse.dim_customer,
         warehouse.dim_seller,
         warehouse.dim_geography,
         warehouse.dim_product,
         warehouse.dim_order_status,
         warehouse.dim_payment_type,
         warehouse.dim_date;
