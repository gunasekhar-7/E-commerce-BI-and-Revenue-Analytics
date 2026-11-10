# Data Requirements & Field-Level Contract

| Field | Value |
|---|---|
| Document | `docs/04_data_requirements.md` |
| Version | 1.0 (Phase 1 deliverable) |
| Date | 2026-11-09 |
| Related | `02_kpi_dictionary.md`, `03_assumptions_log.md`, `06_feasibility_lock.md` (Phase 2 output) |

**Purpose.** Convert the KPI dictionary into a testable contract: which columns must exist, in which table, for which metric — and what happens when a column does not exist. Phase 2 verifies this contract empirically and produces `docs/06_feasibility_lock.md` from it. This document makes Phase 2 a verification exercise rather than a guess.

---

## 1. Source inventory

Row counts, column counts and date ranges below are **measured values** from the loaded files
(Phase 2). Two entries were corrected after measurement: the reviews record count, and the REES46
period. Where a publisher's description disagreed with the file, the file is authoritative.

| Source | Table (file) | Expected rows | Expected cols | Period / notes |
|---|---|---|---|---|
| OL | `olist_orders_dataset` | 99,441 | 8 | Purchases 2016-09-04 → 2018-10-17 |
| OL | `olist_order_items_dataset` | 112,650 | 7 | One row per order line |
| OL | `olist_order_payments_dataset` | 103,886 | 5 | Multiple payments per order possible |
| OL | `olist_order_reviews_dataset` | **99,224** | 7 | 104,720 physical lines: comments contain quoted newlines (A-47). 814 duplicate `review_id`s; 547 orders with >1 review |
| OL | `olist_customers_dataset` | 99,441 | 5 | 96,096 unique `customer_unique_id` expected |
| OL | `olist_products_dataset` | 32,951 | 9 | Category may be null |
| OL | `olist_sellers_dataset` | 3,095 | 4 | — |
| OL | `olist_geolocation_dataset` | 1,000,163 | 5 | Many rows per zip prefix expected |
| OL | `product_category_name_translation` | 71 | 2 | PT → EN category names |
| RE | `electronics-events.csv.gz` | 885,129 | 9 | **Measured 2020-09-24 → 2021-02-28 (UTC).** Publisher describes Oct 2019–Feb 2020; the file disagrees and the file wins (A-44). 490,398 sessions, 407,283 users |

**Licence / attribution obligation.** Both datasets require attribution and citation in `README.md` and `data/README.md`. Olist: Kaggle, "Brazilian E-Commerce Public Dataset by Olist". REES46: Kaggle / Open CDP, "eCommerce behavior data from multi category store", CC BY 4.0.

---

## 2. Olist — required fields by table

Every column listed is required. Columns not listed are optional (profiled but not load-bearing).

### 2.1 `orders` (8/8 required)

| Field | Type expected | Used by | Criticality |
|---|---|---|---|
| `order_id` | text | All order-level metrics, every join | **Blocking** |
| `customer_id` | text | Join to customers | **Blocking** |
| `order_status` | text | A-03 realised basis, R-04/R-05/R-06 | **Blocking** |
| `order_purchase_timestamp` | timestamp | All time series, cohorts, RFM, intervals | **Blocking** |
| `order_approved_at` | timestamp | Payment-approval timing (context only) | Optional |
| `order_delivered_carrier_date` | timestamp | Fulfilment timing | Optional |
| `order_delivered_customer_date` | timestamp | Delivery duration, late-delivery flag | High |
| `order_estimated_delivery_date` | timestamp | Late-delivery vs promise | High |

### 2.2 `order_items` (7/7 required)

| Field | Type | Used by | Criticality |
|---|---|---|---|
| `order_id` | text | Grain key | **Blocking** |
| `order_item_id` | int | Grain key (line sequence) | **Blocking** |
| `product_id` | text | Category, price index, dim_product | **Blocking** |
| `seller_id` | text | Seller concentration (BQ-R-08) | High |
| `shipping_limit_date` | timestamp | Seller fulfilment SLA | Optional |
| `price` | numeric | R-01, P-01, C-12, D-01 | **Blocking** |
| `freight_value` | numeric | R-02, R-03, BQ-R-06 | High |

### 2.3 `order_payments` (5/5 required)

