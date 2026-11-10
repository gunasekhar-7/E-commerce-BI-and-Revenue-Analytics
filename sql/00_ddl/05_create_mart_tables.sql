-- =============================================================================
-- File:        sql/00_ddl/05_create_mart_tables.sql
-- Purpose:     Business-facing mart layer (the only BI contract)
-- Notes:       Every modelled table must have is_synthetic = true AND
--              provenance_tag = 'MODELLED'; the paired CHECK makes a badged row
--              impossible to un-badge by accident (ADR-0002, charter risk table).
-- =============================================================================

-- ------------------------------------------------------- mart.revenue_monthly --
CREATE TABLE IF NOT EXISTS mart.revenue_monthly (
    month_date                   DATE PRIMARY KEY,
    month_label                  TEXT NOT NULL,
    order_count                  INTEGER NOT NULL,
    gross_item_revenue           NUMERIC(14,2) NOT NULL,
    freight_revenue              NUMERIC(14,2) NOT NULL,
    net_revenue                  NUMERIC(14,2) NOT NULL,
    aov                          NUMERIC(12,2),
    active_customers             INTEGER NOT NULL,
    revenue_per_active_customer  NUMERIC(12,2),
    mom_pct                      NUMERIC(8,2),
    yoy_pct                      NUMERIC(8,2),
    revenue_ma3                  NUMERIC(14,2),
    is_window_complete           BOOLEAN NOT NULL,
    provenance_tag               TEXT NOT NULL DEFAULT 'REAL'
                                 CONSTRAINT ck_revenue_monthly__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic                 BOOLEAN NOT NULL DEFAULT false
                                 CONSTRAINT ck_revenue_monthly__not_synthetic CHECK (is_synthetic = false),
    load_run_id                  UUID,
    loaded_at                    TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.revenue_monthly IS
    'Grain: one month inside the analysis window (A-02). KPI-R-01/02/04/07/08/09/10/12/13/14. REAL.';

-- ---------------------------------------------------- mart.revenue_by_category --
CREATE TABLE IF NOT EXISTS mart.revenue_by_category (
    category_en                TEXT PRIMARY KEY,
    line_count                 INTEGER NOT NULL,
    order_count                INTEGER NOT NULL,
    item_revenue               NUMERIC(14,2) NOT NULL,
    freight_revenue            NUMERIC(14,2) NOT NULL,
    net_revenue                NUMERIC(14,2) NOT NULL,
    revenue_rank               INTEGER NOT NULL,
    n_categories               INTEGER NOT NULL,
    revenue_share_pct          NUMERIC(6,2) NOT NULL,
    cumulative_item_revenue    NUMERIC(14,2) NOT NULL,
    cumulative_share_pct       NUMERIC(6,2) NOT NULL,
    is_top20pct                BOOLEAN NOT NULL,
    avg_line_value             NUMERIC(12,2),
    freight_intensity_pct      NUMERIC(6,2),
    avg_price_index            NUMERIC(10,4),
    price_index_fallback_pct   NUMERIC(6,2),
    provenance_tag             TEXT NOT NULL DEFAULT 'REAL'
                               CONSTRAINT ck_revenue_by_category__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic               BOOLEAN NOT NULL DEFAULT false
                               CONSTRAINT ck_revenue_by_category__not_synthetic CHECK (is_synthetic = false),
    load_run_id                UUID,
    loaded_at                  TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.revenue_by_category IS
    'Grain: one product category. KPI-R-11 concentration plus price_index (PROXY) context. REAL.';

-- ------------------------------------------------------- mart.revenue_by_state --
CREATE TABLE IF NOT EXISTS mart.revenue_by_state (
    state                      TEXT PRIMARY KEY,
    order_count                INTEGER NOT NULL,
    customer_count             INTEGER NOT NULL,
    item_revenue               NUMERIC(14,2) NOT NULL,
    freight_revenue            NUMERIC(14,2) NOT NULL,
    net_revenue                NUMERIC(14,2) NOT NULL,
    aov                        NUMERIC(12,2),
    revenue_rank               INTEGER NOT NULL,
    revenue_share_pct          NUMERIC(6,2) NOT NULL,
    freight_intensity_pct      NUMERIC(6,2),
    avg_delivery_days          NUMERIC(6,2),
    late_delivery_pct          NUMERIC(6,2),
    provenance_tag             TEXT NOT NULL DEFAULT 'REAL'
                               CONSTRAINT ck_revenue_by_state__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic               BOOLEAN NOT NULL DEFAULT false
                               CONSTRAINT ck_revenue_by_state__not_synthetic CHECK (is_synthetic = false),
    load_run_id                UUID,
    loaded_at                  TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.revenue_by_state IS
    'Grain: one customer state. Revenue, freight intensity and delivery performance. REAL.';

-- ---------------------------------------------------- mart.seller_performance --
CREATE TABLE IF NOT EXISTS mart.seller_performance (
    seller_id            TEXT PRIMARY KEY,
    state                TEXT,
    line_count           INTEGER NOT NULL,
    order_count          INTEGER NOT NULL,
    item_revenue         NUMERIC(14,2) NOT NULL,
    net_revenue          NUMERIC(14,2) NOT NULL,
    revenue_rank         INTEGER NOT NULL,
    revenue_share_pct    NUMERIC(6,2) NOT NULL,
    avg_line_value       NUMERIC(12,2),
    avg_delivery_days    NUMERIC(6,2),
    late_delivery_pct    NUMERIC(6,2),
    avg_review_score     NUMERIC(3,2),
    review_count         INTEGER,
    provenance_tag       TEXT NOT NULL DEFAULT 'REAL'
                         CONSTRAINT ck_seller_performance__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic         BOOLEAN NOT NULL DEFAULT false
                         CONSTRAINT ck_seller_performance__not_synthetic CHECK (is_synthetic = false),
    load_run_id          UUID,
    loaded_at            TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.seller_performance IS
    'Grain: one seller. Revenue rank plus delivery and review quality. REAL.';

-- -------------------------------------------------- mart.order_status_summary --
CREATE TABLE IF NOT EXISTS mart.order_status_summary (
    order_status       TEXT PRIMARY KEY,
    status_group       TEXT NOT NULL,
    is_realised        BOOLEAN NOT NULL,
    is_leak            BOOLEAN NOT NULL,
    order_count        INTEGER NOT NULL,
    line_count         INTEGER NOT NULL,
    order_value        NUMERIC(14,2) NOT NULL,
    value_share_pct    NUMERIC(6,2) NOT NULL,
    order_share_pct    NUMERIC(6,2) NOT NULL,
    provenance_tag     TEXT NOT NULL DEFAULT 'REAL'
                       CONSTRAINT ck_order_status_summary__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic       BOOLEAN NOT NULL DEFAULT false
                       CONSTRAINT ck_order_status_summary__not_synthetic CHECK (is_synthetic = false),
    load_run_id        UUID,
    loaded_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.order_status_summary IS
    'Grain: one order status. KPI-R-05 booked vs KPI-R-06 leak; leak is never netted into R-04. REAL.';

-- ------------------------------------------------------- mart.installment_mix --
CREATE TABLE IF NOT EXISTS mart.installment_mix (
    installment_band   TEXT PRIMARY KEY,
    order_count        INTEGER NOT NULL,
    order_share_pct    NUMERIC(6,2) NOT NULL,
    net_revenue        NUMERIC(14,2) NOT NULL,
    revenue_share_pct  NUMERIC(6,2) NOT NULL,
    aov                NUMERIC(12,2),
    provenance_tag     TEXT NOT NULL DEFAULT 'REAL'
                       CONSTRAINT ck_installment_mix__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic       BOOLEAN NOT NULL DEFAULT false
                       CONSTRAINT ck_installment_mix__not_synthetic CHECK (is_synthetic = false),
    load_run_id        UUID,
    loaded_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.installment_mix IS
    'Grain: one installment band (1, 2-3, 4-6, 7-12, 13+, no_payment). KPI-D-07 real lever: association only, no causal claim (A-25). REAL.';

-- --------------------------------------------------- mart.profitability_category --
CREATE TABLE IF NOT EXISTS mart.profitability_category (
    category_en           TEXT NOT NULL,
    scenario              TEXT NOT NULL,
    cost_ratio            NUMERIC(6,4) NOT NULL,
    item_revenue          NUMERIC(14,2) NOT NULL,
    modelled_cogs         NUMERIC(14,2) NOT NULL,
    modelled_gross_profit NUMERIC(14,2) NOT NULL,
    margin_pct            NUMERIC(6,2) NOT NULL,
    assumption_version    TEXT NOT NULL,
    provenance_tag        TEXT NOT NULL DEFAULT 'MODELLED'
                          CONSTRAINT ck_profitability_category__provenance CHECK (provenance_tag = 'MODELLED'),
    is_synthetic          BOOLEAN NOT NULL DEFAULT true
                          CONSTRAINT ck_profitability_category__badge CHECK (is_synthetic = true),
    load_run_id           UUID,
    loaded_at             TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_profitability_category PRIMARY KEY (category_en, scenario),
    CONSTRAINT ck_profitability_category__scenario CHECK (scenario IN ('low','central','high'))
);
COMMENT ON TABLE mart.profitability_category IS
    'MODELLED. Grain: category x COGS scenario. KPI-P-01/02/03. Revenue is real; cost is invented by A-21, so the whole row is badged and margin is never quoted as a finding.';

-- ------------------------------------------------------ mart.margin_sensitivity --
CREATE TABLE IF NOT EXISTS mart.margin_sensitivity (
    category_en        TEXT PRIMARY KEY,
    item_revenue       NUMERIC(14,2) NOT NULL,
    margin_pct_low     NUMERIC(6,2) NOT NULL,
    margin_pct_central NUMERIC(6,2) NOT NULL,
    margin_pct_high    NUMERIC(6,2) NOT NULL,
    margin_spread_pct  NUMERIC(6,2) NOT NULL,
    is_rank_stable     BOOLEAN NOT NULL,
    provenance_tag     TEXT NOT NULL DEFAULT 'MODELLED'
                       CONSTRAINT ck_margin_sensitivity__provenance CHECK (provenance_tag = 'MODELLED'),
    is_synthetic       BOOLEAN NOT NULL DEFAULT true
                       CONSTRAINT ck_margin_sensitivity__badge CHECK (is_synthetic = true),
    load_run_id        UUID,
    loaded_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.margin_sensitivity IS
    'MODELLED. Grain: one category. KPI-P-04 range across the three scenarios. is_rank_stable states whether the category keeps its revenue-rank-based margin ordering across scenarios.';

-- --------------------------------------------------- mart.discount_band_summary --
CREATE TABLE IF NOT EXISTS mart.discount_band_summary (
    band                TEXT PRIMARY KEY,
    order_count         INTEGER NOT NULL,
    line_count          INTEGER NOT NULL,
    order_share_pct     NUMERIC(6,2) NOT NULL,
    item_revenue        NUMERIC(14,2) NOT NULL,
    revenue_share_pct   NUMERIC(6,2) NOT NULL,
    aov                 NUMERIC(12,2),
    modelled_margin_pct NUMERIC(6,2),
    mix_shift_check     NUMERIC(6,4) NOT NULL,
    mix_shift_flag      BOOLEAN NOT NULL,
    provenance_tag      TEXT NOT NULL DEFAULT 'MODELLED'
                        CONSTRAINT ck_discount_band_summary__provenance CHECK (provenance_tag = 'MODELLED'),
    is_synthetic        BOOLEAN NOT NULL DEFAULT true
                        CONSTRAINT ck_discount_band_summary__badge CHECK (is_synthetic = true),
    load_run_id         UUID,
    loaded_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.discount_band_summary IS
    'MODELLED. Grain: one synthetic discount band (KPI-D-03). mix_shift_check = total-variation distance between the band''s category mix and the overall mix; flag at >= 0.10 (A-24). KPI-D-05/06.';

-- ----------------------------------------------------------------- indexes ----
CREATE INDEX IF NOT EXISTS ix_order_status_summary__group ON mart.order_status_summary (status_group);
CREATE INDEX IF NOT EXISTS ix_profitability_category__scenario ON mart.profitability_category (scenario);
CREATE INDEX IF NOT EXISTS ix_seller_performance__revenue ON mart.seller_performance (revenue_rank);
