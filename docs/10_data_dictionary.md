# Data dictionary

> **Generated** by `python -m src.pipeline.export_data_dictionary` from
> `information_schema` and `meta.table_catalogue`. Do not edit by hand:
> a hand-maintained dictionary drifts from the schema, this one cannot.
> Generated 2026-11-10 17:53 UTC.

67 tables across 8 schemas. Row counts are planner estimates (`pg_stat_user_tables.n_live_tup`), not exact counts — exact reconciliation lives in `reports/`.

---

## `raw`

Immutable landing tables, all columns TEXT. Types are parsed in `stg` so a bad cast is visible rather than silently truncated.

| Table | Grain | Provenance | Rows (est.) |
|---|---|---|---:|
| `olist_category_translation` | one row per category label | REAL | 71 |
| `olist_customers` | one row per order-scoped customer_id | REAL | 99,441 |
| `olist_geolocation` | one row per geolocation observation | REAL | 1,000,163 |
| `olist_order_items` | one row per order line | REAL | 112,650 |
| `olist_order_payments` | one row per payment record | REAL | 103,886 |
| `olist_order_reviews` | one row per review record | REAL | 99,224 |
| `olist_orders` | one row per order | REAL | 99,441 |
| `olist_products` | one row per product | REAL | 32,951 |
| `olist_sellers` | one row per seller | REAL | 3,095 |
| `rees46_events` | one row per behavioural event | REAL | 885,129 |

### `raw.olist_category_translation`

*unmodified source, all columns TEXT*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `product_category_name` | text | yes |
| 2 | `product_category_name_english` | text | yes |
| 3 | `load_ts` | timestamp with time zone | no |
| 4 | `source_file` | text | yes |

### `raw.olist_customers`

*unmodified source, all columns TEXT*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `customer_id` | text | yes |
| 2 | `customer_unique_id` | text | yes |
| 3 | `customer_zip_code_prefix` | text | yes |
| 4 | `customer_city` | text | yes |
| 5 | `customer_state` | text | yes |
| 6 | `load_ts` | timestamp with time zone | no |
| 7 | `source_file` | text | yes |

### `raw.olist_geolocation`

*unmodified source, all columns TEXT*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `geolocation_zip_code_prefix` | text | yes |
| 2 | `geolocation_lat` | text | yes |
| 3 | `geolocation_lng` | text | yes |
| 4 | `geolocation_city` | text | yes |
| 5 | `geolocation_state` | text | yes |
| 6 | `load_ts` | timestamp with time zone | no |
| 7 | `source_file` | text | yes |

### `raw.olist_order_items`

*unmodified source, all columns TEXT*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `order_id` | text | yes |
| 2 | `order_item_id` | text | yes |
| 3 | `product_id` | text | yes |
| 4 | `seller_id` | text | yes |
| 5 | `shipping_limit_date` | text | yes |
| 6 | `price` | text | yes |
| 7 | `freight_value` | text | yes |
| 8 | `load_ts` | timestamp with time zone | no |
| 9 | `source_file` | text | yes |

### `raw.olist_order_payments`

*unmodified source, all columns TEXT*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `order_id` | text | yes |
| 2 | `payment_sequential` | text | yes |
| 3 | `payment_type` | text | yes |
| 4 | `payment_installments` | text | yes |
| 5 | `payment_value` | text | yes |
| 6 | `load_ts` | timestamp with time zone | no |
| 7 | `source_file` | text | yes |

### `raw.olist_order_reviews`

*unmodified source, all columns TEXT*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `review_id` | text | yes |
| 2 | `order_id` | text | yes |
| 3 | `review_score` | text | yes |
| 4 | `review_comment_title` | text | yes |
| 5 | `review_comment_message` | text | yes |
| 6 | `review_creation_date` | text | yes |
| 7 | `review_answer_timestamp` | text | yes |
| 8 | `load_ts` | timestamp with time zone | no |
| 9 | `source_file` | text | yes |

### `raw.olist_orders`

*unmodified source, all columns TEXT*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `order_id` | text | yes |
| 2 | `customer_id` | text | yes |
| 3 | `order_status` | text | yes |
| 4 | `order_purchase_timestamp` | text | yes |
| 5 | `order_approved_at` | text | yes |
| 6 | `order_delivered_carrier_date` | text | yes |
| 7 | `order_delivered_customer_date` | text | yes |
| 8 | `order_estimated_delivery_date` | text | yes |
| 9 | `load_ts` | timestamp with time zone | no |
| 10 | `source_file` | text | yes |

### `raw.olist_products`

*unmodified source, all columns TEXT*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `product_id` | text | yes |
| 2 | `product_category_name` | text | yes |
| 3 | `product_name_lenght` | text | yes |
| 4 | `product_description_lenght` | text | yes |
| 5 | `product_photos_qty` | text | yes |
| 6 | `product_weight_g` | text | yes |
| 7 | `product_length_cm` | text | yes |
| 8 | `product_height_cm` | text | yes |
| 9 | `product_width_cm` | text | yes |
| 10 | `load_ts` | timestamp with time zone | no |
| 11 | `source_file` | text | yes |

### `raw.olist_sellers`

*unmodified source, all columns TEXT*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `seller_id` | text | yes |
| 2 | `seller_zip_code_prefix` | text | yes |
| 3 | `seller_city` | text | yes |
| 4 | `seller_state` | text | yes |
| 5 | `load_ts` | timestamp with time zone | no |
| 6 | `source_file` | text | yes |

### `raw.rees46_events`

*unmodified source, all columns TEXT*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `event_time` | text | yes |
| 2 | `event_type` | text | yes |
| 3 | `product_id` | text | yes |
| 4 | `category_id` | text | yes |
| 5 | `category_code` | text | yes |
| 6 | `brand` | text | yes |
| 7 | `price` | text | yes |
| 8 | `user_id` | text | yes |
| 9 | `user_session` | text | yes |
| 10 | `load_ts` | timestamp with time zone | no |
| 11 | `source_file` | text | yes |

---

## `stg`

Typed, deduplicated, conformed. Every analysis reads from here or above, never from `raw`.

