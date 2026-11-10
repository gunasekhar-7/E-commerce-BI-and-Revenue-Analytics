-- =============================================================================
-- File:      sql/05_marts/00_truncate_marts.sql
-- Purpose:   Clear mart + ext tables in one statement so the rebuild is idempotent
-- =============================================================================

TRUNCATE mart.discount_band_summary,
         mart.margin_sensitivity,
         mart.profitability_category,
         mart.installment_mix,
         mart.order_status_summary,
         mart.seller_performance,
         mart.revenue_by_state,
         mart.revenue_by_category,
         mart.revenue_monthly,
         ext.discount_register,
         ext.product_cost;
