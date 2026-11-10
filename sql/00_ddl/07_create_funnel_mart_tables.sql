-- =============================================================================
-- File:        sql/00_ddl/07_create_funnel_mart_tables.sql
-- Purpose:     Presentation tables for Pillar 4 — funnel & event analytics (REES46)
-- Grain:       declared in COMMENT ON TABLE for every table
-- Provenance:  REAL throughout. No modelled, synthetic or revenue figure exists
--              here: REES46 has no order value, currency or quantity (A-20, DR-05).
-- Boundary:    ADR-0001 — every source is funnel.*. warehouse.* is read for the
--              conformed calendar only (A-50), never for a population or a metric.
-- Assumes:     A-45 (three observable stages), A-49 (null-session quarantined),
--              A-52 (monotonicity asserted, not CHECKed), A-54..A-57
-- =============================================================================

-- ------------------------------------------------- mart.funnel_stage_summary --
CREATE TABLE IF NOT EXISTS mart.funnel_stage_summary (
    stage_order           SMALLINT PRIMARY KEY,
    stage_key             TEXT NOT NULL,
    stage_label           TEXT NOT NULL,
    stage_definition      TEXT NOT NULL,
    session_count         BIGINT NOT NULL,
    sessions_share_pct    NUMERIC(7,3) NOT NULL,
    stage_conversion_pct  NUMERIC(7,3),
    drop_off_sessions     BIGINT,
    provenance_tag        TEXT NOT NULL DEFAULT 'REAL'
                          CONSTRAINT ck_funnel_stage__provenance CHECK (provenance_tag IN ('REAL','PROXY')),
    is_synthetic          BOOLEAN NOT NULL DEFAULT false
                          CONSTRAINT ck_funnel_stage__not_synthetic CHECK (is_synthetic = false),
    load_run_id           UUID,
    loaded_at             TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_funnel_stage__order CHECK (stage_order BETWEEN 1 AND 3),
    CONSTRAINT ck_funnel_stage__share CHECK (sessions_share_pct BETWEEN 0 AND 100),
    CONSTRAINT ck_funnel_stage__conv CHECK (stage_conversion_pct IS NULL
                                            OR stage_conversion_pct BETWEEN 0 AND 100)
);
COMMENT ON TABLE mart.funnel_stage_summary IS
    'Grain: one observable funnel stage (3). session_count is a session count, not a sum of lower stages; stage_conversion_pct is stage_n / stage_n-1.';

-- ------------------------------------------------------- mart.funnel_summary --
CREATE TABLE IF NOT EXISTS mart.funnel_summary (
    summary_id              SMALLINT PRIMARY KEY DEFAULT 1
                            CONSTRAINT ck_funnel_summary__single CHECK (summary_id = 1),
    observation_start       DATE NOT NULL,
    observation_end         DATE NOT NULL,
    session_count           BIGINT NOT NULL,
    identified_user_count   BIGINT NOT NULL,
    purchase_user_count     BIGINT NOT NULL,
    view_sessions           BIGINT NOT NULL,
    cart_sessions           BIGINT NOT NULL,
    purchase_sessions       BIGINT NOT NULL,
    sessions_without_view   BIGINT NOT NULL,
    sessions_with_multiple_users BIGINT NOT NULL,
    view_rate_pct           NUMERIC(7,3) NOT NULL,
    add_to_cart_pct         NUMERIC(7,3) NOT NULL,
    cart_to_purchase_pct    NUMERIC(7,3) NOT NULL,
    session_conversion_pct  NUMERIC(7,3) NOT NULL,
    user_conversion_pct     NUMERIC(7,3) NOT NULL,
    events_per_session      NUMERIC(8,3) NOT NULL,
    stage_count             SMALLINT NOT NULL,
    blocked_kpis            TEXT NOT NULL,
    provenance_tag          TEXT NOT NULL DEFAULT 'REAL'
                            CONSTRAINT ck_funnel_summary__provenance CHECK (provenance_tag IN ('REAL','PROXY')),
    is_synthetic            BOOLEAN NOT NULL DEFAULT false
                            CONSTRAINT ck_funnel_summary__not_synthetic CHECK (is_synthetic = false),
    load_run_id             UUID,
    loaded_at               TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_funnel_summary__rates CHECK (
        view_rate_pct BETWEEN 0 AND 100 AND add_to_cart_pct BETWEEN 0 AND 100
        AND cart_to_purchase_pct BETWEEN 0 AND 100
        AND session_conversion_pct BETWEEN 0 AND 100
        AND user_conversion_pct BETWEEN 0 AND 100)
);
COMMENT ON TABLE mart.funnel_summary IS
    'Grain: one row (the funnel scorecard). KPI-F-01..F-08 only. blocked_kpis carries the two KPIs the source cannot support, so no reader can mistake their absence for zero.';

