-- =============================================================================
-- File:        sql/00_ddl/01_create_schemas.sql
-- Purpose:     Create the layered schemas defined in docs/00_project_charter.md §5
-- Grain:       n/a (DDL)
-- Provenance:  n/a
-- Idempotent:  yes (IF NOT EXISTS)
-- =============================================================================

-- 1 · Landing zone: immutable, untyped (all TEXT + load_ts + source_file)
CREATE SCHEMA IF NOT EXISTS raw;

-- 2 · Typed, cleaned, conformed
CREATE SCHEMA IF NOT EXISTS stg;

-- 3 · Star schema A - Olist transactional subject area
CREATE SCHEMA IF NOT EXISTS warehouse;

-- 4 · Star schema B - REES46 behavioural subject area (never joined to warehouse)
CREATE SCHEMA IF NOT EXISTS funnel;

-- 5 · Synthetic, badged extension (is_synthetic = true enforced)
CREATE SCHEMA IF NOT EXISTS ext;

-- 6 · Business outputs: the only contract Power BI reads
CREATE SCHEMA IF NOT EXISTS mart;

-- 7 · Data-quality results and rejected rows
CREATE SCHEMA IF NOT EXISTS qa;

-- 8 · Pipeline telemetry, table catalogue, parameters
CREATE SCHEMA IF NOT EXISTS meta;

COMMENT ON SCHEMA raw       IS 'Immutable landing zone. All columns TEXT. Loaded only by ingestion.';
COMMENT ON SCHEMA stg       IS 'Typed, deduplicated, conformed. All analysis reads from here or above.';
COMMENT ON SCHEMA warehouse IS 'Star schema A (Olist). dim_* and fact_* only.';
COMMENT ON SCHEMA funnel    IS 'Star schema B (REES46). Separate retailer and period; never joined to warehouse.';
COMMENT ON SCHEMA ext       IS 'Synthetic extension tables. Every row must satisfy is_synthetic = true.';
COMMENT ON SCHEMA mart      IS 'Business-facing outputs. The only schema exposed to Power BI.';
COMMENT ON SCHEMA qa        IS 'Data-quality assertion results and rejected rows.';
COMMENT ON SCHEMA meta      IS 'Pipeline runs, table catalogue, frozen parameters.';
