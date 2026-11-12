# Warehouse Validation Report — Star Schemas

| Field | Value |
|---|---|
| Run ID | `5cd3a376-30d0-4e22-84fd-43187e1c1c5d` |
| Generated | 2026-11-11 19:09:34 UTC |
| Assertions | 31 |
| Passed | 31 |
| Failed | 0 (0 blocking) |
| Build time | 135.6s |

**Verdict:** all blocking assertions passed. The stars are fit to build marts on.

## 1. Loaded tables

| Table | Rows | Layer |
|---|---:|---|
| `warehouse.dim_date` | 1,639 | dimension |
| `warehouse.dim_geography` | 19,015 | dimension |
| `warehouse.dim_customer` | 96,096 | dimension |
| `warehouse.dim_product` | 32,951 | dimension |
| `warehouse.dim_seller` | 3,095 | dimension |
| `warehouse.dim_order_status` | 8 | dimension |
| `warehouse.dim_payment_type` | 5 | dimension |
| `warehouse.fact_sales` | 112,650 | fact |
| `warehouse.fact_payments` | 103,886 | fact |
| `warehouse.fact_reviews` | 98,410 | fact |
| `funnel.dim_product` | 53,452 | dimension |
| `funnel.fact_funnel_events` | 884,312 | fact |
| `funnel.fact_funnel_sessions` | 490,398 | fact |

## 2. Failed assertions

None.

## 3. All assertions

