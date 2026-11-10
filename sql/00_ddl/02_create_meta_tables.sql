-- =============================================================================
-- File:        sql/00_ddl/02_create_meta_tables.sql
-- Purpose:     Governance scaffolding: run telemetry, table catalogue, frozen
--              parameters, quality results, rejected-row quarantine
-- Grain:       n/a (DDL)
-- Provenance:  n/a
-- Idempotent:  yes (IF NOT EXISTS)
-- =============================================================================

-- Frozen parameters (analysis window, RFM snapshot). Analytics must never use
-- CURRENT_DATE; they read from here instead (A-12, A-02).
CREATE TABLE IF NOT EXISTS meta.parameters (
    param_key     TEXT PRIMARY KEY,
    param_value   TEXT        NOT NULL,
    description   TEXT        NOT NULL,
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- One row per pipeline stage execution.
CREATE TABLE IF NOT EXISTS meta.pipeline_runs (
    run_id        UUID PRIMARY KEY,
    stage         TEXT        NOT NULL,
    status        TEXT        NOT NULL CHECK (status IN ('running', 'succeeded', 'failed', 'skipped')),
    started_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    finished_at   TIMESTAMPTZ,
    rows_affected BIGINT,
    source_file   TEXT,
    message       TEXT
);

CREATE INDEX IF NOT EXISTS ix_pipeline_runs__stage_started
    ON meta.pipeline_runs (stage, started_at DESC);

-- Catalogue of every physical table: provenance and grain are declared, not implied.
CREATE TABLE IF NOT EXISTS meta.table_catalogue (
    schema_name       TEXT NOT NULL,
    table_name        TEXT NOT NULL,
    data_layer        TEXT NOT NULL CHECK (data_layer IN ('raw', 'real', 'derived', 'synthetic')),
    provenance_tag    TEXT NOT NULL CHECK (provenance_tag IN ('REAL', 'PROXY', 'MODELLED', 'BLOCKED', 'N/A')),
    grain_description TEXT,
    source_file       TEXT,
    built_by          TEXT,
    built_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    note              TEXT,
    PRIMARY KEY (schema_name, table_name)
);

-- Data-quality assertion results (written by sql/03_tests, read by the pipeline gate).
CREATE TABLE IF NOT EXISTS qa.check_results (
    check_id    TEXT        NOT NULL,
    table_name  TEXT        NOT NULL,
    rule_type   TEXT        NOT NULL,
    severity    TEXT        NOT NULL CHECK (severity IN ('blocking', 'warning')),
    expected    TEXT,
    actual      TEXT,
    status      TEXT        NOT NULL CHECK (status IN ('PASS', 'FAIL', 'SKIP')),
    run_id      UUID,
    run_ts      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS ix_check_results__status_ts
    ON qa.check_results (status, run_ts DESC);

-- Quarantine: rows that failed a cast or a domain rule. Never silently dropped.
CREATE TABLE IF NOT EXISTS qa.rejected_rows (
    id            BIGSERIAL PRIMARY KEY,
    source_table  TEXT NOT NULL,
    source_file   TEXT,
    reason        TEXT NOT NULL,
    row_data      JSONB,
    run_id        UUID,
    rejected_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Seed the frozen parameters (idempotent).
INSERT INTO meta.parameters (param_key, param_value, description) VALUES
    ('analysis_start_date', '2017-01-01', 'First date in the analysis window (A-02). 2016-09..12 excluded as too thin to baseline.'),
    ('analysis_end_date',   '2018-08-31', 'Last date in the analysis window (A-02). 2018-09..10 excluded as dataset taper.'),
    ('rfm_snapshot_date',   'PENDING_PHASE_6', 'RFM reference date = MAX(order_purchase_timestamp) + 1 day (A-12). Set in Phase 6.'),
    ('cogs_scenario',       'central', 'Active COGS scenario for modelled margin: low | central | high (A-21).')
ON CONFLICT (param_key) DO NOTHING;
