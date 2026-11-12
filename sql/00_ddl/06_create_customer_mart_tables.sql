-- =============================================================================
-- File:        sql/00_ddl/06_create_customer_mart_tables.sql
-- Purpose:     Customer analytics marts: RFM, segments, cohorts, KPI card
-- Notes:       Every table here is REAL. The customer pillar needs no synthetic
--              input, so the badge CHECK is the inverse of the modelled marts:
--              is_synthetic must be false and the tag must be REAL.
-- =============================================================================

-- --------------------------------------------------------- mart.customer_rfm --
CREATE TABLE IF NOT EXISTS mart.customer_rfm (
    customer_unique_id   TEXT PRIMARY KEY,
    state                TEXT,
    acquisition_month    DATE NOT NULL,
    first_order_date     DATE NOT NULL,
    last_order_date      DATE NOT NULL,
    recency_days         INTEGER NOT NULL,
    frequency            INTEGER NOT NULL,
    monetary_item_value  NUMERIC(14,2) NOT NULL,
    net_revenue          NUMERIC(14,2) NOT NULL,
    avg_order_value      NUMERIC(12,2),
    r_score              SMALLINT NOT NULL,
    f_score              SMALLINT NOT NULL,
    m_score              SMALLINT NOT NULL,
    r_band               TEXT NOT NULL,
    f_band               TEXT NOT NULL,
    rfm_cell             TEXT NOT NULL,
    segment              TEXT NOT NULL,
    is_repeat            BOOLEAN NOT NULL,
    provenance_tag       TEXT NOT NULL DEFAULT 'REAL'
                         CONSTRAINT ck_customer_rfm__provenance CHECK (provenance_tag = 'REAL'),
    is_synthetic         BOOLEAN NOT NULL DEFAULT false
                         CONSTRAINT ck_customer_rfm__not_synthetic CHECK (is_synthetic = false),
    load_run_id          UUID,
    loaded_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_customer_rfm__r_score CHECK (r_score BETWEEN 1 AND 5),
    CONSTRAINT ck_customer_rfm__f_score CHECK (f_score BETWEEN 1 AND 5),
    CONSTRAINT ck_customer_rfm__m_score CHECK (m_score BETWEEN 1 AND 5),
    CONSTRAINT ck_customer_rfm__r_band CHECK (r_band IN ('Active','Cooling','Lapsing','Lapsed')),
    CONSTRAINT ck_customer_rfm__f_band CHECK (f_band IN ('F1','F2','F3','F4-5')),
    CONSTRAINT ck_customer_rfm__segment CHECK (segment IN (
        'New Customers','Potential Loyalists','Loyal Customers','Champions',
        'Promising','Need Attention','Cooling Loyal','At Risk',
        'Lost','Cannot Lose Them'))
);
COMMENT ON TABLE mart.customer_rfm IS
    'Grain: one customer_unique_id with >=1 delivered order in the window. KPI-C-10..C-14. Scores are NTILE(5) with customer_unique_id as the documented tie-break (A-13).';