-- --------------------------------------------------------- mart.funnel_daily --
CREATE TABLE IF NOT EXISTS mart.funnel_daily (
    date_key               INTEGER PRIMARY KEY,
    full_date              DATE NOT NULL,
    sessions               BIGINT NOT NULL,
    view_sessions          BIGINT NOT NULL,
    cart_sessions          BIGINT NOT NULL,
    purchase_sessions      BIGINT NOT NULL,
    session_conversion_pct NUMERIC(7,3) NOT NULL,
    event_count            BIGINT NOT NULL,
    view_events            BIGINT NOT NULL,
    cart_events            BIGINT NOT NULL,
    purchase_events        BIGINT NOT NULL,
    is_edge_day            BOOLEAN NOT NULL,
    provenance_tag         TEXT NOT NULL DEFAULT 'REAL'
                           CONSTRAINT ck_funnel_daily__provenance CHECK (provenance_tag IN ('REAL','PROXY')),
    is_synthetic           BOOLEAN NOT NULL DEFAULT false
                           CONSTRAINT ck_funnel_daily__not_synthetic CHECK (is_synthetic = false),
    load_run_id            UUID,
    loaded_at              TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE mart.funnel_daily IS
    'Grain: one calendar day of the REES46 observation window. is_edge_day marks the partial first/last day so a trend chart does not read a half-day as a collapse.';

-- ------------------------------------------------------ mart.funnel_category --
CREATE TABLE IF NOT EXISTS mart.funnel_category (
    category_code          TEXT PRIMARY KEY,
    is_category_unknown    BOOLEAN NOT NULL,
    sessions_touching      BIGINT NOT NULL,
    view_sessions          BIGINT NOT NULL,
    cart_sessions          BIGINT NOT NULL,
    purchase_sessions      BIGINT NOT NULL,
    view_to_cart_pct       NUMERIC(7,3),
    cart_to_purchase_pct   NUMERIC(7,3),
    end_to_end_pct         NUMERIC(7,3),
    provenance_tag         TEXT NOT NULL DEFAULT 'REAL'
                           CONSTRAINT ck_funnel_cat__provenance CHECK (provenance_tag IN ('REAL','PROXY')),
    is_synthetic           BOOLEAN NOT NULL DEFAULT false
                           CONSTRAINT ck_funnel_cat__not_synthetic CHECK (is_synthetic = false),
    load_run_id            UUID,
    loaded_at              TIMESTAMPTZ NOT NULL DEFAULT now(),
    -- A-58: a rate with a zero denominator is undefined, so it is NULL. Storing 0
    -- would read as "nobody converts", which is a different and false claim.
    -- No upper bound of 100 is imposed here: at category grain a session can buy
    -- without ever viewing (F5), so the numerator is not a subset of the
    -- denominator and end-to-end can legitimately exceed 100%. DQ-funnel_mart-16
    -- requires every such row to be explained by purchases > view sessions.
    CONSTRAINT ck_funnel_cat__rates CHECK (
        (view_to_cart_pct     IS NULL OR view_to_cart_pct     >= 0)
        AND (cart_to_purchase_pct IS NULL OR cart_to_purchase_pct >= 0)
        AND (end_to_end_pct       IS NULL OR end_to_end_pct       >= 0)
        AND (cart_sessions > 0 OR cart_to_purchase_pct IS NULL)
        AND (view_sessions > 0 OR view_to_cart_pct IS NULL))
);
COMMENT ON TABLE mart.funnel_category IS
    'Grain: one category x the sessions that touched it (A-55). A session touching two categories appears in both rows, so sessions_touching is NOT additive across categories and must never be summed into a total. A conversion rate is NULL where its denominator is zero (A-58), and a per-category ratio may exceed 100% when sessions buy without viewing (F5).';

-- ----------------------------------------------------- mart.funnel_price_band --
CREATE TABLE IF NOT EXISTS mart.funnel_price_band (
    band_order             SMALLINT PRIMARY KEY,
    band_label             TEXT NOT NULL,
    price_min              NUMERIC(12,2) NOT NULL,
    price_max              NUMERIC(12,2) NOT NULL,
    sessions               BIGINT NOT NULL,
    cart_sessions          BIGINT NOT NULL,
    purchase_sessions      BIGINT NOT NULL,
    cart_rate_pct          NUMERIC(7,3) NOT NULL,
    purchase_rate_pct      NUMERIC(7,3) NOT NULL,
    provenance_tag         TEXT NOT NULL DEFAULT 'PROXY'
                           CONSTRAINT ck_funnel_band__provenance CHECK (provenance_tag IN ('REAL','PROXY')),
    is_synthetic           BOOLEAN NOT NULL DEFAULT false
                           CONSTRAINT ck_funnel_band__not_synthetic CHECK (is_synthetic = false),
    load_run_id            UUID,
    loaded_at              TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_funnel_band__order CHECK (band_order BETWEEN 1 AND 5)
);
COMMENT ON TABLE mart.funnel_price_band IS
    'Grain: one relative price quintile (A-57). Bands are quintiles of session max unit price in an undocumented currency (A-46); they support relative comparison only and never a price or revenue claim.';

-- ------------------------------------------------------ mart.funnel_user_type --
CREATE TABLE IF NOT EXISTS mart.funnel_user_type (
    user_type              TEXT PRIMARY KEY,
    user_type_label        TEXT NOT NULL,
    sessions               BIGINT NOT NULL,
    session_share_pct      NUMERIC(7,3) NOT NULL,
    users                  BIGINT NOT NULL,
    cart_sessions          BIGINT NOT NULL,
    purchase_sessions      BIGINT NOT NULL,
    session_conversion_pct NUMERIC(7,3) NOT NULL,
    provenance_tag         TEXT NOT NULL DEFAULT 'PROXY'
                           CONSTRAINT ck_funnel_uType__provenance CHECK (provenance_tag IN ('REAL','PROXY')),
    is_synthetic           BOOLEAN NOT NULL DEFAULT false
                           CONSTRAINT ck_funnel_uType__not_synthetic CHECK (is_synthetic = false),
    load_run_id            UUID,
    loaded_at              TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_funnel_uType__share CHECK (session_share_pct BETWEEN 0 AND 100)
);
COMMENT ON TABLE mart.funnel_user_type IS
    'Grain: one of two user types. "Returning" means the user had a purchase event earlier in the same five-month file — not a true prior-period customer (A-56).';

-- ------------------------------------------------------ mart.event_type_daily --
CREATE TABLE IF NOT EXISTS mart.event_type_daily (
    date_key            INTEGER NOT NULL,
    full_date           DATE NOT NULL,
    event_type          TEXT NOT NULL,
    event_count         BIGINT NOT NULL,
    sessions            BIGINT NOT NULL,
    users               BIGINT NOT NULL,
    share_of_day_pct    NUMERIC(7,3) NOT NULL,
    provenance_tag      TEXT NOT NULL DEFAULT 'REAL'
                        CONSTRAINT ck_event_daily__provenance CHECK (provenance_tag IN ('REAL','PROXY')),
    is_synthetic        BOOLEAN NOT NULL DEFAULT false
                        CONSTRAINT ck_event_daily__not_synthetic CHECK (is_synthetic = false),
    load_run_id         UUID,
    loaded_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (full_date, event_type),
    CONSTRAINT ck_event_daily__type CHECK (event_type IN ('view','cart','purchase'))
);
COMMENT ON TABLE mart.event_type_daily IS
    'Grain: one day x event type. event_count is additive; sessions and users are distinct counts within the day/type and do not sum across types.';

-- ------------------------------------------------ mart.funnel_session_depth --
CREATE TABLE IF NOT EXISTS mart.funnel_session_depth (
    depth_bucket           TEXT PRIMARY KEY,
    bucket_order           SMALLINT NOT NULL,
    sessions               BIGINT NOT NULL,
    sessions_share_pct     NUMERIC(7,3) NOT NULL,
    cart_sessions          BIGINT NOT NULL,
    purchase_sessions      BIGINT NOT NULL,
    purchase_rate_pct      NUMERIC(7,3) NOT NULL,
    provenance_tag         TEXT NOT NULL DEFAULT 'REAL'
                           CONSTRAINT ck_funnel_depth__provenance CHECK (provenance_tag IN ('REAL','PROXY')),
    is_synthetic           BOOLEAN NOT NULL DEFAULT false
                           CONSTRAINT ck_funnel_depth__not_synthetic CHECK (is_synthetic = false),
    load_run_id            UUID,
    loaded_at              TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_funnel_depth__share CHECK (sessions_share_pct BETWEEN 0 AND 100)
);
COMMENT ON TABLE mart.funnel_session_depth IS
    'Grain: one session-depth bucket. Buckets partition all sessions exactly once, so sessions is additive across buckets.';
