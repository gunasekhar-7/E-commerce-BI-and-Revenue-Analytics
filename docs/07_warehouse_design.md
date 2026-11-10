# 07 — Warehouse design: two star schemas

**Version:** 1.0 · **Phase:** 4 · **Status:** built and validated (`reports/03_warehouse_validation.md`)
**Related:** ADR-0001 (two schemas), ADR-0002 (provenance), `docs/05_naming_conventions.md`

This document explains what the star schemas are, why each table exists at the grain it
has, and what a reader of the marts is entitled to conclude from them. It is the
reference for Phase 5 (marts and measures) and for anyone reviewing the project's SQL.

---

## 1. Scope

Two independent star schemas were built over the two REES46/Olist populations:

| Schema | Source | Period | Tables | Rows |
|---|---|---|---:|---:|
| `warehouse` | Olist Brazilian e-commerce | 2016-09 → 2018-10 (analysis window 2017-01 → 2018-08) | 7 dims + 3 facts | 467,960 |
| `funnel` | REES46 behavioural events | 2020-09-24 → 2021-02-28 | 1 dim + 2 facts | 1,428,162 |
| `ext` | none (DDL only) | — | 2 tables | 0 |

They are **never joined at fact level**. The one object they share is
`warehouse.dim_date` (§6).

---

## 2. Why two schemas and not one

The two datasets have different grains, different natural keys, different time periods
and different semantics: Olist has money and no sessions; REES46 has sessions and no
money. A single fact table would have to either (a) join on a synthetic order id that
does not exist in REES46, or (b) sit at a common grain as coarse as "day", destroying
both datasets' value.

ADR-0001 therefore splits them. The consequence, stated plainly: **no query may
compute a cross-dataset ratio** such as "REES46 conversion rate explains Olist
revenue". They appear side by side in the narrative, never in the same `FROM` clause.

---

## 3. Schema map

### 3.1 `warehouse` — commercial star

```mermaid
erDiagram
    dim_date ||--o{ fact_sales : "purchase/delivered/estimated"
    dim_customer ||--o{ fact_sales : customer_sk
    dim_product ||--o{ fact_sales : product_sk
    dim_seller ||--o{ fact_sales : seller_sk
    dim_order_status ||--o{ fact_sales : status_sk
    dim_date ||--o{ fact_payments : payment_date_key
    dim_payment_type ||--o{ fact_payments : payment_type_sk
    dim_date ||--o{ fact_reviews : review_date_key
    dim_geography ||--o{ dim_customer : geo_sk
    dim_geography ||--o{ dim_seller : geo_sk

    dim_date { int date_key PK
               date full_date
               int year
               int month
               bool is_weekend }
    dim_customer { bigint customer_sk PK
                   text customer_unique_id
                   bigint geo_sk FK }
    dim_product { bigint product_sk PK
                  text product_id
                  text category_l1
                  bool is_category_unknown }
    dim_seller { bigint seller_sk PK
                 text seller_id
                 bigint geo_sk FK }
    dim_order_status { bigint status_sk PK
                       text status
                       text status_group
                       bool is_realised }
    dim_payment_type { bigint payment_type_sk PK
                       text payment_type }
    dim_geography { bigint geo_sk PK
                    text zip_code_prefix
                    text state
                    numeric lat
                    numeric lng }
    fact_sales { bigint order_item_sk PK
                 text order_id
                 int order_item_id
                 numeric price
                 numeric freight_value
                 numeric gross_line_value
                 numeric price_index
                 int purchase_date_key FK }
    fact_payments { bigint payment_sk PK
                    text order_id
                    int payment_sequential
                    numeric payment_value
                    int installments
                    bool is_valid_installments }
    fact_reviews { bigint review_sk PK
                   text review_id
                   int review_score
                   numeric response_hours
                   int review_date_key FK }
```

`fact_sales` also carries `delivered_date_key` and `estimated_delivery_date_key`, both
FKs to `dim_date`, which is why the deliveries can be analysed without a separate fact.

### 3.2 `funnel` — behavioural star

```mermaid
erDiagram
    dim_date ||--o{ fact_funnel_events : event_date_key
    dim_date ||--o{ fact_funnel_sessions : session_date_key
    dim_product ||--o{ fact_funnel_events : product_sk
    dim_date ||--o{ dim_product : "first_seen (informational)"

    dim_product { bigint product_sk PK
                  text product_id
                  text category_code
                  text category_l1
                  text brand }
    fact_funnel_events { bigint event_sk PK
                         timestamp event_ts
                         text event_type
                         text user_session
                         numeric price }
    fact_funnel_sessions { text user_session PK
                           int session_date_key FK
                           int event_count
                           int stage_reached
                           bool has_purchase }
```

`fact_funnel_sessions` has no FK to `dim_product`: a session spans several products, so
a product key at session grain would be a lie. Product is only reachable at event grain.