| Table | Grain | Provenance | Rows (est.) |
|---|---|---|---:|
| `category_translation` | — | — | 71 |
| `customers` | — | — | 99,441 |
| `events` | — | — | 884,312 |
| `geolocation_centroid` | — | — | 19,015 |
| `order_item_price_index` | — | — | 110,197 |
| `order_items` | — | — | 112,650 |
| `order_payments` | — | — | 103,886 |
| `order_reviews` | — | — | 98,410 |
| `orders` | — | — | 99,441 |
| `products` | — | — | 32,951 |
| `sellers` | — | — | 3,095 |

### `stg.category_translation`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `product_category_name` | text | no |
| 2 | `product_category_en` | text | no |

### `stg.customers`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `customer_id` | text | no |
| 2 | `customer_unique_id` | text | no |
| 3 | `zip_code_prefix` | text | yes |
| 4 | `city` | text | yes |
| 5 | `state` | text | yes |

### `stg.events`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `event_ts` | timestamp without time zone | no |
| 2 | `event_type` | text | no |
| 3 | `product_id` | text | yes |
| 4 | `category_id` | text | yes |
| 5 | `category_code` | text | yes |
| 6 | `category_l1` | text | yes |
| 7 | `brand` | text | yes |
| 8 | `price` | numeric | yes |
| 9 | `user_id` | text | no |
| 10 | `user_session` | text | no |
| 11 | `event_date` | date | no |
| 12 | `event_hour` | integer | no |

### `stg.geolocation_centroid`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `zip_code_prefix` | text | no |
| 2 | `latitude` | numeric | yes |
| 3 | `longitude` | numeric | yes |
| 4 | `city` | text | yes |
| 5 | `state` | text | yes |
| 6 | `point_count` | integer | no |
| 7 | `lat_spread` | numeric | yes |

### `stg.order_item_price_index`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `order_id` | text | no |
| 2 | `order_item_id` | integer | no |
| 3 | `product_id` | text | no |
| 4 | `price` | numeric | no |
| 5 | `reference_price` | numeric | yes |
| 6 | `price_index` | numeric | yes |
| 7 | `is_fallback` | boolean | no |
| 8 | `window_orders` | integer | no |

### `stg.order_items`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `order_id` | text | no |
| 2 | `order_item_id` | integer | no |
| 3 | `product_id` | text | no |
| 4 | `seller_id` | text | no |
| 5 | `shipping_limit_at` | timestamp without time zone | yes |
| 6 | `price` | numeric | no |
| 7 | `freight_value` | numeric | no |
| 8 | `gross_line_value` | numeric | no |

### `stg.order_payments`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `order_id` | text | no |
| 2 | `payment_sequential` | integer | no |
| 3 | `payment_type` | text | no |
| 4 | `installments` | integer | no |
| 5 | `payment_value` | numeric | no |

### `stg.order_reviews`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `review_id` | text | no |
| 2 | `order_id` | text | no |
| 3 | `review_score` | integer | no |
| 4 | `comment_title` | text | yes |
| 5 | `comment_message` | text | yes |
| 6 | `created_at` | timestamp without time zone | yes |
| 7 | `answered_at` | timestamp without time zone | yes |

### `stg.orders`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `order_id` | text | no |
| 2 | `customer_id` | text | no |
| 3 | `order_status` | text | no |
| 4 | `is_realised` | boolean | no |
| 5 | `is_cancelled` | boolean | no |
| 6 | `purchase_at` | timestamp without time zone | no |
| 7 | `approved_at` | timestamp without time zone | yes |
| 8 | `delivered_carrier_at` | timestamp without time zone | yes |
| 9 | `delivered_customer_at` | timestamp without time zone | yes |
| 10 | `estimated_delivery_at` | timestamp without time zone | yes |
| 11 | `purchase_date` | date | no |
| 12 | `purchase_month` | date | no |
| 13 | `delivery_days` | integer | yes |
| 14 | `estimated_days` | integer | yes |
| 15 | `is_late_delivery` | boolean | yes |

### `stg.products`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `product_id` | text | no |
| 2 | `category_pt` | text | no |
| 3 | `category_en` | text | no |
| 4 | `is_category_unknown` | boolean | no |
| 5 | `weight_g` | integer | yes |
| 6 | `length_cm` | integer | yes |
| 7 | `height_cm` | integer | yes |
| 8 | `width_cm` | integer | yes |
| 9 | `volume_cm3` | numeric | yes |
| 10 | `photos_qty` | integer | yes |
| 11 | `name_length` | integer | yes |
| 12 | `description_length` | integer | yes |

### `stg.sellers`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `seller_id` | text | no |
| 2 | `zip_code_prefix` | text | yes |
| 3 | `city` | text | yes |
| 4 | `state` | text | yes |

---

## `warehouse`

Star schema A — Olist transactional. Facts at declared grain; conformed dimensions including a shared calendar.

| Table | Grain | Provenance | Rows (est.) |
|---|---|---|---:|
| `dim_customer` | one row per customer_unique_id (96,096) | REAL | 96,096 |
| `dim_date` | one row per calendar day, 2016-09..2021-02 | REAL | 1,639 |
| `dim_geography` | one row per zip code prefix (19,015) | REAL | 19,015 |
| `dim_order_status` | one row per order status (8) | REAL | 8 |
| `dim_payment_type` | one row per payment type (5) | REAL | 5 |
| `dim_product` | one row per product (32,951) | REAL | 32,951 |
| `dim_seller` | one row per seller (3,095) | REAL | 3,095 |
| `fact_payments` | one payment record (103,886) | REAL | 103,886 |
| `fact_reviews` | one review (98,410) | REAL | 98,410 |
| `fact_sales` | one order line (112,650) = one unit (A-06) | REAL | 112,650 |

### `warehouse.dim_customer`

*Type 1 addresses; person identity per A-05.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `customer_sk` | bigint | no |
| 2 | `customer_unique_id` | text | no |
| 3 | `zip_code_prefix` | text | yes |
| 4 | `city` | text | yes |
| 5 | `state` | text | yes |
| 6 | `geo_sk` | bigint | yes |
| 7 | `order_scoped_id_count` | integer | no |
| 8 | `provenance_tag` | text | no |
| 9 | `is_synthetic` | boolean | no |
| 10 | `load_run_id` | uuid | yes |
| 11 | `loaded_at` | timestamp with time zone | no |

### `warehouse.dim_date`

