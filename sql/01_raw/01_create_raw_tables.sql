-- =============================================================================
-- File:        sql/01_raw/01_create_raw_tables.sql
-- Purpose:     Landing tables. Every source column is TEXT: casting is a staging
--              concern, so type problems stay visible instead of being truncated.
-- Grain:       mirrors each source file (see docs/04_data_requirements.md §1)
-- Provenance:  REAL (unmodified source)
-- Idempotent:  yes (IF NOT EXISTS)
--
-- Column order must match the CSV header order: the loader uses COPY ... HEADER,
-- so a misordered column fails loudly rather than silently shifting values.
-- =============================================================================

-- ---------------------------------------------------------------- Olist ------
CREATE TABLE IF NOT EXISTS raw.olist_orders (
    order_id                       TEXT,
    customer_id                    TEXT,
    order_status                   TEXT,
    order_purchase_timestamp       TEXT,
    order_approved_at              TEXT,
    order_delivered_carrier_date   TEXT,
    order_delivered_customer_date  TEXT,
    order_estimated_delivery_date  TEXT,
    load_ts                        TIMESTAMPTZ NOT NULL DEFAULT now(),
    source_file                    TEXT
);
COMMENT ON TABLE raw.olist_orders IS 'Olist orders. Source: olist_orders_dataset.csv (99,441 rows expected)';

CREATE TABLE IF NOT EXISTS raw.olist_order_items (
    order_id             TEXT,
    order_item_id        TEXT,
    product_id           TEXT,
    seller_id            TEXT,
    shipping_limit_date  TEXT,
    price                TEXT,
    freight_value        TEXT,
    load_ts              TIMESTAMPTZ NOT NULL DEFAULT now(),
    source_file          TEXT
);
COMMENT ON TABLE raw.olist_order_items IS 'Olist order lines. Source: olist_order_items_dataset.csv (112,650 rows expected)';

CREATE TABLE IF NOT EXISTS raw.olist_order_payments (
    order_id             TEXT,
    payment_sequential   TEXT,
    payment_type         TEXT,
    payment_installments TEXT,
    payment_value        TEXT,
    load_ts              TIMESTAMPTZ NOT NULL DEFAULT now(),
    source_file          TEXT
);
COMMENT ON TABLE raw.olist_order_payments IS 'Olist payments. Source: olist_order_payments_dataset.csv (103,886 rows expected)';

CREATE TABLE IF NOT EXISTS raw.olist_order_reviews (
    review_id                TEXT,
    order_id                 TEXT,
    review_score             TEXT,
    review_comment_title     TEXT,
    review_comment_message   TEXT,
    review_creation_date     TEXT,
    review_answer_timestamp  TEXT,
    load_ts                  TIMESTAMPTZ NOT NULL DEFAULT now(),
    source_file              TEXT
);
COMMENT ON TABLE raw.olist_order_reviews IS 'Olist reviews. Source: olist_order_reviews_dataset.csv (104,162 rows expected)';

CREATE TABLE IF NOT EXISTS raw.olist_customers (
    customer_id              TEXT,
    customer_unique_id       TEXT,
    customer_zip_code_prefix TEXT,
    customer_city            TEXT,
    customer_state           TEXT,
    load_ts                  TIMESTAMPTZ NOT NULL DEFAULT now(),
    source_file              TEXT
);
COMMENT ON TABLE raw.olist_customers IS 'Olist customers. customer_id is order-scoped; customer_unique_id is the person (A-05)';

CREATE TABLE IF NOT EXISTS raw.olist_products (
    product_id                 TEXT,
    product_category_name      TEXT,
    product_name_lenght        TEXT,
    product_description_lenght TEXT,
    product_photos_qty         TEXT,
    product_weight_g           TEXT,
    product_length_cm          TEXT,
    product_height_cm          TEXT,
    product_width_cm           TEXT,
    load_ts                    TIMESTAMPTZ NOT NULL DEFAULT now(),
    source_file                TEXT
);
COMMENT ON TABLE raw.olist_products IS 'Olist products. Column name typos (lenght) are preserved from source deliberately';

CREATE TABLE IF NOT EXISTS raw.olist_sellers (
    seller_id              TEXT,
    seller_zip_code_prefix TEXT,
    seller_city            TEXT,
    seller_state           TEXT,
    load_ts                TIMESTAMPTZ NOT NULL DEFAULT now(),
    source_file            TEXT
);
COMMENT ON TABLE raw.olist_sellers IS 'Olist sellers. Source: olist_sellers_dataset.csv (3,095 rows expected)';

CREATE TABLE IF NOT EXISTS raw.olist_geolocation (
    geolocation_zip_code_prefix TEXT,
    geolocation_lat             TEXT,
    geolocation_lng             TEXT,
    geolocation_city            TEXT,
    geolocation_state           TEXT,
    load_ts                     TIMESTAMPTZ NOT NULL DEFAULT now(),
    source_file                 TEXT
);
COMMENT ON TABLE raw.olist_geolocation IS 'Olist geolocation. ~1M rows for ~19k zip prefixes; centroid derived in staging (A-09)';

CREATE TABLE IF NOT EXISTS raw.olist_category_translation (
    product_category_name         TEXT,
    product_category_name_english TEXT,
    load_ts                       TIMESTAMPTZ NOT NULL DEFAULT now(),
    source_file                   TEXT
);
COMMENT ON TABLE raw.olist_category_translation IS 'PT -> EN product category names (71 rows expected)';

-- ---------------------------------------------------------------- REES46 -----
CREATE TABLE IF NOT EXISTS raw.rees46_events (
    event_time    TEXT,
    event_type    TEXT,
    product_id    TEXT,
    category_id   TEXT,
    category_code TEXT,
    brand         TEXT,
    price         TEXT,
    user_id       TEXT,
    user_session  TEXT,
    load_ts       TIMESTAMPTZ NOT NULL DEFAULT now(),
    source_file   TEXT
);
COMMENT ON TABLE raw.rees46_events IS 'REES46 behavioural events. Separate retailer/period: never joined to Olist (ADR-0001)';

-- Landing-zone indexes are deliberately absent: raw is write-once and read only
-- by staging, so indexes would slow the load without helping any query.