---

## 4. Grain

| Table | One row per | Rows | Uniqueness enforced by |
|---|---|---:|---|
| `warehouse.dim_date` | calendar day | 1,639 | `date_key` PK |
| `warehouse.dim_geography` | zip code prefix | 19,015 | `geo_sk` PK + `uq_dim_geography__zip_code_prefix` |
| `warehouse.dim_customer` | `customer_unique_id` (a person, A-05) | 96,096 | `customer_sk` PK + `uq_dim_customer__customer_unique_id` |
| `warehouse.dim_product` | `product_id` | 32,951 | `product_sk` PK + `uq_dim_product__product_id` |
| `warehouse.dim_seller` | `seller_id` | 3,095 | `seller_sk` PK + `uq_dim_seller__seller_id` |
| `warehouse.dim_order_status` | status label | 8 | `status_sk` PK + `uq_dim_order_status__status` |
| `warehouse.dim_payment_type` | payment type label | 5 | `payment_type_sk` PK + unique index |
| `warehouse.fact_sales` | **order line** (`order_id`, `order_item_id`) | 112,650 | PK + `uq_fact_sales__order_line` |
| `warehouse.fact_payments` | **payment record** (`order_id`, `payment_sequential`) | 103,886 | PK + `uq_fact_payments__payment_sequence` |
| `warehouse.fact_reviews` | **review** (`review_id`) | 98,410 | PK + `uq_fact_reviews__review_id` |
| `funnel.dim_product` | REES46 `product_id` observed in events | 53,452 | PK + `uq_funnel_dim_product__product_id` |
| `funnel.fact_funnel_events` | **deduplicated event** | 884,312 | PK + `uq_fact_funnel_events__natural_key` |
| `funnel.fact_funnel_sessions` | **session** (`user_session`) | 490,398 | `user_session` PK |

Three facts rather than one wide `fact_orders`, because the three grains genuinely
differ: an order has 1.13 lines, 1.04 payments and 0.99 reviews on average. Forcing
them together would either fan out revenue (a 2-payment order would double its lines)
or collapse payments (a 3-installment order would keep only one). `fact_sales` is at
**line** grain and each line is **one unit** (A-06) — there is no `quantity` column in
Olist, so `count(*)` is the only honest unit count.

---

## 5. Keys

**Surrogate keys** are `row_number() OVER (ORDER BY <natural key>)::bigint`, computed
inside each load script:

- Deterministic: the same natural key gets the same `sk` on every rebuild, so a mart
  built yesterday and rebuilt today are numerically comparable and diffs are meaningful.
- No sequences: a sequence would consume values from truncated rows and make `sk`
  values drift between runs, which breaks "the same row has the same key" reasoning in
  tests and screenshots.
- The natural key remains a column (`product_id`, `order_id`, …) so the warehouse is
  debuggable without a lookup — a surrogate key that hides its natural key makes
  reconciliation conversations impossible.

`fact_sales` keeps `order_id` and `order_item_id` as degenerate dimensions: they are
not modelled as a dimension (an order dimension would be 1:1 with a subset of the fact,
adding a join and no analytic value), but they are needed for grain uniqueness and for
drill-through back to `stg.order_items`.

**`funnel.fact_funnel_events` keeps `product_id` *and* `product_sk`.** The dedupe
identity established in staging is
`(user_id, user_session, product_id, event_type, event_ts)`; enforcing that identity on
the fact requires `product_id` to be present, not merely reachable through a join. The
column is a degenerate dimension, documented as such (A-51).

---

## 6. The one conformed dimension

`warehouse.dim_date` spans 2016-09-04 → 2021-02-28 (1,639 consecutive days, no gaps)
and is referenced by both stars. Three reasons:

1. A calendar has no owner. Building a second identical calendar in `funnel` would
   duplicate 1,639 rows and create a silent risk of the two drifting apart.
2. Every funnel cut (week-over-week view→cart conversion, day-of-week effects) needs the
   same fiscal-free attributes Olist analysis needs.
3. ADR-0001 prohibits joining *populations*, not sharing a **reference list**. No query
   that joins the two facts is enabled by this: a fact-to-fact join would still require
   a business key that does not exist.

The bounds are computed from the data, not hard-coded: `min`/`max` over every date
column in `stg.orders`, `stg.order_reviews` and `stg.events`. Hard-coding 2021-02-28
would break the load the day a later snapshot arrives.

---

## 7. Slowly changing dimensions

**Type 1, with a documented deterministic tie-break.** Where a natural key has more
than one attribute version (a customer with two zip codes, a product whose category
string was revised), the schema keeps exactly one row and the load picks the version
with the **highest `customer_id`** (likewise the latest order/payment record), so the
choice is reproducible and explainable rather than arbitrary.

