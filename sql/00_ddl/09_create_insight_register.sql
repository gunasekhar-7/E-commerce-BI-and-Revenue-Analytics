-- =============================================================================
-- File:        sql/00_ddl/09_create_insight_register.sql
-- Purpose:     One row per sentence-level claim in the executive report, with the
--              query that produces it. This is the Phase 9 gate: a number without
--              a claim row is a defect, not a style issue.
-- Grain:       one claim (claim_id)
-- Provenance:  REAL / MODELLED / PROXY / BLOCKED — carried per claim, never implied
-- =============================================================================

CREATE TABLE IF NOT EXISTS mart.insight_claim (
    claim_id        TEXT PRIMARY KEY,
    finding_id      TEXT NOT NULL,
    section         TEXT NOT NULL
                    CONSTRAINT ck_insight__section CHECK (section IN ('headline','support','recommendation','limitation')),
    statement       TEXT NOT NULL,
    value           NUMERIC(18,4) NOT NULL,
    unit            TEXT NOT NULL
                    CONSTRAINT ck_insight__unit CHECK (unit IN ('BRL','count','%','months','days')),
    kpi_id          TEXT,
    provenance      TEXT NOT NULL
                    CONSTRAINT ck_insight__provenance CHECK (provenance IN ('REAL','PROXY','MODELLED','BLOCKED')),
    source_object   TEXT NOT NULL,
    source_sql      TEXT NOT NULL,
    source_file     TEXT NOT NULL,
    verified_value  NUMERIC(18,4),
    variance        NUMERIC(18,4),
    status          TEXT
                    CONSTRAINT ck_insight__status CHECK (status IS NULL OR status IN ('PASS','FAIL')),
    load_run_id     UUID,
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.insight_claim IS
    'Grain: one claim in the executive report. value is what the sentence says; source_sql is re-executed by the runner and must reproduce it; source_object/source_file make the provenance walkable.';