*Conformed across both stars: funnel facts reference this dimension too.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `date_key` | integer | no |
| 2 | `full_date` | date | no |
| 3 | `year` | integer | no |
| 4 | `quarter` | integer | no |
| 5 | `month` | integer | no |
| 6 | `month_name` | text | no |
| 7 | `day_of_month` | integer | no |
| 8 | `day_of_week` | integer | no |
| 9 | `day_name` | text | no |
| 10 | `iso_week` | integer | no |
| 11 | `is_weekend` | boolean | no |
| 12 | `year_month` | text | no |
| 13 | `month_start_date` | date | no |
| 14 | `provenance_tag` | text | no |
| 15 | `is_synthetic` | boolean | no |
| 16 | `load_run_id` | uuid | yes |
| 17 | `loaded_at` | timestamp with time zone | no |

### `warehouse.dim_geography`

*Mean coordinates; dispersion retained (A-09).*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `geo_sk` | bigint | no |
| 2 | `zip_code_prefix` | text | no |
| 3 | `latitude` | numeric | yes |
| 4 | `longitude` | numeric | yes |
| 5 | `city` | text | yes |
| 6 | `state` | text | yes |
| 7 | `point_count` | integer | no |
| 8 | `lat_spread` | numeric | yes |
| 9 | `is_single_observation` | boolean | no |
| 10 | `provenance_tag` | text | no |
| 11 | `is_synthetic` | boolean | no |
| 12 | `load_run_id` | uuid | yes |
| 13 | `loaded_at` | timestamp with time zone | no |

### `warehouse.dim_order_status`

*status_group drives realised/lost/in-flight filtering (A-03, A-07).*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `status_sk` | integer | no |
| 2 | `order_status` | text | no |
| 3 | `is_realised` | boolean | no |
| 4 | `is_cancelled` | boolean | no |
| 5 | `status_group` | text | no |
| 6 | `provenance_tag` | text | no |
| 7 | `is_synthetic` | boolean | no |
| 8 | `load_run_id` | uuid | yes |
| 9 | `loaded_at` | timestamp with time zone | no |

### `warehouse.dim_payment_type`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `payment_type_sk` | integer | no |
| 2 | `payment_type` | text | no |
| 3 | `provenance_tag` | text | no |
| 4 | `is_synthetic` | boolean | no |
| 5 | `load_run_id` | uuid | yes |
| 6 | `loaded_at` | timestamp with time zone | no |

### `warehouse.dim_product`

*Unknown category member used per A-10.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `product_sk` | bigint | no |
| 2 | `product_id` | text | no |
| 3 | `category_pt` | text | no |
| 4 | `category_en` | text | no |
| 5 | `category_l1` | text | no |
| 6 | `is_category_unknown` | boolean | no |
| 7 | `weight_g` | integer | yes |
| 8 | `length_cm` | integer | yes |
| 9 | `height_cm` | integer | yes |
| 10 | `width_cm` | integer | yes |
| 11 | `volume_cm3` | numeric | yes |
| 12 | `photos_qty` | integer | yes |
| 13 | `name_length` | integer | yes |
| 14 | `description_length` | integer | yes |
| 15 | `is_dimension_complete` | boolean | no |
| 16 | `provenance_tag` | text | no |
| 17 | `is_synthetic` | boolean | no |
| 18 | `load_run_id` | uuid | yes |
| 19 | `loaded_at` | timestamp with time zone | no |

### `warehouse.dim_seller`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `seller_sk` | bigint | no |
| 2 | `seller_id` | text | no |
| 3 | `zip_code_prefix` | text | yes |
| 4 | `city` | text | yes |
| 5 | `state` | text | yes |
| 6 | `geo_sk` | bigint | yes |
| 7 | `provenance_tag` | text | no |
| 8 | `is_synthetic` | boolean | no |
| 9 | `load_run_id` | uuid | yes |
| 10 | `loaded_at` | timestamp with time zone | no |

### `warehouse.fact_payments`

*Separate fact because payments are many-per-order. is_valid_installments carries A-48.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `order_id` | text | no |
| 2 | `payment_sequential` | integer | no |
| 3 | `purchase_date_key` | integer | no |
| 4 | `customer_sk` | bigint | no |
| 5 | `payment_type_sk` | integer | no |
| 6 | `payment_value` | numeric | no |
| 7 | `installments` | integer | no |
| 8 | `is_valid_installments` | boolean | no |
| 9 | `provenance_tag` | text | no |
| 10 | `is_synthetic` | boolean | no |
| 11 | `load_run_id` | uuid | yes |
| 12 | `loaded_at` | timestamp with time zone | no |

### `warehouse.fact_reviews`

*Order-level, so not in fact_sales. Latest answer per A-29.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `review_id` | text | no |
| 2 | `order_id` | text | no |
| 3 | `purchase_date_key` | integer | no |
| 4 | `review_date_key` | integer | yes |
| 5 | `customer_sk` | bigint | no |
| 6 | `review_score` | integer | no |
| 7 | `response_hours` | numeric | yes |
| 8 | `has_comment` | boolean | no |
| 9 | `provenance_tag` | text | no |
| 10 | `is_synthetic` | boolean | no |
| 11 | `load_run_id` | uuid | yes |
| 12 | `loaded_at` | timestamp with time zone | no |

### `warehouse.fact_sales`

*Revenue facts. price_index columns are PROXY (A-23).*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `order_id` | text | no |
| 2 | `order_item_id` | integer | no |
| 3 | `purchase_date_key` | integer | no |
| 4 | `delivered_date_key` | integer | yes |
| 5 | `estimated_date_key` | integer | yes |
| 6 | `customer_sk` | bigint | no |
| 7 | `product_sk` | bigint | no |
| 8 | `seller_sk` | bigint | no |
| 9 | `status_sk` | integer | no |
| 10 | `item_qty` | integer | no |
| 11 | `price` | numeric | no |
| 12 | `freight_value` | numeric | no |
| 13 | `gross_line_value` | numeric | no |
| 14 | `delivery_days` | integer | yes |
| 15 | `estimated_days` | integer | yes |
| 16 | `is_late_delivery` | boolean | yes |
| 17 | `price_index` | numeric | yes |
| 18 | `is_price_index_fallback` | boolean | yes |
| 19 | `provenance_tag` | text | no |
| 20 | `is_synthetic` | boolean | no |
| 21 | `load_run_id` | uuid | yes |
| 22 | `loaded_at` | timestamp with time zone | no |