| Field | Type | Used by | Criticality |
|---|---|---|---|
| `order_id` | text | Join | **Blocking** |
| `payment_sequential` | int | Grain key | High |
| `payment_type` | text | `dim_payment_type`, BQ-R-11 | High |
| `payment_installments` | int | D-07, BQ-R-11, BQ-D-04 | High |
| `payment_value` | numeric | Reconciliation (A-08), R-05 context | High |

### 2.4 `customers` (5/5 required)

| Field | Type | Used by | Criticality |
|---|---|---|---|
| `customer_id` | text | Join to orders | **Blocking** |
| `customer_unique_id` | text | Identity (A-05), all customer metrics | **Blocking** |
| `customer_zip_code_prefix` | text | `dim_geography` | High |
| `customer_city` | text | Geography | High |
| `customer_state` | text | Region rollups, BQ-R-04 | **Blocking** |

### 2.5 `products` (9/9 required)

| Field | Type | Used by | Criticality |
|---|---|---|---|
| `product_id` | text | `dim_product` | **Blocking** |
| `product_category_name` | text | R-11, P-02, category analysis | **Blocking** (nullable → `'unknown'`, A-10) |
| `product_name_lenght` | int | Attribute profiling only | Optional |
| `product_description_lenght` | int | Attribute profiling only | Optional |
| `product_photos_qty` | int | Attribute profiling only | Optional |
| `product_weight_g` | numeric | Freight context analysis | Optional |
| `product_length_cm` / `product_height_cm` / `product_width_cm` | numeric | Volume derivation | Optional |

### 2.6 `sellers` (4/4 required)

`seller_id`, `seller_zip_code_prefix`, `seller_city`, `seller_state` — join, `dim_seller`, seller concentration.

### 2.7 `geolocation` (5/5 required)

`geolocation_zip_code_prefix`, `geolocation_lat`, `geolocation_lng`, `geolocation_city`, `geolocation_state` — centroid derivation (A-09), map visuals.

### 2.8 `order_reviews` (7/7 required)

`review_id`, `order_id`, `review_score`, `review_comment_title`, `review_comment_message`, `review_creation_date`, `review_answer_timestamp` — `fact_orders.review_score` (order grain only), BQ-R-13, duplicate resolution (A-29).

### 2.9 `product_category_name_translation` (2/2 required)

`product_category_name`, `product_category_name_english` — English category labels for all category-facing visuals and reports.

---

## 3. REES46 — required fields (9/9 required)

| Field | Type | Used by | Criticality |
|---|---|---|---|
| `event_time` | timestamp (with ` UTC` suffix) | All funnel metrics, session boundaries | **Blocking** |
| `event_type` | text (`view`, `cart`, `remove_from_cart`, `purchase`) | Stage definitions F-03..F-09 | **Blocking** |
| `product_id` | bigint | `dim_funnel_product`, category rollups | High |
| `category_id` | bigint | Category rollups | High |
| `category_code` | text (nullable, hierarchical) | `category_l1` derivation, category analysis | High (nullable → `'unknown'`) |
| `brand` | text (nullable) | Brand-level conversion | Optional |
| `price` | numeric | Price-band analysis (F-06) | High |
| `user_id` | bigint | F-02, F-07, identity | **Blocking** |
| `user_session` | text | F-01, sessionisation (A-19) | **Blocking** |

**Absent from REES46 and therefore out of reach:** order value, quantity, currency, shipping, geography, customer profile, signup date, discount, checkout event, cost.

---

## 4. KPI → field dependency matrix

Grouped where the field set is identical, to keep the contract auditable rather than repetitive.

