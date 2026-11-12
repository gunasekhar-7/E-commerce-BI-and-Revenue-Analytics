# Data Quality Report — Staging Layer

| Field | Value |
|---|---|
| Run ID | `b6940684-99ab-47a1-9d17-795d018b3445` |
| Generated | 2026-11-11 19:07:18 UTC |
| Assertions | 54 |
| Passed | 53 |
| Failed | 1 (0 blocking) |
| Rows rejected to quarantine | 162 |
| Staging build time | 102.0s |

**Verdict:** all blocking assertions passed. Staging is fit to build on.

## 1. Row counts and reconciliation

| Staging table | Rows | Source table | Source rows | Match |
|---|---:|---|---:|:--:|
| `stg.category_translation` | 71 | `raw.olist_category_translation` | 71 | exact |
| `stg.customers` | 99,441 | `raw.olist_customers` | 99,441 | exact |
| `stg.sellers` | 3,095 | `raw.olist_sellers` | 3,095 | exact |
| `stg.geolocation_centroid` | 19,015 | derived | — | n/a |
| `stg.products` | 32,951 | `raw.olist_products` | 32,951 | exact |
| `stg.orders` | 99,441 | `raw.olist_orders` | 99,441 | exact |
| `stg.order_items` | 112,650 | `raw.olist_order_items` | 112,650 | exact |
| `stg.order_payments` | 103,886 | `raw.olist_order_payments` | 103,886 | exact |
| `stg.order_reviews` | 98,410 | `raw.olist_order_reviews` | 99,224 | -814 (dedupe) |
| `stg.events` | 884,312 | `raw.rees46_events` | 885,129 | -817 (dedupe) |
| `stg.order_item_price_index` | 110,197 | derived | — | n/a |

Negative deltas are intentional and come from de-duplication, not from lost rows: every delta is asserted by a blocking check (`DQ-rev-02`, `DQ-ev-04`) and the line-level total is reconciled to the cent by `DQ-items-05` and `DQ-biz-02`.

## 2. Failed assertions

| Check | Table | Rule | Severity | Expected | Actual |
|---|---|---|---|---|---|
| `DQ-pay-04` | `stg.order_payments` | domain | **warning** | 0 installments below 1 | 2 violations |

## 3. All assertions