Why Type 1 and not Type 2:

- The marts answer *"what did revenue do"*, not *"did the customer move"*. History
  tracking would double-count customers in any `count(distinct customer_unique_id)` at
  a point in time, silently inflating the customer base in Phase 5 cohort work.
- The datasets carry no reliable change timestamps for address attributes; a Type 2
  would have to invent effective dates, which ADR-0002 forbids outside `ext`.
- The conflict volume is small and the tie-break is recorded in the table comment and in
  this document, so the loss is bounded and disclosed.

This is a deliberate limitation: **a customer's historical address is not recoverable
from this warehouse.** If a later phase needs geography-at-time-of-order, the correct
fix is a new dimension versioned from order timestamps, not a retro-fit here.

---

## 8. Lineage

| Target | Reads from | Notable transformation |
|---|---|---|
| `warehouse.dim_date` | `stg.orders`, `stg.order_reviews`, `stg.events` (bounds only) | `generate_series` daily; no gaps |
| `warehouse.dim_geography` | `stg.geolocation` | mean lat/lng per zip prefix; dispersion kept in staging (A-09) |
| `warehouse.dim_customer` | `stg.customers` | Type 1 dedupe to one row per person; `geo_sk` via zip prefix |
| `warehouse.dim_product` | `stg.products` | category split PT/EN; unknown member per A-10 |
| `warehouse.dim_seller` | `stg.sellers` | `geo_sk` via zip prefix |
| `warehouse.dim_order_status` | distinct `stg.orders.order_status` | `status_group` ∈ realised / lost / in-flight; one `is_realised` row |
| `warehouse.dim_payment_type` | distinct `stg.order_payments.payment_type` | label only |
| `warehouse.fact_sales` | `stg.order_items` + `stg.orders` + dims | one unit per line; `gross_line_value = price + freight_value`; `price_index` from `stg.price_index`; three date keys |
| `warehouse.fact_payments` | `stg.order_payments` + dims | `is_valid_installments = installments >= 1` (A-48) |
| `warehouse.fact_reviews` | `stg.order_reviews` + dims | latest response per review (A-29); `response_hours` from timestamps |
| `funnel.dim_product` | `funnel`-side `stg.events` | `DISTINCT ON (product_id) … ORDER BY event_ts DESC` — latest observed attributes |
| `funnel.fact_funnel_events` | `stg.events` + `funnel.dim_product` | `event_date_key` → conformed `dim_date`; hour extracted; `LEFT JOIN` so an unknown product yields `NULL` key, not a dropped event |
| `funnel.fact_funnel_sessions` | `funnel.fact_funnel_events` | aggregate per session; `stage_reached` = 3 if purchase, 2 if cart, else 1 |

All loads are `INSERT … SELECT` with `nullif(current_setting('app.run_id', true), '')::uuid`
for `load_run_id`, so every row is attributable to a recorded run in `meta.pipeline_runs`.

---

## 9. Measures and their provenance

| Measure | Table | Provenance | What it means |
|---|---|---|---|
| `price` | `fact_sales` | REAL | item price actually charged on the line |
| `freight_value` | `fact_sales` | REAL | freight charged on the line |
| `gross_line_value` | `fact_sales` | REAL | `price + freight_value`; the billing cross-check basis |
| `price_index` | `fact_sales` | **PROXY** | median realised price for the same product in the trailing 90 days; **38.63%** of realised lines fall back to an all-time median (A-23) |
| `payment_value` | `fact_payments` | REAL | amount tendered per payment record; never the revenue basis (A-08) |
| `review_score` | `fact_reviews` | REAL | 1–5; not a revenue measure |
| `price` | `fact_funnel_events` | REAL | REES46 unit price in an **undocumented currency** (A-46); relative comparisons only |
| counts (`event_count`, `*_count`) | both funnel facts | REAL | event tallies; monetary interpretation is prohibited (A-20) |

**No quantity, cost or discount measure exists in `warehouse`.** Olist has no quantity
field, no COGS and no discount column. Anything that looked like margin here would be an
invention; that is what `ext` is for, and `ext` is empty (§10).

---

## 10. The deferred synthetic extension

`ext.product_cost` and `ext.discount_register` exist as **DDL only, zero rows**.

They are created now so that the schema contract (provenance tagging, `is_synthetic =
true` CHECK, scenario columns) is fixed before Phase 5 writes into them, and so that no
later migration is needed to add a table the marts already anticipate. They are empty
because populating them requires choosing a COGS ratio and a discount generator, and
those numbers have no source in either dataset. Choosing them in Phase 4 would mean
choosing them silently. Phase 5 will populate them with:

- **one anchor per scenario held identical across categories** (stored at category
  grain, as A-21 requires), so that no margin difference between categories can come
  from an invented cost structure. Phase 5 implements this as 0.55 / 0.65 / 0.75; see
  `docs/08_mart_design.md` §2.1, and
