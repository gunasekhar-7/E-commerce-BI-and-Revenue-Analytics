-- =============================================================================
-- File:        sql/00_ddl/04_create_warehouse_tables.sql
-- Purpose:     Two star schemas (ADR-0001): `warehouse` (Olist, 2017-2018) and
--              `funnel` (REES46, 2020-2021), plus the badged synthetic extension
--              schema `ext` (ADR-0002).
-- Grain:       declared in COMMENT ON TABLE for every table.
-- Provenance:  REAL throughout; `ext` is synthetic-only and enforced by CHECK.
-- Idempotent:  yes (IF NOT EXISTS)
--
-- Date dimension: `warehouse.dim_date` is the single conformed date dimension and
-- spans the union of both retailers' periods, so funnel facts reference it too.
-- The two fact sets are never joined to each other; they share only dimensions.
-- =============================================================================

-- --------------------------------------------------------------- dim_date ----
CREATE TABLE IF NOT EXISTS warehouse.dim_date (
    date_key         INTEGER PRIMARY KEY,
    full_date        DATE NOT NULL,
    year             INTEGER NOT NULL,
    quarter          INTEGER NOT NULL,
    month            INTEGER NOT NULL,
    month_name       TEXT NOT NULL,
    day_of_month     INTEGER NOT NULL,
    day_of_week      INTEGER NOT NULL,
    day_name         TEXT NOT NULL,
    iso_week         INTEGER NOT NULL,
    is_weekend       BOOLEAN NOT NULL,
    year_month       TEXT NOT NULL,
    month_start_date DATE NOT NULL,
    is_window_complete BOOLEAN NOT NULL DEFAULT false,
    provenance_tag   TEXT NOT NULL DEFAULT 'REAL'
                     CONSTRAINT ck_dim_date__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic     BOOLEAN NOT NULL DEFAULT false
                     CONSTRAINT ck_dim_date__not_synthetic CHECK (is_synthetic = false),
    load_run_id      UUID,
    loaded_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_dim_date__full_date UNIQUE (full_date)
);
COMMENT ON TABLE warehouse.dim_date IS
    'Grain: one row per calendar day, 2016-09..2021-02. Conformed across both stars.';
ALTER TABLE warehouse.dim_date ADD COLUMN IF NOT EXISTS is_window_complete BOOLEAN NOT NULL DEFAULT false;

-- ---------------------------------------------------------- dim_geography ----
CREATE TABLE IF NOT EXISTS warehouse.dim_geography (
    geo_sk                BIGINT PRIMARY KEY,
    zip_code_prefix       TEXT NOT NULL,
    latitude              NUMERIC(11,7),
    longitude             NUMERIC(11,7),
    city                  TEXT,
    state                 TEXT,
    point_count           INTEGER NOT NULL,
    lat_spread            NUMERIC(11,7),
    is_single_observation BOOLEAN NOT NULL,
    provenance_tag        TEXT NOT NULL DEFAULT 'REAL'
                          CONSTRAINT ck_dim_geography__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic          BOOLEAN NOT NULL DEFAULT false
                          CONSTRAINT ck_dim_geography__not_synthetic CHECK (is_synthetic = false),
    load_run_id           UUID,
    loaded_at             TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_dim_geography__zip UNIQUE (zip_code_prefix)
);
COMMENT ON TABLE warehouse.dim_geography IS
    'Grain: one row per Brazilian zip prefix (19,015). Coordinates are the mean of observations (A-09).';

-- ----------------------------------------------------------- dim_customer ----
CREATE TABLE IF NOT EXISTS warehouse.dim_customer (
    customer_sk           BIGINT PRIMARY KEY,
    customer_unique_id    TEXT NOT NULL,
    zip_code_prefix       TEXT,
    city                  TEXT,
    state                 TEXT,
    geo_sk                BIGINT,
    order_scoped_id_count INTEGER NOT NULL,
    provenance_tag        TEXT NOT NULL DEFAULT 'REAL'
                          CONSTRAINT ck_dim_customer__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic          BOOLEAN NOT NULL DEFAULT false
                          CONSTRAINT ck_dim_customer__not_synthetic CHECK (is_synthetic = false),
    load_run_id           UUID,
    loaded_at             TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_dim_customer__unique_id UNIQUE (customer_unique_id),
    CONSTRAINT fk_dim_customer__dim_geography FOREIGN KEY (geo_sk)
        REFERENCES warehouse.dim_geography (geo_sk)
);
COMMENT ON TABLE warehouse.dim_customer IS
    'Grain: one person (customer_unique_id, A-05) — 96,096 rows from 99,441 order-scoped ids.';