---

## `funnel`

Star schema B — REES46 behavioural. Separate retailer, separate period, separate date dimension. Never joined to `warehouse`.

| Table | Grain | Provenance | Rows (est.) |
|---|---|---|---:|
| `dim_product` | one row per REES46 product observed in events | REAL | 53,452 |
| `fact_funnel_events` | one deduplicated event (884,312) | REAL | 884,312 |
| `fact_funnel_sessions` | one session (488,360) | REAL | 490,398 |

### `funnel.dim_product`

*Attributes from the latest event; separate id space from warehouse (ADR-0001).*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `product_sk` | bigint | no |
| 2 | `product_id` | text | no |
| 3 | `category_id` | text | yes |
| 4 | `category_code` | text | yes |
| 5 | `category_l1` | text | yes |
| 6 | `brand` | text | yes |
| 7 | `is_category_unknown` | boolean | no |
| 8 | `provenance_tag` | text | no |
| 9 | `is_synthetic` | boolean | no |
| 10 | `load_run_id` | uuid | yes |
| 11 | `loaded_at` | timestamp with time zone | no |

### `funnel.fact_funnel_events`

*Behavioural only: no revenue or order value (A-20).*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `event_sk` | bigint | no |
| 2 | `event_ts` | timestamp without time zone | no |
| 3 | `event_date_key` | integer | no |
| 4 | `event_hour` | integer | no |
| 5 | `event_type` | text | no |
| 6 | `product_id` | text | yes |
| 7 | `product_sk` | bigint | yes |
| 8 | `user_id` | text | no |
| 9 | `user_session` | text | no |
| 10 | `price` | numeric | yes |
| 11 | `provenance_tag` | text | no |
| 12 | `is_synthetic` | boolean | no |
| 13 | `load_run_id` | uuid | yes |
| 14 | `loaded_at` | timestamp with time zone | no |

### `funnel.fact_funnel_sessions`

*Three stages, no removal events (F3).*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `user_session` | text | no |
| 2 | `session_date_key` | integer | no |
| 3 | `first_event_at` | timestamp without time zone | no |
| 4 | `last_event_at` | timestamp without time zone | no |
| 5 | `event_count` | integer | no |
| 6 | `view_count` | integer | no |
| 7 | `cart_count` | integer | no |
| 8 | `purchase_count` | integer | no |
| 9 | `has_view` | boolean | no |
| 10 | `has_cart` | boolean | no |
| 11 | `has_purchase` | boolean | no |
| 12 | `stage_reached` | smallint | no |
| 13 | `max_price` | numeric | yes |
| 14 | `provenance_tag` | text | no |
| 15 | `is_synthetic` | boolean | no |
| 16 | `load_run_id` | uuid | yes |
| 17 | `loaded_at` | timestamp with time zone | no |

---

## `ext`

Synthetic extension, badged. Every row carries `is_synthetic = true`; nothing here is an observation.

| Table | Grain | Provenance | Rows (est.) |
|---|---|---|---:|
| `discount_register` | one row per order line (112,650) | MODELLED | 112,650 |
| `product_cost` | one row per (category_pt, scenario) | MODELLED | 222 |

### `ext.discount_register`

*A-22 deterministic md5 draw; proves band methodology only.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `order_id` | text | no |
| 2 | `order_item_id` | integer | no |
| 3 | `discount_pct` | numeric | no |
| 4 | `band` | text | no |
| 5 | `scenario` | text | no |
| 6 | `assumption_source` | text | no |
| 7 | `is_synthetic` | boolean | no |

### `ext.product_cost`

*A-21 anchor band, category-invariant: no category ranking is manufactured.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `category_pt` | text | no |
| 2 | `scenario` | text | no |
| 3 | `cost_ratio` | numeric | no |
| 4 | `assumption_source` | text | no |
| 5 | `assumption_version` | text | no |
| 6 | `is_synthetic` | boolean | no |

---

## `mart`

The only contract BI sees: revenue, profitability, discount, cohorts, retention, RFM, funnel, reconciliation.

| Table | Grain | Provenance | Rows (est.) |
|---|---|---|---:|
| `bi_reconciliation` | one row per semantic-layer measure | REAL | 16 |
| `cohort_retention` | cohort month x month index 0..12 | PROXY | 260 |
| `cohort_summary` | one row per acquisition-proxy cohort month | PROXY | 20 |
| `customer_monthly` | one row per month in the window | REAL | 20 |
| `customer_rfm` | one row per customer_unique_id with >=1 delivered order in the window | REAL | 93,104 |
| `customer_summary` | one row (the snapshot) | REAL | 1 |
| `discount_band_summary` | one row per modelled discount band | MODELLED | 5 |
| `event_type_daily` | one day x event type | REAL | 474 |
| `funnel_category` | one category x the sessions that touched it (A-55) | REAL | 108 |
| `funnel_daily` | one calendar day of the REES46 window | REAL | 158 |
| `funnel_price_band` | one relative price quintile (A-57) | PROXY | 5 |
| `funnel_session_depth` | one session-depth bucket | REAL | 6 |
| `funnel_stage_summary` | one observable funnel stage (3) | REAL | 3 |
| `funnel_summary` | one row (the funnel scorecard) | REAL | 1 |
| `funnel_user_type` | one of two user types | PROXY | 2 |
| `insight_claim` | one row per published claim | REAL | 25 |
| `installment_mix` | one row per installment band | REAL | 6 |
| `margin_sensitivity` | one row per category | MODELLED | 74 |
| `order_status_summary` | one row per order status | REAL | 6 |
| `profitability_category` | one row per (category, COGS scenario) | MODELLED | 222 |
| `revenue_by_category` | one row per product category | REAL | 74 |
| `revenue_by_state` | one row per customer state | REAL | 27 |
| `revenue_monthly` | one row per calendar month in the analysis window | REAL | 20 |
| `rfm_segment_m_band` | one row per (segment, monetary band) | REAL | 31 |
| `rfm_segment_summary` | one row per documented segment (10) | REAL | 10 |
| `seller_performance` | one row per seller | REAL | 2,945 |

