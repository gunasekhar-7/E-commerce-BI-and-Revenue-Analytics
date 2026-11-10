-- =============================================================================
-- File:        sql/00_ddl/03_create_staging_tables.sql
-- Purpose:     Typed, conformed staging layer (raw -> stg)
-- Grain:       declared per table in COMMENT ON TABLE
-- Provenance:  REAL (typed/cleaned source, no invented values)
-- Idempotent:  yes (IF NOT EXISTS)
--
-- Cast helpers: PostgreSQL has no TRY_CAST, so unparseable values would abort a
-- whole load. These return NULL instead, letting the transform route the row to
-- qa.rejected_rows rather than failing the pipeline or silently truncating.
-- =============================================================================

CREATE OR REPLACE FUNCTION stg.safe_ts(txt TEXT) RETURNS TIMESTAMP
LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
    RETURN txt::timestamp;
EXCEPTION WHEN others THEN
    RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION stg.safe_num(txt TEXT) RETURNS NUMERIC
LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
    RETURN txt::numeric;
EXCEPTION WHEN others THEN
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION stg.safe_ts(TEXT)  IS 'Cast text to timestamp, NULL on failure (reject routing).';
COMMENT ON FUNCTION stg.safe_num(TEXT) IS 'Cast text to numeric, NULL on failure (reject routing).';

-- ------------------------------------------------------------------ dims -----
CREATE TABLE IF NOT EXISTS stg.category_translation (
    product_category_name  TEXT PRIMARY KEY,
    product_category_en    TEXT NOT NULL
);
COMMENT ON TABLE stg.category_translation IS 'Grain: one row per Portuguese category label (71).';

CREATE TABLE IF NOT EXISTS stg.customers (
    customer_id         TEXT PRIMARY KEY,
    customer_unique_id  TEXT NOT NULL,
    zip_code_prefix     TEXT,
    city                TEXT,
    state               TEXT
);
COMMENT ON TABLE stg.customers IS 'Grain: one row per order-scoped customer_id. Identity is customer_unique_id (A-05).';

CREATE TABLE IF NOT EXISTS stg.sellers (
    seller_id        TEXT PRIMARY KEY,
    zip_code_prefix  TEXT,
    city             TEXT,
    state            TEXT
);
COMMENT ON TABLE stg.sellers IS 'Grain: one row per seller (3,095).';

CREATE TABLE IF NOT EXISTS stg.geolocation_centroid (
    zip_code_prefix TEXT PRIMARY KEY,
    latitude        NUMERIC(11,7),
    longitude       NUMERIC(11,7),
    city            TEXT,
    state           TEXT,
    point_count     INTEGER NOT NULL,
    lat_spread      NUMERIC(11,7)
);
COMMENT ON TABLE stg.geolocation_centroid IS 'Grain: one row per zip prefix (19,015). Mean lat/lng; spread retained to expose centroid risk (A-09).';

CREATE TABLE IF NOT EXISTS stg.products (
    product_id            TEXT PRIMARY KEY,
    category_pt           TEXT NOT NULL,
    category_en           TEXT NOT NULL,
    is_category_unknown   BOOLEAN NOT NULL,
    weight_g              INTEGER,
    length_cm             INTEGER,
    height_cm             INTEGER,
    width_cm              INTEGER,
    volume_cm3            NUMERIC(12,2),
    photos_qty            INTEGER,
    name_length           INTEGER,
    description_length    INTEGER
);
COMMENT ON TABLE stg.products IS 'Grain: one row per product (32,951). Null category becomes the unknown member (A-10).';

-- ---------------------------------------------------------------- orders -----
CREATE TABLE IF NOT EXISTS stg.orders (
    order_id                TEXT PRIMARY KEY,
    customer_id             TEXT NOT NULL,
    order_status            TEXT NOT NULL,
    is_realised             BOOLEAN NOT NULL,
    is_cancelled            BOOLEAN NOT NULL,
    purchase_at             TIMESTAMP NOT NULL,
    approved_at             TIMESTAMP,
    delivered_carrier_at    TIMESTAMP,
    delivered_customer_at   TIMESTAMP,
    estimated_delivery_at   TIMESTAMP,
    purchase_date           DATE NOT NULL,
    purchase_month          DATE NOT NULL,
    delivery_days           INTEGER,
    estimated_days          INTEGER,
    is_late_delivery        BOOLEAN
);
COMMENT ON TABLE stg.orders IS 'Grain: one row per order (99,441). is_realised = delivered (A-03); cancelled rows retained (A-07).';