| Check | Table | Rule | Severity | Expected | Actual | Status |
|---|---|---|---|---|---|---|
| `DQ-dim_customer-01` | `warehouse.dim_customer` | uniqueness | blocking | one row per customer_unique_id, 96,096 rows | 96096 rows, 96096 unique | PASS |
| `DQ-dim_customer-02` | `warehouse.dim_customer` | coverage | warning | customers with a resolvable geo_sk >= 95% | 95827 of 96096 (99.72%) | PASS |
| `DQ-dim_date-01` | `warehouse.dim_date` | key_integrity | blocking | date_key = YYYYMMDD of full_date | 0 mismatches | PASS |
| `DQ-dim_date-02` | `warehouse.dim_date` | completeness | blocking | no gaps in the calendar | 1639 rows over 1639 days | PASS |
| `DQ-dim_date-03` | `warehouse.dim_date` | coverage | blocking | dimension spans both retailers' periods | 2016-09-04 .. 2021-02-28 vs needed 2016-09-04 .. 2021-02-28 | PASS |
| `DQ-dim_geography-01` | `warehouse.dim_geography` | uniqueness | blocking | 19,015 zip prefixes, one row each | 19015 rows, 19015 unique | PASS |
| `DQ-dim_order_status-01` | `warehouse.dim_order_status` | business_rule | blocking | 8 statuses, exactly one realised | 8 statuses, 1 realised | PASS |
| `DQ-dim_payment_type-01` | `warehouse.dim_payment_type` | volume | blocking | 5 payment types | 5 rows | PASS |
| `DQ-dim_product-01` | `warehouse.dim_product` | not_null | blocking | 32,951 products, every one with a category_l1 | 32951 rows, 0 missing l1 | PASS |
| `DQ-dim_product-02` | `warehouse.dim_product` | business_rule | blocking | unknown category member exists (A-10) | 610 rows | PASS |
| `DQ-dim_seller-01` | `warehouse.dim_seller` | volume | blocking | 3,095 sellers | 3095 rows | PASS |
| `DQ-fact_payments-01` | `warehouse.fact_payments` | reconciliation | blocking | 103,886 rows and sum(payment_value) equals staging | 103886 rows, 16008872.12 vs 16008872.12 | PASS |
| `DQ-fact_payments-02` | `warehouse.fact_payments` | business_rule | warning | 2 records flagged installments < 1 (A-48) | 2 flagged | PASS |
| `DQ-fact_reviews-01` | `warehouse.fact_reviews` | reconciliation | blocking | 98,410 reviews and matching mean score | 98410 rows, avg 4.0888 vs 4.0888 | PASS |
| `DQ-fact_reviews-02` | `warehouse.fact_reviews` | temporal | warning | no negative response time | 0 violations | PASS |
| `DQ-fact_sales-01` | `warehouse.fact_sales` | uniqueness | blocking | one row per (order_id, order_item_id) | 112650 rows, 112650 unique keys | PASS |
| `DQ-fact_sales-02` | `warehouse.fact_sales` | reconciliation | blocking | sum(item revenue) equals staging to the cent | 13591643.70 vs 13591643.70 | PASS |
| `DQ-fact_sales-03` | `warehouse.fact_sales` | reconciliation | blocking | sum(gross_line_value) equals staging to the cent | 15843553.24 vs 15843553.24 | PASS |
| `DQ-fact_sales-04` | `warehouse.fact_sales` | coverage | blocking | all 110,197 realised lines carry a price index | 110197 realised, 110197 indexed, 0 missing | PASS |
| `DQ-fact_sales-05` | `warehouse.fact_sales` | temporal | blocking | no delivery date key before its purchase date key | 0 violations | PASS |
| `DQ-funnel_events-01` | `funnel.fact_funnel_events` | volume | blocking | event count equals staging (884,312) | 884312 vs 884312 | PASS |
| `DQ-funnel_events-02` | `funnel.fact_funnel_events` | reconciliation | blocking | per-event-type counts match staging | 0 event types differ | PASS |
| `DQ-funnel_events-03` | `funnel.fact_funnel_events` | coverage | warning | events without a resolvable product <= 5% | 0 of 884312 (0.00%) | PASS |
| `DQ-funnel_sessions-01` | `funnel.fact_funnel_sessions` | volume | blocking | one row per session (490,398) | 490398 vs 490398 | PASS |
| `DQ-funnel_sessions-02` | `funnel.fact_funnel_sessions` | business_rule | blocking | stage_reached agrees with the has_* flags | 0 inconsistent rows | PASS |
| `DQ-funnel_sessions-03` | `funnel.fact_funnel_sessions` | monotonicity | blocking | purchase <= cart <= view sessions | 24344 / 41270 / 488360 | PASS |
| `DQ-recon-01` | `warehouse.fact_sales` | reconciliation | warning | >= 99% of realised orders have payments == items+freight | 96178 of 96478 (99.69%) | PASS |
| `DQ-recon-02` | `warehouse` | governance | blocking | zero synthetic rows in warehouse/funnel (ADR-0002) | 0 synthetic rows | PASS |
| `DQ-recon-03` | `meta.table_catalogue` | governance | blocking | every warehouse/funnel table has a catalogue entry with a grain | 0 undocumented tables | PASS |
| `DQ-recon-04` | `warehouse.fact_sales` | referential | blocking | 0 orphan customer keys | 0 orphans | PASS |
| `DQ-recon-05` | `warehouse.fact_sales` | reconciliation | blocking | realised item revenue equals staging realised revenue | 13221498.11 vs 13221498.11 | PASS |

## 4. Interpretation notes

- **Reconciliation, not counting.** Each fact measure is compared to its staging total to the cent (`DQ-fact_sales-02/03`, `DQ-recon-05`); a row count alone would not catch a mis-join that duplicates or drops value.
- **Grain is enforced twice.** By the primary key and by an explicit uniqueness assertion, because a star schema that silently changes grain is the most expensive failure mode in this project.
- **`DQ-recon-03` is a governance check, not a data check.** It fails if a physical table exists in `warehouse` or `funnel` without a declared grain in `meta.table_catalogue`, so an undocumented table cannot survive a run.
- **`ext` tables are intentionally empty.** They are DDL only until Phase 5 populates them with the documented COGS scenarios and discount register.

