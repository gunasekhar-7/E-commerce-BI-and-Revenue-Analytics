-- =============================================================================
-- File:      sql/06_funnel/00_truncate_funnel_marts.sql
-- Purpose:   Rebuild funnel marts from scratch so a run is idempotent
-- =============================================================================

TRUNCATE mart.funnel_summary,
         mart.funnel_stage_summary,
         mart.funnel_daily,
         mart.funnel_category,
         mart.funnel_price_band,
         mart.funnel_user_type,
         mart.event_type_daily,
         mart.funnel_session_depth;