| Check | Table | Rule | Severity | Expected | Actual | Status |
|---|---|---|---|---|---|---|
| `DQ-biz-01` | `stg.order_payments` | reconciliation | warning | payments equal items+freight within 0.01 for >= 99% of realised orders | 96178 of 96478 (99.69%) | PASS |
| `DQ-biz-02` | `stg.order_items` | reconciliation | blocking | gross_line_value total equals source price+freight | 15843553.24 vs 15843553.24 | PASS |
| `DQ-biz-03` | `stg.orders` | business_rule | warning | realised share >= 95% (A-03) | 96478 of 99441 (97.02%) | PASS |
| `DQ-biz-04` | `stg.order_item_price_index` | capability | warning | price-index fallback share <= 50% (A-23, KPI-D-01 AT RISK) | 42565 of 110197 (38.63%) fell back; 42565 had no history | PASS |
| `DQ-biz-05` | `stg.order_item_price_index` | domain | warning | price_index within 0.05..20 (outside = data error) | 0 extreme values | PASS |
| `DQ-cust-01` | `stg.customers` | uniqueness | blocking | 0 duplicate customer_id | 0 duplicates | PASS |
| `DQ-cust-02` | `stg.customers` | not_null | blocking | 0 null customer_unique_id | 0 nulls | PASS |
| `DQ-cust-03` | `stg.customers` | volume | blocking | stg count = raw count | 99441 vs 99441 | PASS |
| `DQ-cust-04` | `stg.customers` | format | warning | zip prefixes are 5 digits | 0 malformed | PASS |
| `DQ-cust-05` | `stg.customers` | cardinality | warning | persons < order-scoped customer rows (A-05) | 96096 persons / 99441 rows | PASS |
| `DQ-ev-01` | `stg.events` | uniqueness | blocking | 0 duplicate dedupe keys | 0 duplicates | PASS |
| `DQ-ev-02` | `stg.events` | domain | blocking | event_type within view/cart/purchase | 0 outside set | PASS |
| `DQ-ev-03` | `stg.events` | not_null | blocking | 0 null event_ts | 0 nulls | PASS |
| `DQ-ev-04` | `stg.events` | dedupe | blocking | stg count = raw count minus exact duplicates | 884312 of 885129 raw (817 removed) | PASS |
| `DQ-ev-05` | `stg.events` | monotonicity | blocking | purchase sessions <= cart sessions <= view sessions | 24344 purchase / 41270 cart / 488360 view | PASS |
| `DQ-ev-06` | `stg.events` | capability | warning | 0 remove_from_cart events (documented, finding F3) | 0 found | PASS |
| `DQ-ev-07` | `stg.events` | completeness | warning | null price share <= 1% | 0 of 884312 | PASS |
| `DQ-geo-01` | `stg.geolocation_centroid` | uniqueness | blocking | 1 row per zip prefix | 0 duplicates | PASS |
| `DQ-geo-02` | `stg.geolocation_centroid` | domain | warning | centroids inside Brazilian bounds | 11 of 19015 outside | PASS |
| `DQ-geo-03` | `stg.geolocation_centroid` | dispersion | warning | mean observations per prefix >= 2 | 52.6 mean pts, max lat spread 77.0257080 | PASS |
| `DQ-items-01` | `stg.order_items` | uniqueness | blocking | 0 duplicate (order_id, order_item_id) | 0 duplicates | PASS |
| `DQ-items-02` | `stg.order_items` | domain | blocking | 0 negative prices | 0 negatives | PASS |
| `DQ-items-03` | `stg.order_items` | domain | blocking | 0 negative freight | 0 negatives | PASS |
| `DQ-items-04` | `stg.order_items` | volume | blocking | stg count = raw count | 112650 vs 112650 | PASS |
| `DQ-items-05` | `stg.order_items` | reconciliation | blocking | sum(price) equals source to the cent | 13591643.70 vs 13591643.70 | PASS |
| `DQ-items-06` | `stg.order_items` | not_null | blocking | 0 null product_id | 0 nulls | PASS |
| `DQ-orders-01` | `stg.orders` | uniqueness | blocking | 0 duplicate order_id | 0 duplicates | PASS |
| `DQ-orders-02` | `stg.orders` | not_null | blocking | 0 null purchase_at | 0 nulls | PASS |
| `DQ-orders-03` | `stg.orders` | domain | blocking | status within documented 8-value set | 0 outside set | PASS |
| `DQ-orders-04` | `stg.orders` | volume | blocking | stg count = raw count | 99441 vs 99441 | PASS |
| `DQ-orders-05` | `stg.orders` | temporal | blocking | 0 deliveries before purchase | 0 violations | PASS |
| `DQ-orders-06` | `stg.orders` | temporal | warning | 0 approvals before purchase | 0 violations | PASS |
| `DQ-orders-07` | `stg.orders` | temporal | blocking | 0 estimates before purchase | 0 violations | PASS |
| `DQ-orders-08` | `stg.orders` | completeness | warning | delivered orders missing delivery date <= 0.05% | 8 of 96478 (0.0083%) | PASS |
| `DQ-pay-01` | `stg.order_payments` | uniqueness | blocking | 0 duplicate (order_id, payment_sequential) | 0 duplicates | PASS |
| `DQ-pay-02` | `stg.order_payments` | domain | blocking | payment_type within 5-value set | 0 outside set | PASS |
| `DQ-pay-03` | `stg.order_payments` | volume | blocking | stg count = raw count | 103886 vs 103886 | PASS |
| `DQ-pay-04` | `stg.order_payments` | domain | warning | 0 installments below 1 | 2 violations | FAIL |
| `DQ-pay-05` | `stg.order_payments` | imputation | warning | NULL installments (coalesced to 1, A-48) <= 1% of rows | 0 NULL (0.0000%), 2 explicit zeros | PASS |
| `DQ-prod-01` | `stg.products` | uniqueness | blocking | 0 duplicate product_id | 0 duplicates | PASS |
| `DQ-prod-02` | `stg.products` | not_null | blocking | 0 null category (unknown member used) | 0 nulls | PASS |
| `DQ-prod-03` | `stg.products` | volume | blocking | stg count = raw count | 32951 vs 32951 | PASS |
| `DQ-prod-04` | `stg.products` | completeness | warning | uncategorised products <= 2.5% | 610 of 32951 (1.85%) | PASS |
| `DQ-ref-01` | `stg.order_items` | referential | blocking | 0 item lines without an order | 0 orphans | PASS |
| `DQ-ref-02` | `stg.order_items` | referential | blocking | 0 item lines without a product | 0 orphans | PASS |
| `DQ-ref-03` | `stg.order_items` | referential | blocking | 0 item lines without a seller | 0 orphans | PASS |
| `DQ-ref-04` | `stg.orders` | referential | blocking | 0 orders without a customer | 0 orphans | PASS |
| `DQ-ref-05` | `stg.order_payments` | referential | blocking | 0 payments without an order | 0 orphans | PASS |
| `DQ-ref-06` | `stg.order_reviews` | referential | blocking | 0 reviews without an order | 0 orphans | PASS |
| `DQ-ref-07` | `stg.orders` | coverage | warning | orders with a resolvable geo centroid >= 95% | 99163 of 99441 (99.72%) | PASS |
| `DQ-rev-01` | `stg.order_reviews` | uniqueness | blocking | 0 duplicate review_id | 0 duplicates | PASS |
| `DQ-rev-02` | `stg.order_reviews` | dedupe | blocking | stg count = distinct review_id count | 98410 rows from 99224 raw | PASS |
| `DQ-rev-03` | `stg.order_reviews` | domain | blocking | review_score within 1..5 | 0 outside range | PASS |
| `DQ-seller-01` | `stg.sellers` | uniqueness | blocking | 0 duplicate seller_id | 0 duplicates | PASS |

## 4. Interpretation notes

- **Blocking vs warning.** A blocking failure means a downstream metric would be wrong, not merely surprising; warnings describe data that is expected but must be disclosed.
- **Reject quarantine.** Rows failing a cast or a domain rule are written to `qa.rejected_rows` with the JSON payload and the reason, never dropped in silence. A non-zero count here is a finding, not a rounding error.
- **`DQ-ev-06` intentionally asserts zero `remove_from_cart` events.** It pins the measured capability gap (finding F3) so the absence can never quietly become an assumption.
- **`DQ-biz-04` measures the price-index fallback share.** KPI-D-01/D-02 were flagged AT RISK in `docs/06_feasibility_lock.md`; this check converts that risk into a number.