- a deterministic discount register that demonstrates method, with every row
  `is_synthetic = true` and excluded from all headline KPIs.

`DQ-recon-02` asserts that zero synthetic rows exist in `warehouse` or `funnel`, so this
boundary cannot erode by accident.

---

## 11. Physical design notes

- **Explicit constraint names** (`pk_`, `fk_`, `uq_`, `ck_`, `ix_`) per
  `docs/05_naming_conventions.md`, so a violation in a log names the rule that broke.
- **Indexes on FK columns and on the common date keys** (`purchase_date_key`,
  `event_date_key`, `session_date_key`) because every mart aggregates by date first.
- **No CHECK on funnel monotonicity.** `has_purchase ⇒ has_cart ⇒ has_view` is asserted
  by `DQ-funnel_sessions-03` rather than by a table constraint. A CHECK would abort the
  load on a single source quirk that a reviewer should see as a *finding* with a count,
  not as a failed build with no row-level detail. (A-52)
- **No `to_char(...)` in any CHECK.** `to_char` is `STABLE`, not `IMMUTABLE`, so
  PostgreSQL rejects it in a constraint; the `date_key = YYYYMMDD` invariant is asserted
  by `DQ-dim_date-01` instead.
- **Single multi-table `TRUNCATE`** in `00_truncate_stars.sql`, listing all 13 tables in
  one statement, so FK ordering cannot bite and a partial rebuild is impossible.
- **`is_synthetic = false` CHECK on every star table**, `= true` on `ext`. The
  provenance tag alone would be a comment; the CHECK is enforcement.

---

## 12. Load order and measured behaviour

`python -m src.pipeline.run_warehouse`:

1. `00_ddl/04_create_warehouse_tables.sql` (idempotent `IF NOT EXISTS`)
2. `00_truncate_stars.sql` (one statement, 13 tables)
3. dimensions `01`–`07`, then commercial facts `08`–`10`, then funnel `11`–`13`
4. `meta.table_catalogue` registration (grain + provenance + builder)
5. `03_tests/1*_dq_*.sql` — 31 assertions
6. `reports/03_warehouse_validation.md`; exit 1 if any blocking assertion fails

Measured on two consecutive builds:

| | Build A | Build B |
|---|---|---|
| Assertions passed | 31 / 31 | 31 / 31 |
| Exit code | 0 | 0 |
| Elapsed | 125.8 s | 114.5 s |
| Fingerprint (counts + sums per table) | — | **identical** |

The fingerprint compares row counts *and* money/sum aggregates per table, so a rebuild
that changed a single key or a single cent would fail it. Determinism is the property
being tested here, not merely that the script runs twice.

---

## 13. What the marts may and may not claim

**May:**

- Revenue, order counts, AOV and freight by category, state, seller, month.
- Realised vs cancelled vs in-flight split (via `dim_order_status.status_group`).
- Price positioning per line via `price_index`, disclosed as PROXY on 38.63% of lines.
- Funnel view → cart → purchase counts and session-level conversion.
- Session counts by day-of-week/hour; product-level view→cart association.

**May not:**

- Any cross-dataset join or ratio (ADR-0001).
- Quantity sold — no quantity column exists (A-06).
- Margin or profit — no cost data (ADR-0002; `ext` empty).
- Discount effects — no discount field in Olist (DR-04); "is associated with" only.
- Currency comparison between the two datasets (A-46).
- Revenue from REES46 or conversion from Olist (A-20).

---

## 14. Phase 4 gate

| Requirement | Evidence | Status |
|---|---|---|
| Two star schemas built | 13 tables, §4 counts match staging exactly | PASS |
| Conformed date dimension | 1,639 days, no gaps, covers both periods (`DQ-dim_date-02/03`) | PASS |
| Grain enforced | PK + explicit uniqueness assertions (`DQ-fact_sales-01`, `DQ-funnel_sessions-01`) | PASS |
| Measures reconcile to staging | to-the-cent on `price`, `gross_line_value`, `payment_value`, realised revenue (`DQ-fact_sales-02/03`, `DQ-fact_payments-01`, `DQ-recon-05`) | PASS |
| No fabricated data | 0 synthetic rows in `warehouse`/`funnel` (`DQ-recon-02`); `ext` empty | PASS |
| Assertion suite | 31 checks, 0 failed, 0 blocking | PASS |
| Idempotent rebuild | identical fingerprints across two builds | PASS |
| Catalogue completeness | every star table has a grain entry (`DQ-recon-03`) | PASS |
| Tests | `pytest tests/test_warehouse.py` 6 passed; `tests/test_staging.py` 10 still passed | PASS |

**Gate: passed.** Phase 5 (marts, measures and the synthetic `ext` population) may
proceed.