| KPI(s) | Requires (table.field) | Source | If missing |
|---|---|---|---|
| KPI-R-01 | `order_items.price`, `orders.order_status` | OL | **Blocked** |
| KPI-R-02 | `order_items.freight_value` | OL | Blocked |
| KPI-R-03 | R-01 + R-02 fields | OL | Blocked |
| KPI-R-04 | `price`, `freight_value`, `order_status = 'delivered'` | OL | Blocked |
| KPI-R-05 | `price`, `freight_value`, `order_status` | OL | Blocked |
| KPI-R-06 | `order_status ∈ {canceled, unavailable}`, `price`, `freight_value` | OL | Blocked |
| KPI-R-07 | `orders.order_id`, `order_status` | OL | Blocked |
| KPI-R-08 | R-04 + R-07 fields | OL | Blocked |
| KPI-R-09 | `customers.customer_unique_id`, `order_status` | OL | Blocked |
| KPI-R-10 | R-04 + R-09 fields | OL | Blocked |
| KPI-R-11 | `products.product_category_name`, `price` | OL | Degraded → `'unknown'` bucket |
| KPI-R-12..R-14 | `orders.order_purchase_timestamp`, `price`, `freight_value` | OL | Blocked |
| KPI-P-01..P-05 | R-01 fields + `ext.product_cost.cost_ratio` | OL + L3 | Depends on L3 existing (it is constructed, not sourced) |
| KPI-P-06 | Carrier cost table | **None** | **Blocked by design** |
| KPI-C-01..C-04 | `customer_unique_id`, `order_id`, `order_purchase_timestamp`, `order_status` | OL | Blocked |
| KPI-C-05 | `customer_unique_id`, two `order_purchase_timestamp` values | OL | Blocked |
| KPI-C-06 | As C-05 + window-end maturity calculation | OL | Blocked |
| KPI-C-07..C-09 | `customer_unique_id`, `order_purchase_timestamp`, `order_status` | OL | Blocked |
| KPI-C-10..C-12 | `order_purchase_timestamp`, `order_id`, `price` | OL | Blocked |
| KPI-C-13..C-15 | C-10..C-12 + fixed snapshot parameter | OL | Blocked |
| KPI-F-01..F-09 | `user_session`, `user_id`, `event_type`, `event_time` | RE | Blocked |
| KPI-D-01, D-02 | `price`, `product_id`, `order_purchase_timestamp` | OL | Blocked |
| KPI-D-03..D-06 | D-01 + `ext.discount_register` (synthetic) | OL + L3 | Blocked (by design, not by omission) |
| KPI-D-07 | `order_payments.payment_installments`, `price`, `freight_value`, `order_id` | OL | Blocked |

**Critical-field rule:** if a **Blocking** field is absent or unusable, the dependent KPI becomes `BLOCKED` in the feasibility lock — it is never approximated with a different field.

---

## 5. Missing capabilities and their treatment

This is the heart of the project's integrity. Each gap is named, its consequence stated, and the treatment fixed.

| # | Missing capability | Consequence | Treatment | Never do this |
|---|---|---|---|---|
| G-01 | Product cost / COGS | Gross profit and margin not computable | `ext.product_cost` with category `cost_ratio` band, `is_synthetic = true`, three scenarios, sensitivity reported | Invent a single margin figure and present it as observed |
| G-02 | List price / recorded discount | Discount effectiveness not directly measurable | Real `price_index` proxy (D-01/D-02) + labelled synthetic register (D-03..D-06) | Claim "the retailer gave X% off" |
| G-03 | Customer signup date | True acquisition cohort unavailable | First delivered order month as a documented proxy (A-11) | Call it "signup month" |
| G-04 | Pre-purchase events in Olist | Funnel not computable on the transactional data | Separate REES46 event layer in its own schema (DR-03/DR-05) | Join REES46 to Olist revenue |
| G-05 | `begin_checkout` event | 5-stage funnel not observable | 4 observable stages + disclosed checkout proxy (A-35) | Present a 5-stage funnel as observed |
| G-06 | Order-line quantity | Unit-level economics limited | One line = one unit, assumption A-06, verified in Phase 2 | Multiply price by an invented quantity |
| G-07 | Refund / returns table | Net-of-returns revenue unavailable | Cancellations reported as the only observable analogue; refunds listed as a limitation | Label cancellations as returns |
| G-08 | Tax fields | Net profit after tax unavailable | Margin ceiling is modelled gross margin | Present gross margin as net profit |
| G-09 | Carrier / logistics cost | True contribution margin unavailable | KPI-P-06 explicitly `BLOCKED` | Offset freight revenue against an assumed cost |
| G-10 | Marketing spend, channel, campaign | CAC / ROAS / attribution unavailable | Documented as excluded questions (§10 of `01_business_questions.md`) | Infer channel performance from geography |
| G-11 | Currency and price stability | Nominal BRL only | A-26; no deflator applied | Compare 2016 and 2018 values as real terms |
| G-12 | Experiment / variant assignment | Causal discount claims unsupported | `09_causality_statement.md`; associational language enforced | Use "drove", "caused", "increased sales by" |
| G-13 | `remove_from_cart` and checkout events in the acquired REES46 file | Cart abandonment and checkout initiation unmeasurable | KPI-F-05 and KPI-F-09 `BLOCKED`; funnel is 3 stages, labelled on-canvas | Invent a removal rate or a checkout stage |