COMMENT ON COLUMN warehouse.dim_customer.city IS
    'Type 1: taken from the highest order-scoped customer_id, a deterministic tie-break, not a history.';

-- ------------------------------------------------------------ dim_product ----
CREATE TABLE IF NOT EXISTS warehouse.dim_product (
    product_sk            BIGINT PRIMARY KEY,
    product_id            TEXT NOT NULL,
    category_pt           TEXT NOT NULL,
    category_en           TEXT NOT NULL,
    category_l1           TEXT NOT NULL,
    is_category_unknown   BOOLEAN NOT NULL,
    weight_g              INTEGER,
    length_cm             INTEGER,
    height_cm             INTEGER,
    width_cm              INTEGER,
    volume_cm3            NUMERIC(12,2),
    photos_qty            INTEGER,
    name_length           INTEGER,
    description_length    INTEGER,
    is_dimension_complete BOOLEAN NOT NULL,
    provenance_tag        TEXT NOT NULL DEFAULT 'REAL'
                          CONSTRAINT ck_dim_product__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic          BOOLEAN NOT NULL DEFAULT false
                          CONSTRAINT ck_dim_product__not_synthetic CHECK (is_synthetic = false),
    load_run_id           UUID,
    loaded_at             TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_dim_product__product_id UNIQUE (product_id)
);
COMMENT ON TABLE warehouse.dim_product IS
    'Grain: one row per product (32,951). Missing categories resolve to the unknown member (A-10).';

-- ------------------------------------------------------------- dim_seller ----
CREATE TABLE IF NOT EXISTS warehouse.dim_seller (
    seller_sk       BIGINT PRIMARY KEY,
    seller_id       TEXT NOT NULL,
    zip_code_prefix TEXT,
    city            TEXT,
    state           TEXT,
    geo_sk          BIGINT,
    provenance_tag  TEXT NOT NULL DEFAULT 'REAL'
                    CONSTRAINT ck_dim_seller__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic    BOOLEAN NOT NULL DEFAULT false
                    CONSTRAINT ck_dim_seller__not_synthetic CHECK (is_synthetic = false),
    load_run_id     UUID,
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_dim_seller__seller_id UNIQUE (seller_id),
    CONSTRAINT fk_dim_seller__dim_geography FOREIGN KEY (geo_sk)
        REFERENCES warehouse.dim_geography (geo_sk)
);
COMMENT ON TABLE warehouse.dim_seller IS 'Grain: one row per seller (3,095).';

-- ------------------------------------------------------- dim_order_status ----
CREATE TABLE IF NOT EXISTS warehouse.dim_order_status (
    status_sk     INTEGER PRIMARY KEY,
    order_status  TEXT NOT NULL,
    is_realised   BOOLEAN NOT NULL,
    is_cancelled  BOOLEAN NOT NULL,
    status_group  TEXT NOT NULL,
    provenance_tag TEXT NOT NULL DEFAULT 'REAL'
                   CONSTRAINT ck_dim_order_status__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic  BOOLEAN NOT NULL DEFAULT false
                   CONSTRAINT ck_dim_order_status__not_synthetic CHECK (is_synthetic = false),
    load_run_id   UUID,
    loaded_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_dim_order_status__status UNIQUE (order_status),
    CONSTRAINT ck_dim_order_status__group CHECK (status_group IN ('realised','lost','in_flight'))
);
COMMENT ON TABLE warehouse.dim_order_status IS
    'Grain: one row per order status (8). status_group is the BI filter; is_realised carries A-03.';

-- ------------------------------------------------------- dim_payment_type ----
CREATE TABLE IF NOT EXISTS warehouse.dim_payment_type (
    payment_type_sk INTEGER PRIMARY KEY,
    payment_type    TEXT NOT NULL,
    provenance_tag  TEXT NOT NULL DEFAULT 'REAL'
                    CONSTRAINT ck_dim_payment_type__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic    BOOLEAN NOT NULL DEFAULT false
                    CONSTRAINT ck_dim_payment_type__not_synthetic CHECK (is_synthetic = false),
    load_run_id     UUID,
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_dim_payment_type__type UNIQUE (payment_type)
);
COMMENT ON TABLE warehouse.dim_payment_type IS 'Grain: one row per payment type (5).';

