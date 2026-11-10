-- =============================================================================
-- File:      sql/06_customers/00_truncate_customer_marts.sql
-- Purpose:   Clear customer marts in one statement (idempotent rebuild)
-- =============================================================================

TRUNCATE mart.customer_summary,
         mart.customer_monthly,
         mart.cohort_summary,
         mart.cohort_retention,
         mart.rfm_segment_m_band,
         mart.rfm_segment_summary,
         mart.customer_rfm;