### `mart.bi_reconciliation`

*Phase 8 gate: baseline vs recomputed value, zero variance required. DAX text carried per row (A-60).*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `check_key` | text | no |
| 2 | `page` | smallint | no |
| 3 | `pillar` | text | no |
| 4 | `measure_name` | text | no |
| 5 | `dax_expression` | text | no |
| 6 | `sql_definition` | text | no |
| 7 | `path` | text | no |
| 8 | `baseline_source` | text | no |
| 9 | `baseline_value` | numeric | no |
| 10 | `semantic_value` | numeric | no |
| 11 | `variance` | numeric | no |
| 12 | `tolerance` | numeric | no |
| 13 | `status` | text | no |
| 14 | `provenance_tag` | text | no |
| 15 | `is_synthetic` | boolean | no |
| 16 | `load_run_id` | uuid | yes |
| 17 | `loaded_at` | timestamp with time zone | no |

### `mart.cohort_retention`

*Acquisition = first delivered order month (DR-08). Fixed month-0 denominator (A-17); immature cells NULL (A-16); <30 cohorts flagged (A-15).*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `cohort_month` | date | no |
| 2 | `month_index` | integer | no |
| 3 | `activity_month` | date | no |
| 4 | `cohort_size` | integer | no |
| 5 | `retained_customers` | integer | yes |
| 6 | `retention_rate_pct` | numeric | yes |
| 7 | `is_mature` | boolean | no |
| 8 | `is_below_min_size` | boolean | no |
| 9 | `provenance_tag` | text | no |
| 10 | `is_synthetic` | boolean | no |
| 11 | `load_run_id` | uuid | yes |
| 12 | `loaded_at` | timestamp with time zone | no |

### `mart.cohort_summary`

*Cohort size, revenue and m1/m3/m6/m12 milestones, NULL where immature.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `cohort_month` | date | no |
| 2 | `cohort_size` | integer | no |
| 3 | `is_below_min_size` | boolean | no |
| 4 | `net_revenue` | numeric | no |
| 5 | `revenue_share_pct` | numeric | no |
| 6 | `repeat_rate_pct` | numeric | yes |
| 7 | `retention_m1_pct` | numeric | yes |
| 8 | `retention_m3_pct` | numeric | yes |
| 9 | `retention_m6_pct` | numeric | yes |
| 10 | `retention_m12_pct` | numeric | yes |
| 11 | `provenance_tag` | text | no |
| 12 | `is_synthetic` | boolean | no |
| 13 | `load_run_id` | uuid | yes |
| 14 | `loaded_at` | timestamp with time zone | no |

### `mart.customer_monthly`

*KPI-C-01/C-02. New = first purchase month, decided over the whole window.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `month_date` | date | no |
| 2 | `month_label` | text | no |
| 3 | `active_customers` | integer | no |
| 4 | `new_customers` | integer | no |
| 5 | `returning_customers` | integer | no |
| 6 | `net_revenue` | numeric | no |
| 7 | `new_customer_revenue` | numeric | no |
| 8 | `returning_customer_revenue` | numeric | no |
| 9 | `new_customer_revenue_share_pct` | numeric | yes |
| 10 | `provenance_tag` | text | no |
| 11 | `is_synthetic` | boolean | no |
| 12 | `load_run_id` | uuid | yes |
| 13 | `loaded_at` | timestamp with time zone | no |

### `mart.customer_rfm`

*KPI-C-10..C-14. NTILE(5) with customer_unique_id as documented tie-break (A-13); segment map from (R,F) only (A-14).*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `customer_unique_id` | text | no |
| 2 | `state` | text | yes |
| 3 | `acquisition_month` | date | no |
| 4 | `first_order_date` | date | no |
| 5 | `last_order_date` | date | no |
| 6 | `recency_days` | integer | no |
| 7 | `frequency` | integer | no |
| 8 | `monetary_item_value` | numeric | no |
| 9 | `net_revenue` | numeric | no |
| 10 | `avg_order_value` | numeric | yes |
| 11 | `r_score` | smallint | no |
| 12 | `f_score` | smallint | no |
| 13 | `m_score` | smallint | no |
| 14 | `r_band` | text | no |
| 15 | `f_band` | text | no |
| 16 | `rfm_cell` | text | no |
| 17 | `segment` | text | no |
| 18 | `is_repeat` | boolean | no |
| 19 | `provenance_tag` | text | no |
| 20 | `is_synthetic` | boolean | no |
| 21 | `load_run_id` | uuid | yes |
| 22 | `loaded_at` | timestamp with time zone | no |

### `mart.customer_summary`

*KPI-C-03..C-06, C-09 plus the A-13 F=1 measurement and the A-15 threshold applied.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `snapshot_date` | date | no |
| 2 | `window_start` | date | no |
| 3 | `window_end` | date | no |
| 4 | `customer_count` | integer | no |
| 5 | `order_count` | integer | no |
| 6 | `net_revenue` | numeric | no |
| 7 | `orders_per_customer` | numeric | yes |
| 8 | `repeat_rate_pct` | numeric | yes |
| 9 | `second_order_90d_pct` | numeric | yes |
| 10 | `second_order_eligible_customers` | integer | no |
| 11 | `median_interpurchase_days` | numeric | yes |
| 12 | `lapse_rate_pct` | numeric | yes |
| 13 | `mean_recency_days` | numeric | yes |
| 14 | `f1_share_pct` | numeric | yes |
| 15 | `min_cohort_size_threshold` | integer | no |
| 16 | `provenance_tag` | text | no |
| 17 | `is_synthetic` | boolean | no |
| 18 | `load_run_id` | uuid | yes |
| 19 | `loaded_at` | timestamp with time zone | no |

### `mart.discount_band_summary`

*KPI-D-03..D-06 with the A-24 mix-shift check. Revenue is real, the band is not.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `band` | text | no |
| 2 | `order_count` | integer | no |
| 3 | `line_count` | integer | no |
| 4 | `order_share_pct` | numeric | no |
| 5 | `item_revenue` | numeric | no |
| 6 | `revenue_share_pct` | numeric | no |
| 7 | `aov` | numeric | yes |
| 8 | `modelled_margin_pct` | numeric | yes |
| 9 | `mix_shift_check` | numeric | no |
| 10 | `mix_shift_flag` | boolean | no |
| 11 | `provenance_tag` | text | no |
| 12 | `is_synthetic` | boolean | no |
| 13 | `load_run_id` | uuid | yes |
| 14 | `loaded_at` | timestamp with time zone | no |