-- ------------------------------------------------ mart.rfm_segment_summary ---
CREATE TABLE IF NOT EXISTS mart.rfm_segment_summary (
    segment             TEXT PRIMARY KEY,
    customer_count      INTEGER NOT NULL,
    customer_share_pct  NUMERIC(6,2) NOT NULL,
    order_count         INTEGER NOT NULL,
    net_revenue         NUMERIC(14,2) NOT NULL,
    revenue_share_pct   NUMERIC(6,2) NOT NULL,
    avg_recency_days    NUMERIC(8,2),
    avg_frequency       NUMERIC(8,2),
    avg_monetary        NUMERIC(14,2),
    provenance_tag      TEXT NOT NULL DEFAULT 'REAL'
                        CONSTRAINT ck_rfm_segment_summary__provenance CHECK (provenance_tag = 'REAL'),
    is_synthetic        BOOLEAN NOT NULL DEFAULT false
                        CONSTRAINT ck_rfm_segment_summary__not_synthetic CHECK (is_synthetic = false),
    load_run_id         UUID,
    loaded_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.rfm_segment_summary IS
    'Grain: one of the 10 documented segments. KPI-C-14/C-15; segment revenue must sum to KPI-R-04.';

-- ------------------------------------------------ mart.rfm_segment_m_band ---
CREATE TABLE IF NOT EXISTS mart.rfm_segment_m_band (
    segment            TEXT NOT NULL,
    m_band             TEXT NOT NULL,
    customer_count     INTEGER NOT NULL,
    net_revenue        NUMERIC(14,2) NOT NULL,
    revenue_share_pct  NUMERIC(6,2) NOT NULL,
    provenance_tag     TEXT NOT NULL DEFAULT 'REAL'
                       CONSTRAINT ck_rfm_segment_m_band__provenance CHECK (provenance_tag = 'REAL'),
    is_synthetic       BOOLEAN NOT NULL DEFAULT false
                       CONSTRAINT ck_rfm_segment_m_band__not_synthetic CHECK (is_synthetic = false),
    load_run_id        UUID,
    loaded_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_rfm_segment_m_band PRIMARY KEY (segment, m_band),
    CONSTRAINT ck_rfm_segment_m_band__m_band CHECK (m_band IN ('M1','M2','M3','M4-5'))
);
COMMENT ON TABLE mart.rfm_segment_m_band IS
    'Grain: segment x monetary band. Monetary is reported WITHIN segments so the 10 labels stay auditable (A-14).';

-- ---------------------------------------------------- mart.cohort_retention --
CREATE TABLE IF NOT EXISTS mart.cohort_retention (
    cohort_month         DATE NOT NULL,
    month_index          INTEGER NOT NULL,
    activity_month       DATE NOT NULL,
    cohort_size          INTEGER NOT NULL,
    retained_customers   INTEGER,
    retention_rate_pct   NUMERIC(6,2),
    is_mature            BOOLEAN NOT NULL,
    is_below_min_size    BOOLEAN NOT NULL,
    provenance_tag       TEXT NOT NULL DEFAULT 'PROXY'
                         CONSTRAINT ck_cohort_retention__provenance CHECK (provenance_tag = 'PROXY'),
    is_synthetic         BOOLEAN NOT NULL DEFAULT false
                         CONSTRAINT ck_cohort_retention__not_synthetic CHECK (is_synthetic = false),
    load_run_id          UUID,
    loaded_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_cohort_retention PRIMARY KEY (cohort_month, month_index),
    CONSTRAINT ck_cohort_retention__index CHECK (month_index BETWEEN 0 AND 12)
);
COMMENT ON TABLE mart.cohort_retention IS
    'PROXY. Grain: cohort month x month index 0..12. Denominator is fixed at month-0 cohort size (A-17). Immature cells are NULL, never 0 (A-16); cohorts below 30 customers are flagged, not dropped (A-15).';

-- ------------------------------------------------------ mart.cohort_summary --
CREATE TABLE IF NOT EXISTS mart.cohort_summary (
    cohort_month                DATE PRIMARY KEY,
    cohort_size                 INTEGER NOT NULL,
    is_below_min_size           BOOLEAN NOT NULL,
    net_revenue                 NUMERIC(14,2) NOT NULL,
    revenue_share_pct           NUMERIC(6,2) NOT NULL,
    repeat_rate_pct             NUMERIC(6,2),
    retention_m1_pct            NUMERIC(6,2),
    retention_m3_pct            NUMERIC(6,2),
    retention_m6_pct            NUMERIC(6,2),
    retention_m12_pct           NUMERIC(6,2),
    provenance_tag              TEXT NOT NULL DEFAULT 'PROXY'
                                CONSTRAINT ck_cohort_summary__provenance CHECK (provenance_tag = 'PROXY'),
    is_synthetic                BOOLEAN NOT NULL DEFAULT false
                                CONSTRAINT ck_cohort_summary__not_synthetic CHECK (is_synthetic = false),
    load_run_id                 UUID,
    loaded_at                   TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.cohort_summary IS
    'PROXY. Grain: one acquisition-proxy cohort month (first delivered order, DR-08). Retention columns are NULL when the cohort is not old enough.';

-- ----------------------------------------------------- mart.customer_monthly --
CREATE TABLE IF NOT EXISTS mart.customer_monthly (
    month_date                    DATE PRIMARY KEY,
    month_label                   TEXT NOT NULL,
    active_customers              INTEGER NOT NULL,
    new_customers                 INTEGER NOT NULL,
    returning_customers           INTEGER NOT NULL,
    net_revenue                   NUMERIC(14,2) NOT NULL,
    new_customer_revenue          NUMERIC(14,2) NOT NULL,
    returning_customer_revenue    NUMERIC(14,2) NOT NULL,
    new_customer_revenue_share_pct NUMERIC(6,2),
    provenance_tag                TEXT NOT NULL DEFAULT 'REAL'
                                  CONSTRAINT ck_customer_monthly__provenance CHECK (provenance_tag = 'REAL'),
    is_synthetic                  BOOLEAN NOT NULL DEFAULT false
                                  CONSTRAINT ck_customer_monthly__not_synthetic CHECK (is_synthetic = false),
    load_run_id                   UUID,
    loaded_at                     TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.customer_monthly IS
    'Grain: one month. KPI-C-01 (new customers) and KPI-C-02 (new-customer revenue share), using first-delivered-order acquisition (DR-08).';

-- ----------------------------------------------------- mart.customer_summary --
CREATE TABLE IF NOT EXISTS mart.customer_summary (
    snapshot_date                  DATE PRIMARY KEY,
    window_start                   DATE NOT NULL,
    window_end                     DATE NOT NULL,
    customer_count                 INTEGER NOT NULL,
    order_count                    INTEGER NOT NULL,
    net_revenue                    NUMERIC(14,2) NOT NULL,
    orders_per_customer            NUMERIC(8,2),
    repeat_rate_pct                NUMERIC(6,2),
    second_order_90d_pct           NUMERIC(6,2),
    second_order_eligible_customers INTEGER NOT NULL,
    median_interpurchase_days      NUMERIC(8,2),
    lapse_rate_pct                 NUMERIC(6,2),
    mean_recency_days              NUMERIC(8,2),
    f1_share_pct                   NUMERIC(6,2),
    min_cohort_size_threshold      INTEGER NOT NULL,
    provenance_tag                 TEXT NOT NULL DEFAULT 'REAL'
                                   CONSTRAINT ck_customer_summary__provenance CHECK (provenance_tag = 'REAL'),
    is_synthetic                   BOOLEAN NOT NULL DEFAULT false
                                   CONSTRAINT ck_customer_summary__not_synthetic CHECK (is_synthetic = false),
    load_run_id                    UUID,
    loaded_at                      TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.customer_summary IS
    'Grain: one row (the snapshot). KPI-C-03..C-06, C-09 plus the A-13 F=1 measurement and the A-15 cohort threshold actually applied.';

-- Idempotent migration for existing databases built with the old REAL constraint on proxy cohorts.
ALTER TABLE mart.cohort_retention DROP CONSTRAINT IF EXISTS ck_cohort_retention__provenance;
ALTER TABLE mart.cohort_retention ALTER COLUMN provenance_tag SET DEFAULT 'PROXY';
UPDATE mart.cohort_retention SET provenance_tag = 'PROXY' WHERE provenance_tag <> 'PROXY';
ALTER TABLE mart.cohort_retention ADD CONSTRAINT ck_cohort_retention__provenance CHECK (provenance_tag = 'PROXY');

ALTER TABLE mart.cohort_summary DROP CONSTRAINT IF EXISTS ck_cohort_summary__provenance;
ALTER TABLE mart.cohort_summary ALTER COLUMN provenance_tag SET DEFAULT 'PROXY';
UPDATE mart.cohort_summary SET provenance_tag = 'PROXY' WHERE provenance_tag <> 'PROXY';
ALTER TABLE mart.cohort_summary ADD CONSTRAINT ck_cohort_summary__provenance CHECK (provenance_tag = 'PROXY');