---

## 6. Phase 2 verification plan

Each row becomes an assertion in the Phase 2 profiling report. Expected values are **documented expectations**, to be confirmed or corrected.

| ID | Check | Method | Expected | Blocks if fails |
|---|---|---|---|---|
| V-01 | One line = one unit | Distinct `(order_id, product_id)` with `COUNT(*) > 1` on `order_item_id` | Multiple lines per product are legitimate separate units | A-06, R-01 |
| V-02 | Payment reconciliation | Per order: `SUM(payment_value)` vs `SUM(price + freight)`; distribution of absolute difference | High agreement; divergence quantified, not assumed | A-08, R-03 |
| V-03 | Delivery completeness | Share of `delivered` orders with null `order_delivered_customer_date` | Small (<2%) | A-03, R-04 |
| V-04 | Price validity | Count of `price <= 0`; count of `freight_value < 0` | Zero or a small, explainable set | A-28, D-01 |
| V-05 | Category coverage | Share of order lines whose product has null category | Small; mapped to `'unknown'` | A-10, R-11 |
| V-06 | Event dimension coverage | Share of REES46 events with null `category_code` / `brand` | Material share expected | F-04, F-06 |
| V-07 | Event duplication | Count of duplicate `(user_id, user_session, product_id, event_type, event_time)` | Non-zero expected; dedupe rule applied | F-01, F-06 |
| V-08 | Repeat-rate reality check | Distinct customers by order count | Heavily single-purchase dominated | A-33, C-03 |
| V-09 | 2017-11 spike | Monthly order counts around 2017-11 | Determine real vs artefact before any trend claim | R-12, R-14 |
| V-10 | Window boundaries | Monthly order density 2016-09..2018-10 | Confirms A-02 cut-offs | All time metrics |
| V-11 | Grain keys | Uniqueness of `(order_id, order_item_id)`, `order_id`, `(order_id, payment_sequential)` | 100% unique | Phases 4+ |
| V-12 | Referential integrity | Orphan counts: items→orders, orders→customers, items→products | Zero orphans | Phase 4 |
| V-13 | Geolocation duplication | Rows per `zip_code_prefix`; centroid spread | ~50× duplication expected | A-09 |
| V-14 | Review duplication | Distinct `review_id` vs rows; `order_id` multiplicity | Duplicates expected | A-29 |
| V-15 | Status domain | Distinct `order_status` values and shares | Matches Olist documentation set | A-03 |

---

## 7. Acceptance criteria for the Phase 2 feasibility lock

1. **Every one of the 51 KPIs carries a verdict** — `real`, `proxy`, `modelled`, or `blocked`. Unclassified count must be **zero**.
2. Every **Blocking** field listed in §2–§3 is confirmed present with a documented null rate.
3. Every check V-01..V-15 is executed and its result recorded, including failures.
4. Any metric whose verification fails is re-classified, with the reason recorded — not quietly dropped.
5. The analysis window (A-02) is justified from the density evidence in V-10 and stored as a parameter.
6. The expected row counts in §1 are replaced by measured counts, with discrepancies explained.
7. `data/raw/_manifest.json` records a SHA-256 checksum for every downloaded file.

---

## 8. What would change this contract

| If we obtained… | Then… | Cost |
|---|---|---|
| A carrier-cost table keyed by `order_id` | KPI-P-06 unblocks; true contribution margin replaces modelled margin | Not available publicly |
| A recorded discount / list-price field | G-02 closes; D-03..D-06 could become REAL rather than MODELLED | Not available in Olist |
| GA4 obfuscated e-commerce sample (BigQuery) | A true 5-stage funnel with `begin_checkout`; optional Phase 7b | Requires a GCP project; obfuscated currency |
| A marketing spend / channel table | CAC, ROAS, attribution become possible | Not available |
| Olist's later-order extension or a second marketplace snapshot | Longer follow-up window improves cohort maturity | Not available |

Any of these changes would be recorded as a Decision Register entry and would trigger a re-run of affected marts — not a quiet rewrite of results.

---

## 9. Change log

| Date | Change |
|---|---|
| 2026-11-09 | v1.0 created: source inventory, field contract, dependency matrix, 12 documented gaps, 15 verification checks |