### `mart.event_type_daily`

*Event mix for BQ-F-08 support. event_count additive; sessions/users are distinct counts.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `date_key` | integer | no |
| 2 | `full_date` | date | no |
| 3 | `event_type` | text | no |
| 4 | `event_count` | bigint | no |
| 5 | `sessions` | bigint | no |
| 6 | `users` | bigint | no |
| 7 | `share_of_day_pct` | numeric | no |
| 8 | `provenance_tag` | text | no |
| 9 | `is_synthetic` | boolean | no |
| 10 | `load_run_id` | uuid | yes |
| 11 | `loaded_at` | timestamp with time zone | no |

### `mart.funnel_category`

*Session-category pairs: non-additive across categories by construction, and asserted to be.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `category_code` | text | no |
| 2 | `is_category_unknown` | boolean | no |
| 3 | `sessions_touching` | bigint | no |
| 4 | `view_sessions` | bigint | no |
| 5 | `cart_sessions` | bigint | no |
| 6 | `purchase_sessions` | bigint | no |
| 7 | `view_to_cart_pct` | numeric | yes |
| 8 | `cart_to_purchase_pct` | numeric | yes |
| 9 | `end_to_end_pct` | numeric | yes |
| 10 | `provenance_tag` | text | no |
| 11 | `is_synthetic` | boolean | no |
| 12 | `load_run_id` | uuid | yes |
| 13 | `loaded_at` | timestamp with time zone | no |

### `mart.funnel_daily`

*Daily decomposition of F-01/F-03/F-04/F-06; is_edge_day marks the two partial days.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `date_key` | integer | no |
| 2 | `full_date` | date | no |
| 3 | `sessions` | bigint | no |
| 4 | `view_sessions` | bigint | no |
| 5 | `cart_sessions` | bigint | no |
| 6 | `purchase_sessions` | bigint | no |
| 7 | `session_conversion_pct` | numeric | no |
| 8 | `event_count` | bigint | no |
| 9 | `view_events` | bigint | no |
| 10 | `cart_events` | bigint | no |
| 11 | `purchase_events` | bigint | no |
| 12 | `is_edge_day` | boolean | no |
| 13 | `provenance_tag` | text | no |
| 14 | `is_synthetic` | boolean | no |
| 15 | `load_run_id` | uuid | yes |
| 16 | `loaded_at` | timestamp with time zone | no |

### `mart.funnel_price_band`

*Quintiles of session max unit price in an undocumented currency (A-46): relative comparison only.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `band_order` | smallint | no |
| 2 | `band_label` | text | no |
| 3 | `price_min` | numeric | no |
| 4 | `price_max` | numeric | no |
| 5 | `sessions` | bigint | no |
| 6 | `cart_sessions` | bigint | no |
| 7 | `purchase_sessions` | bigint | no |
| 8 | `cart_rate_pct` | numeric | no |
| 9 | `purchase_rate_pct` | numeric | no |
| 10 | `provenance_tag` | text | no |
| 11 | `is_synthetic` | boolean | no |
| 12 | `load_run_id` | uuid | yes |
| 13 | `loaded_at` | timestamp with time zone | no |

### `mart.funnel_session_depth`

*Depth buckets partition all sessions exactly once.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `depth_bucket` | text | no |
| 2 | `bucket_order` | smallint | no |
| 3 | `sessions` | bigint | no |
| 4 | `sessions_share_pct` | numeric | no |
| 5 | `cart_sessions` | bigint | no |
| 6 | `purchase_sessions` | bigint | no |
| 7 | `purchase_rate_pct` | numeric | no |
| 8 | `provenance_tag` | text | no |
| 9 | `is_synthetic` | boolean | no |
| 10 | `load_run_id` | uuid | yes |
| 11 | `loaded_at` | timestamp with time zone | no |

### `mart.funnel_stage_summary`

*Session counts from independent has_* flags. Monotonicity asserted (A-52), not CHECKed.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `stage_order` | smallint | no |
| 2 | `stage_key` | text | no |
| 3 | `stage_label` | text | no |
| 4 | `stage_definition` | text | no |
| 5 | `session_count` | bigint | no |
| 6 | `sessions_share_pct` | numeric | no |
| 7 | `stage_conversion_pct` | numeric | yes |
| 8 | `drop_off_sessions` | bigint | yes |
| 9 | `provenance_tag` | text | no |
| 10 | `is_synthetic` | boolean | no |
| 11 | `load_run_id` | uuid | yes |
| 12 | `loaded_at` | timestamp with time zone | no |

### `mart.funnel_summary`

*KPI-F-01..F-08 on REES46. KPI-F-05 and KPI-F-09 are named as BLOCKED (no checkout, no removal events), never zero.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `summary_id` | smallint | no |
| 2 | `observation_start` | date | no |
| 3 | `observation_end` | date | no |
| 4 | `session_count` | bigint | no |
| 5 | `identified_user_count` | bigint | no |
| 6 | `purchase_user_count` | bigint | no |
| 7 | `view_sessions` | bigint | no |
| 8 | `cart_sessions` | bigint | no |
| 9 | `purchase_sessions` | bigint | no |
| 10 | `sessions_without_view` | bigint | no |
| 11 | `sessions_with_multiple_users` | bigint | no |
| 12 | `view_rate_pct` | numeric | no |
| 13 | `add_to_cart_pct` | numeric | no |
| 14 | `cart_to_purchase_pct` | numeric | no |
| 15 | `session_conversion_pct` | numeric | no |
| 16 | `user_conversion_pct` | numeric | no |
| 17 | `events_per_session` | numeric | no |
| 18 | `stage_count` | smallint | no |
| 19 | `blocked_kpis` | text | no |
| 20 | `provenance_tag` | text | no |
| 21 | `is_synthetic` | boolean | no |
| 22 | `load_run_id` | uuid | yes |
| 23 | `loaded_at` | timestamp with time zone | no |

### `mart.funnel_user_type`