CREATE TABLE IF NOT EXISTS stg.order_items (
    order_id          TEXT NOT NULL,
    order_item_id     INTEGER NOT NULL,
    product_id        TEXT NOT NULL,
    seller_id         TEXT NOT NULL,
    shipping_limit_at TIMESTAMP,
    price             NUMERIC(12,2) NOT NULL,
    freight_value     NUMERIC(12,2) NOT NULL,
    gross_line_value  NUMERIC(12,2) NOT NULL,
    PRIMARY KEY (order_id, order_item_id)
);
COMMENT ON TABLE stg.order_items IS 'Grain: one row per order line (112,650). One line = one unit (A-06).';

CREATE TABLE IF NOT EXISTS stg.order_payments (
    order_id           TEXT NOT NULL,
    payment_sequential INTEGER NOT NULL,
    payment_type       TEXT NOT NULL,
    installments       INTEGER NOT NULL,
    payment_value      NUMERIC(12,2) NOT NULL,
    PRIMARY KEY (order_id, payment_sequential)
);
COMMENT ON TABLE stg.order_payments IS 'Grain: one row per payment record (103,886).';

CREATE TABLE IF NOT EXISTS stg.order_reviews (
    review_id      TEXT PRIMARY KEY,
    order_id       TEXT NOT NULL,
    review_score   INTEGER NOT NULL,
    comment_title  TEXT,
    comment_message TEXT,
    created_at     TIMESTAMP,
    answered_at    TIMESTAMP
);
COMMENT ON TABLE stg.order_reviews IS 'Grain: one row per review_id (98,410 after dedupe). Latest answer kept (A-29).';

-- ---------------------------------------------------------------- events -----
CREATE TABLE IF NOT EXISTS stg.events (
    event_ts      TIMESTAMP NOT NULL,
    event_type    TEXT NOT NULL,
    product_id    TEXT,
    category_id   TEXT,
    category_code TEXT,
    category_l1   TEXT,
    brand         TEXT,
    price         NUMERIC(12,2),
    user_id       TEXT NOT NULL,
    user_session  TEXT NOT NULL,
    event_date    DATE NOT NULL,
    event_hour    INTEGER NOT NULL
);
COMMENT ON TABLE stg.events IS 'Grain: one row per deduplicated event (REES46). Separate retailer/period; never joined to Olist (ADR-0001).';

-- ----------------------------------------------------------- price index -----
CREATE TABLE IF NOT EXISTS stg.order_item_price_index (
    order_id        TEXT NOT NULL,
    order_item_id   INTEGER NOT NULL,
    product_id      TEXT NOT NULL,
    price           NUMERIC(12,2) NOT NULL,
    reference_price NUMERIC(12,2),
    price_index     NUMERIC(10,4),
    is_fallback     BOOLEAN NOT NULL,
    window_orders   INTEGER NOT NULL,
    PRIMARY KEY (order_id, order_item_id)
);
COMMENT ON TABLE stg.order_item_price_index IS 'Grain: one row per realised order line. price_index = price / trailing-90-day product median (A-23).';

-- --------------------------------------------------------------- indexes -----
CREATE INDEX IF NOT EXISTS ix_stg_orders__customer    ON stg.orders (customer_id);
CREATE INDEX IF NOT EXISTS ix_stg_orders__purchase    ON stg.orders (purchase_at);
CREATE INDEX IF NOT EXISTS ix_stg_items__product      ON stg.order_items (product_id);
CREATE INDEX IF NOT EXISTS ix_stg_items__seller       ON stg.order_items (seller_id);
CREATE INDEX IF NOT EXISTS ix_stg_payments__order     ON stg.order_payments (order_id);
CREATE INDEX IF NOT EXISTS ix_stg_reviews__order      ON stg.order_reviews (order_id);
CREATE INDEX IF NOT EXISTS ix_stg_customers__unique   ON stg.customers (customer_unique_id);
CREATE INDEX IF NOT EXISTS ix_stg_events__session     ON stg.events (user_session);
CREATE INDEX IF NOT EXISTS ix_stg_events__type_date   ON stg.events (event_type, event_date);
CREATE UNIQUE INDEX IF NOT EXISTS uq_stg_events__dedupe
    ON stg.events (user_id, user_session, product_id, event_type, event_ts);