-- ------------------------------------------------------------- fact_sales ----
CREATE TABLE IF NOT EXISTS warehouse.fact_sales (
    order_id              TEXT NOT NULL,
    order_item_id         INTEGER NOT NULL,
    purchase_date_key     INTEGER NOT NULL,
    delivered_date_key    INTEGER,
    estimated_date_key    INTEGER,
    customer_sk           BIGINT NOT NULL,
    product_sk            BIGINT NOT NULL,
    seller_sk             BIGINT NOT NULL,
    status_sk             INTEGER NOT NULL,
    item_qty              INTEGER NOT NULL DEFAULT 1,
    price                 NUMERIC(12,2) NOT NULL,
    freight_value         NUMERIC(12,2) NOT NULL,
    gross_line_value      NUMERIC(12,2) NOT NULL,
    delivery_days         INTEGER,
    estimated_days        INTEGER,
    is_late_delivery      BOOLEAN,
    price_index           NUMERIC(10,4),
    is_price_index_fallback BOOLEAN,
    provenance_tag        TEXT NOT NULL DEFAULT 'REAL'
                          CONSTRAINT ck_fact_sales__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic          BOOLEAN NOT NULL DEFAULT false
                          CONSTRAINT ck_fact_sales__not_synthetic CHECK (is_synthetic = false),
    load_run_id           UUID,
    loaded_at             TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_fact_sales PRIMARY KEY (order_id, order_item_id),
    CONSTRAINT ck_fact_sales__single_unit CHECK (item_qty = 1),
    CONSTRAINT fk_fact_sales__dim_date FOREIGN KEY (purchase_date_key)
        REFERENCES warehouse.dim_date (date_key),
    CONSTRAINT fk_fact_sales__dim_customer FOREIGN KEY (customer_sk)
        REFERENCES warehouse.dim_customer (customer_sk),
    CONSTRAINT fk_fact_sales__dim_product FOREIGN KEY (product_sk)
        REFERENCES warehouse.dim_product (product_sk),
    CONSTRAINT fk_fact_sales__dim_seller FOREIGN KEY (seller_sk)
        REFERENCES warehouse.dim_seller (seller_sk),
    CONSTRAINT fk_fact_sales__dim_order_status FOREIGN KEY (status_sk)
        REFERENCES warehouse.dim_order_status (status_sk)
);
COMMENT ON TABLE warehouse.fact_sales IS
    'Grain: one order line (112,650) = one unit (A-06). Revenue facts; returns excluded upstream.';
COMMENT ON COLUMN warehouse.fact_sales.price_index IS
    'PROXY (A-23): price / trailing-90-day product median, realised lines only.';
COMMENT ON COLUMN warehouse.fact_sales.is_late_delivery IS
    'NULL where either actual or estimated delivery is missing — not false.';

-- ---------------------------------------------------------- fact_payments ----
CREATE TABLE IF NOT EXISTS warehouse.fact_payments (
    order_id              TEXT NOT NULL,
    payment_sequential    INTEGER NOT NULL,
    purchase_date_key     INTEGER NOT NULL,
    customer_sk           BIGINT NOT NULL,
    payment_type_sk       INTEGER NOT NULL,
    payment_value         NUMERIC(12,2) NOT NULL,
    installments          INTEGER NOT NULL,
    is_valid_installments BOOLEAN NOT NULL,
    provenance_tag        TEXT NOT NULL DEFAULT 'REAL'
                          CONSTRAINT ck_fact_payments__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic          BOOLEAN NOT NULL DEFAULT false
                          CONSTRAINT ck_fact_payments__not_synthetic CHECK (is_synthetic = false),
    load_run_id           UUID,
    loaded_at             TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT pk_fact_payments PRIMARY KEY (order_id, payment_sequential),
    CONSTRAINT ck_fact_payments__installments CHECK (installments >= 0),
    CONSTRAINT fk_fact_payments__dim_date FOREIGN KEY (purchase_date_key)
        REFERENCES warehouse.dim_date (date_key),
    CONSTRAINT fk_fact_payments__dim_customer FOREIGN KEY (customer_sk)
        REFERENCES warehouse.dim_customer (customer_sk),
    CONSTRAINT fk_fact_payments__dim_payment_type FOREIGN KEY (payment_type_sk)
        REFERENCES warehouse.dim_payment_type (payment_type_sk)
);
COMMENT ON TABLE warehouse.fact_payments IS
    'Grain: one payment record (103,886). A separate fact: payments are many-per-order, not per line.';
COMMENT ON COLUMN warehouse.fact_payments.is_valid_installments IS
    'A-48: false for installments < 1 (2 records). Installment KPIs must filter on this flag.';