*'Prior purchase' means earlier in the same five-month file (A-56), not a true prior-period customer.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `user_type` | text | no |
| 2 | `user_type_label` | text | no |
| 3 | `sessions` | bigint | no |
| 4 | `session_share_pct` | numeric | no |
| 5 | `users` | bigint | no |
| 6 | `cart_sessions` | bigint | no |
| 7 | `purchase_sessions` | bigint | no |
| 8 | `session_conversion_pct` | numeric | no |
| 9 | `provenance_tag` | text | no |
| 10 | `is_synthetic` | boolean | no |
| 11 | `load_run_id` | uuid | yes |
| 12 | `loaded_at` | timestamp with time zone | no |

### `mart.insight_claim`

*Phase 9 gate: value re-executed from source_sql; report sentences carry claim ids (A-61).*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `claim_id` | text | no |
| 2 | `finding_id` | text | no |
| 3 | `section` | text | no |
| 4 | `statement` | text | no |
| 5 | `value` | numeric | no |
| 6 | `unit` | text | no |
| 7 | `kpi_id` | text | yes |
| 8 | `provenance` | text | no |
| 9 | `source_object` | text | no |
| 10 | `source_sql` | text | no |
| 11 | `source_file` | text | no |
| 12 | `verified_value` | numeric | yes |
| 13 | `variance` | numeric | yes |
| 14 | `status` | text | yes |
| 15 | `load_run_id` | uuid | yes |
| 16 | `loaded_at` | timestamp with time zone | no |

### `mart.installment_mix`

*KPI-D-07, the only real discount/financing lever. Association only (A-25).*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `installment_band` | text | no |
| 2 | `order_count` | integer | no |
| 3 | `order_share_pct` | numeric | no |
| 4 | `net_revenue` | numeric | no |
| 5 | `revenue_share_pct` | numeric | no |
| 6 | `aov` | numeric | yes |
| 7 | `provenance_tag` | text | no |
| 8 | `is_synthetic` | boolean | no |
| 9 | `load_run_id` | uuid | yes |
| 10 | `loaded_at` | timestamp with time zone | no |

### `mart.margin_sensitivity`

*KPI-P-04 range across scenarios, never a point estimate.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `category_en` | text | no |
| 2 | `item_revenue` | numeric | no |
| 3 | `margin_pct_low` | numeric | no |
| 4 | `margin_pct_central` | numeric | no |
| 5 | `margin_pct_high` | numeric | no |
| 6 | `margin_spread_pct` | numeric | no |
| 7 | `is_rank_stable` | boolean | no |
| 8 | `provenance_tag` | text | no |
| 9 | `is_synthetic` | boolean | no |
| 10 | `load_run_id` | uuid | yes |
| 11 | `loaded_at` | timestamp with time zone | no |

### `mart.order_status_summary`

*KPI-R-05/R-06. The leak is sized here and never netted into KPI-R-04.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `order_status` | text | no |
| 2 | `status_group` | text | no |
| 3 | `is_realised` | boolean | no |
| 4 | `is_leak` | boolean | no |
| 5 | `order_count` | integer | no |
| 6 | `line_count` | integer | no |
| 7 | `order_value` | numeric | no |
| 8 | `value_share_pct` | numeric | no |
| 9 | `order_share_pct` | numeric | no |
| 10 | `provenance_tag` | text | no |
| 11 | `is_synthetic` | boolean | no |
| 12 | `load_run_id` | uuid | yes |
| 13 | `loaded_at` | timestamp with time zone | no |

### `mart.profitability_category`

*KPI-P-01..P-03 on item-sales basis. Cost is invented by A-21; every row badged.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `category_en` | text | no |
| 2 | `scenario` | text | no |
| 3 | `cost_ratio` | numeric | no |
| 4 | `item_revenue` | numeric | no |
| 5 | `modelled_cogs` | numeric | no |
| 6 | `modelled_gross_profit` | numeric | no |
| 7 | `margin_pct` | numeric | no |
| 8 | `assumption_version` | text | no |
| 9 | `provenance_tag` | text | no |
| 10 | `is_synthetic` | boolean | no |
| 11 | `load_run_id` | uuid | yes |
| 12 | `loaded_at` | timestamp with time zone | no |

### `mart.revenue_by_category`

*KPI-R-11 concentration; avg_price_index is PROXY (A-23) and its fallback share is carried.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `category_en` | text | no |
| 2 | `line_count` | integer | no |
| 3 | `order_count` | integer | no |
| 4 | `item_revenue` | numeric | no |
| 5 | `freight_revenue` | numeric | no |
| 6 | `net_revenue` | numeric | no |
| 7 | `revenue_rank` | integer | no |
| 8 | `n_categories` | integer | no |
| 9 | `revenue_share_pct` | numeric | no |
| 10 | `cumulative_item_revenue` | numeric | no |
| 11 | `cumulative_share_pct` | numeric | no |
| 12 | `is_top20pct` | boolean | no |
| 13 | `avg_line_value` | numeric | yes |
| 14 | `freight_intensity_pct` | numeric | yes |
| 15 | `avg_price_index` | numeric | yes |
| 16 | `price_index_fallback_pct` | numeric | yes |
| 17 | `provenance_tag` | text | no |
| 18 | `is_synthetic` | boolean | no |
| 19 | `load_run_id` | uuid | yes |
| 20 | `loaded_at` | timestamp with time zone | no |

### `mart.revenue_by_state`

*Revenue, freight intensity and delivery quality by region.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `state` | text | no |
| 2 | `order_count` | integer | no |
| 3 | `customer_count` | integer | no |
| 4 | `item_revenue` | numeric | no |
| 5 | `freight_revenue` | numeric | no |
| 6 | `net_revenue` | numeric | no |
| 7 | `aov` | numeric | yes |
| 8 | `revenue_rank` | integer | no |
| 9 | `revenue_share_pct` | numeric | no |
| 10 | `freight_intensity_pct` | numeric | yes |
| 11 | `avg_delivery_days` | numeric | yes |
| 12 | `late_delivery_pct` | numeric | yes |
| 13 | `provenance_tag` | text | no |
| 14 | `is_synthetic` | boolean | no |
| 15 | `load_run_id` | uuid | yes |
| 16 | `loaded_at` | timestamp with time zone | no |

