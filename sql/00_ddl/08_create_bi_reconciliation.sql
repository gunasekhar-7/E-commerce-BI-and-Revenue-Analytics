-- =============================================================================
-- File:        sql/00_ddl/08_create_bi_reconciliation.sql
-- Purpose:     One row per semantic-layer measure reconciled against its governed
--              baseline. This is the artefact the Phase 8 gate is checked against.
-- Grain:       one measure (check_key)
-- Provenance:  REAL — the values are measured, and every row records both sides
--              plus the DAX text the model must reproduce.
-- =============================================================================

CREATE TABLE IF NOT EXISTS mart.bi_reconciliation (
    check_key          TEXT PRIMARY KEY,
    page               SMALLINT NOT NULL,
    pillar             TEXT NOT NULL,
    measure_name       TEXT NOT NULL,
    dax_expression     TEXT NOT NULL,
    sql_definition     TEXT NOT NULL,
    path               TEXT NOT NULL
                       CONSTRAINT ck_bi_recon__path CHECK (path IN ('star','mart')),
    baseline_source    TEXT NOT NULL,
    baseline_value     NUMERIC(18,4) NOT NULL,
    semantic_value     NUMERIC(18,4) NOT NULL,
    variance           NUMERIC(18,4) NOT NULL,
    tolerance          NUMERIC(18,4) NOT NULL,
    status             TEXT NOT NULL
                       CONSTRAINT ck_bi_recon__status CHECK (status IN ('PASS','FAIL')),
    provenance_tag     TEXT NOT NULL DEFAULT 'REAL'
                       CONSTRAINT ck_bi_recon__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED')),
    is_synthetic       BOOLEAN NOT NULL DEFAULT false
                       CONSTRAINT ck_bi_recon__not_synthetic CHECK (is_synthetic = false),
    load_run_id        UUID,
    loaded_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.bi_reconciliation IS
    'Grain: one semantic-layer measure. baseline_value comes from the governed mart; semantic_value is recomputed the way the measure is written (path=star reads the facts, path=mart re-aggregates the presentation table). Zero variance is required, not reported.';