-- ----------------------------------------------------------- fact_reviews ----
CREATE TABLE IF NOT EXISTS warehouse.fact_reviews (
    review_id         TEXT PRIMARY KEY,
    order_id          TEXT NOT NULL,
    purchase_date_key INTEGER NOT NULL,
    review_date_key   INTEGER,
    customer_sk       BIGINT NOT NULL,
    review_score      INTEGER NOT NULL,
    response_hours    NUMERIC(10,2),
    has_comment       BOOLEAN NOT NULL,
    provenance_tag    TEXT NOT NULL DEFAULT 'REAL'
                      CONSTRAINT ck_fact_reviews__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic      BOOLEAN NOT NULL DEFAULT false
                      CONSTRAINT ck_fact_reviews__not_synthetic CHECK (is_synthetic = false),
    load_run_id       UUID,
    loaded_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_fact_reviews__score CHECK (review_score BETWEEN 1 AND 5),
    CONSTRAINT fk_fact_reviews__dim_date FOREIGN KEY (purchase_date_key)
        REFERENCES warehouse.dim_date (date_key),
    CONSTRAINT fk_fact_reviews__dim_customer FOREIGN KEY (customer_sk)
        REFERENCES warehouse.dim_customer (customer_sk)
);
COMMENT ON TABLE warehouse.fact_reviews IS
    'Grain: one review (98,410). Kept out of fact_sales because one review covers an order, not a line.';

-- ------------------------------------------------------- funnel dim_product --
CREATE TABLE IF NOT EXISTS funnel.dim_product (
    product_sk          BIGINT PRIMARY KEY,
    product_id          TEXT NOT NULL,
    category_id         TEXT,
    category_code       TEXT,
    category_l1         TEXT,
    brand               TEXT,
    is_category_unknown BOOLEAN NOT NULL,
    provenance_tag      TEXT NOT NULL DEFAULT 'REAL'
                        CONSTRAINT ck_funnel_dim_product__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic        BOOLEAN NOT NULL DEFAULT false
                        CONSTRAINT ck_funnel_dim_product__not_synthetic CHECK (is_synthetic = false),
    load_run_id         UUID,
    loaded_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_funnel_dim_product__product_id UNIQUE (product_id)
);
COMMENT ON TABLE funnel.dim_product IS
    'Grain: one REES46 product, attributes from its latest event. Deliberately not shared with warehouse.dim_product (different retailer, ADR-0001).';

-- -------------------------------------------------- funnel fact_funnel_events --
CREATE TABLE IF NOT EXISTS funnel.fact_funnel_events (
    event_sk      BIGINT PRIMARY KEY,
    event_ts      TIMESTAMP NOT NULL,
    event_date_key INTEGER NOT NULL,
    event_hour    INTEGER NOT NULL,
    event_type    TEXT NOT NULL,
    product_id    TEXT,
    product_sk    BIGINT,
    user_id       TEXT NOT NULL,
    user_session  TEXT NOT NULL,
    price         NUMERIC(12,2),
    provenance_tag TEXT NOT NULL DEFAULT 'REAL'
                   CONSTRAINT ck_funnel_events__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic  BOOLEAN NOT NULL DEFAULT false
                   CONSTRAINT ck_funnel_events__not_synthetic CHECK (is_synthetic = false),
    load_run_id   UUID,
    loaded_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_funnel_events__type CHECK (event_type IN ('view','cart','purchase')),
    CONSTRAINT fk_funnel_events__dim_date FOREIGN KEY (event_date_key)
        REFERENCES warehouse.dim_date (date_key),
    CONSTRAINT fk_funnel_events__dim_product FOREIGN KEY (product_sk)
        REFERENCES funnel.dim_product (product_sk)
);
COMMENT ON TABLE funnel.fact_funnel_events IS
    'Grain: one deduplicated event (884,312). Behavioural only: no revenue, no order value (A-20).';

CREATE UNIQUE INDEX IF NOT EXISTS uq_fact_funnel_events__natural_key
    ON funnel.fact_funnel_events (user_id, user_session, product_id, event_type, event_ts);