### `mart.revenue_monthly`

*KPI-R-01/02/04/07/08/09/10/12/13/14. MoM/YoY/MA3 follow the documented NULL rules.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `month_date` | date | no |
| 2 | `month_label` | text | no |
| 3 | `order_count` | integer | no |
| 4 | `gross_item_revenue` | numeric | no |
| 5 | `freight_revenue` | numeric | no |
| 6 | `net_revenue` | numeric | no |
| 7 | `aov` | numeric | yes |
| 8 | `active_customers` | integer | no |
| 9 | `revenue_per_active_customer` | numeric | yes |
| 10 | `mom_pct` | numeric | yes |
| 11 | `yoy_pct` | numeric | yes |
| 12 | `revenue_ma3` | numeric | yes |
| 13 | `is_window_complete` | boolean | no |
| 14 | `provenance_tag` | text | no |
| 15 | `is_synthetic` | boolean | no |
| 16 | `load_run_id` | uuid | yes |
| 17 | `loaded_at` | timestamp with time zone | no |

### `mart.rfm_segment_m_band`

*Monetary reported within segments so the 10 labels stay auditable (A-14).*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `segment` | text | no |
| 2 | `m_band` | text | no |
| 3 | `customer_count` | integer | no |
| 4 | `net_revenue` | numeric | no |
| 5 | `revenue_share_pct` | numeric | no |
| 6 | `provenance_tag` | text | no |
| 7 | `is_synthetic` | boolean | no |
| 8 | `load_run_id` | uuid | yes |
| 9 | `loaded_at` | timestamp with time zone | no |

### `mart.rfm_segment_summary`

*KPI-C-14/C-15. Segment revenue reconciles to KPI-R-04.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `segment` | text | no |
| 2 | `customer_count` | integer | no |
| 3 | `customer_share_pct` | numeric | no |
| 4 | `order_count` | integer | no |
| 5 | `net_revenue` | numeric | no |
| 6 | `revenue_share_pct` | numeric | no |
| 7 | `avg_recency_days` | numeric | yes |
| 8 | `avg_frequency` | numeric | yes |
| 9 | `avg_monetary` | numeric | yes |
| 10 | `provenance_tag` | text | no |
| 11 | `is_synthetic` | boolean | no |
| 12 | `load_run_id` | uuid | yes |
| 13 | `loaded_at` | timestamp with time zone | no |

### `mart.seller_performance`

*Revenue rank plus delivery and review quality; reviews collapsed to order grain first.*

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `seller_id` | text | no |
| 2 | `state` | text | yes |
| 3 | `line_count` | integer | no |
| 4 | `order_count` | integer | no |
| 5 | `item_revenue` | numeric | no |
| 6 | `net_revenue` | numeric | no |
| 7 | `revenue_rank` | integer | no |
| 8 | `revenue_share_pct` | numeric | no |
| 9 | `avg_line_value` | numeric | yes |
| 10 | `avg_delivery_days` | numeric | yes |
| 11 | `late_delivery_pct` | numeric | yes |
| 12 | `avg_review_score` | numeric | yes |
| 13 | `review_count` | integer | yes |
| 14 | `provenance_tag` | text | no |
| 15 | `is_synthetic` | boolean | no |
| 16 | `load_run_id` | uuid | yes |
| 17 | `loaded_at` | timestamp with time zone | no |

---

## `qa`

Assertion results. Every gate in the stack writes here, so a regression has a timestamp.

| Table | Grain | Provenance | Rows (est.) |
|---|---|---|---:|
| `check_results` | — | — | 566 |
| `rejected_rows` | — | — | 810 |

### `qa.check_results`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `check_id` | text | no |
| 2 | `table_name` | text | no |
| 3 | `rule_type` | text | no |
| 4 | `severity` | text | no |
| 5 | `expected` | text | yes |
| 6 | `actual` | text | yes |
| 7 | `status` | text | no |
| 8 | `run_id` | uuid | yes |
| 9 | `run_ts` | timestamp with time zone | no |

### `qa.rejected_rows`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `id` | bigint | no |
| 2 | `source_table` | text | no |
| 3 | `source_file` | text | yes |
| 4 | `reason` | text | no |
| 5 | `row_data` | jsonb | yes |
| 6 | `run_id` | uuid | yes |
| 7 | `rejected_at` | timestamp with time zone | no |

---

## `meta`

Governance: pipeline runs, table catalogue, analysis parameters.

| Table | Grain | Provenance | Rows (est.) |
|---|---|---|---:|
| `parameters` | — | — | 4 |
| `pipeline_runs` | — | — | 65 |
| `table_catalogue` | — | — | 51 |

### `meta.parameters`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `param_key` | text | no |
| 2 | `param_value` | text | no |
| 3 | `description` | text | no |
| 4 | `updated_at` | timestamp with time zone | no |

### `meta.pipeline_runs`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `run_id` | uuid | no |
| 2 | `stage` | text | no |
| 3 | `status` | text | no |
| 4 | `started_at` | timestamp with time zone | no |
| 5 | `finished_at` | timestamp with time zone | yes |
| 6 | `rows_affected` | bigint | yes |
| 7 | `source_file` | text | yes |
| 8 | `message` | text | yes |

### `meta.table_catalogue`

| # | Column | Type | Null |
|---:|---|---|---|
| 1 | `schema_name` | text | no |
| 2 | `table_name` | text | no |
| 3 | `data_layer` | text | no |
| 4 | `provenance_tag` | text | no |
| 5 | `grain_description` | text | yes |
| 6 | `source_file` | text | yes |
| 7 | `built_by` | text | yes |
| 8 | `built_at` | timestamp with time zone | no |
| 9 | `note` | text | yes |

---

## Tables not registered in `meta.table_catalogue`

These exist in the database but carry no grain/provenance declaration. They are listed here deliberately rather than hidden:

- `meta.parameters`
- `meta.pipeline_runs`
- `meta.table_catalogue`
- `qa.check_results`
- `qa.rejected_rows`
- `stg.category_translation`
- `stg.customers`
- `stg.events`
- `stg.geolocation_centroid`
- `stg.order_item_price_index`
- `stg.order_items`
- `stg.order_payments`
- `stg.order_reviews`
- `stg.orders`
- `stg.products`
- `stg.sellers`