-- ------------------------------------------------ funnel fact_funnel_sessions --
CREATE TABLE IF NOT EXISTS funnel.fact_funnel_sessions (
    user_session    TEXT PRIMARY KEY,
    session_date_key INTEGER NOT NULL,
    first_event_at  TIMESTAMP NOT NULL,
    last_event_at   TIMESTAMP NOT NULL,
    event_count     INTEGER NOT NULL,
    view_count      INTEGER NOT NULL,
    cart_count      INTEGER NOT NULL,
    purchase_count  INTEGER NOT NULL,
    has_view        BOOLEAN NOT NULL,
    has_cart        BOOLEAN NOT NULL,
    has_purchase    BOOLEAN NOT NULL,
    stage_reached   SMALLINT NOT NULL,
    max_price       NUMERIC(12,2),
    provenance_tag  TEXT NOT NULL DEFAULT 'REAL'
                    CONSTRAINT ck_funnel_sessions__provenance CHECK (provenance_tag IN ('REAL','PROXY','MODELLED','BLOCKED')),
    is_synthetic    BOOLEAN NOT NULL DEFAULT false
                    CONSTRAINT ck_funnel_sessions__not_synthetic CHECK (is_synthetic = false),
    load_run_id     UUID,
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_funnel_sessions__stage CHECK (stage_reached BETWEEN 1 AND 3),
    CONSTRAINT fk_funnel_sessions__dim_date FOREIGN KEY (session_date_key)
        REFERENCES warehouse.dim_date (date_key)
);
COMMENT ON TABLE funnel.fact_funnel_sessions IS
    'Grain: one session (488,360). stage_reached 1=view only, 2=cart, 3=purchase. Three stages, not four (F3).';

-- ---------------------------------------------------------- ext (badged) -----
-- DDL only: populated in Phase 5 together with the documented COGS ratios and
-- discount-register derivation. Creating invented cost ratios here would be
-- exactly the fabrication ADR-0002 forbids.
CREATE TABLE IF NOT EXISTS ext.product_cost (
    category_pt        TEXT NOT NULL,
    scenario           TEXT NOT NULL,
    cost_ratio         NUMERIC(6,4) NOT NULL,
    assumption_source  TEXT NOT NULL,
    assumption_version TEXT NOT NULL,
    is_synthetic       BOOLEAN NOT NULL DEFAULT true,
    CONSTRAINT pk_product_cost PRIMARY KEY (category_pt, scenario),
    CONSTRAINT ck_product_cost__scenario CHECK (scenario IN ('low','central','high')),
    CONSTRAINT ck_product_cost__ratio CHECK (cost_ratio > 0 AND cost_ratio < 1),
    CONSTRAINT ck_product_cost__is_synthetic CHECK (is_synthetic = true)
);
COMMENT ON TABLE ext.product_cost IS
    'SYNTHETIC (A-21). Empty until Phase 5; is_synthetic = true is enforced, never defaulted away.';

CREATE TABLE IF NOT EXISTS ext.discount_register (
    order_id        TEXT NOT NULL,
    order_item_id   INTEGER NOT NULL,
    discount_pct    NUMERIC(7,4) NOT NULL,
    band            TEXT NOT NULL,
    scenario        TEXT NOT NULL,
    assumption_source TEXT NOT NULL,
    is_synthetic    BOOLEAN NOT NULL DEFAULT true,
    CONSTRAINT pk_discount_register PRIMARY KEY (order_id, order_item_id),
    CONSTRAINT ck_discount_register__is_synthetic CHECK (is_synthetic = true)
);
COMMENT ON TABLE ext.discount_register IS
    'SYNTHETIC (DR-04). Empty until Phase 5; no discount field exists in Olist.';

-- ---------------------------------------------------------------- indexes ----
CREATE INDEX IF NOT EXISTS ix_fact_sales__purchase_date ON warehouse.fact_sales (purchase_date_key);
CREATE INDEX IF NOT EXISTS ix_fact_sales__product       ON warehouse.fact_sales (product_sk);
CREATE INDEX IF NOT EXISTS ix_fact_sales__customer      ON warehouse.fact_sales (customer_sk);
CREATE INDEX IF NOT EXISTS ix_fact_sales__seller        ON warehouse.fact_sales (seller_sk);
CREATE INDEX IF NOT EXISTS ix_fact_payments__date       ON warehouse.fact_payments (purchase_date_key);
CREATE INDEX IF NOT EXISTS ix_fact_reviews__date        ON warehouse.fact_reviews (purchase_date_key);
CREATE INDEX IF NOT EXISTS ix_funnel_events__date_type  ON funnel.fact_funnel_events (event_date_key, event_type);
CREATE INDEX IF NOT EXISTS ix_funnel_events__session    ON funnel.fact_funnel_events (user_session);
CREATE INDEX IF NOT EXISTS ix_funnel_sessions__date     ON funnel.fact_funnel_sessions (session_date_key);
