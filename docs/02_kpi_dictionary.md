# KPI Dictionary

| Field | Value |
|---|---|
| Document | `docs/02_kpi_dictionary.md` |
| Version | 1.0 (Phase 1 deliverable) — **frozen** |
| Date | 2026-11-09 |
| Related | `01_business_questions.md`, `03_assumptions_log.md`, `04_data_requirements.md` |

**This document is the acceptance test for Phases 2–9.** Any query, measure, chart, or report sentence that uses a metric defined differently from this document is a defect. Changes require a Decision Register entry plus a changelog row here, then a re-run of every dependent mart.

---

## 1. How to read this dictionary

### 1.1 Provenance tags

| Tag | Meaning | Reporting rule |
|---|---|---|
| `REAL` | Direct aggregate (or ratio of aggregates) over recorded source values, with no assumption beyond documented arithmetic | May be stated as an observed result |
| `PROXY` | Stands in for a construct the data does not record (acquisition month, churn, discount depth, checkout stage) | Must be described as a proxy in every report and on-canvas |
| `MODELLED` | Depends on synthetic or assumption-driven inputs (`ext.product_cost`, `ext.discount_register`) | Must carry the `[MODELLED]` badge everywhere |
| `BLOCKED` | Cannot be computed from available data | Reported as a limitation, never estimated |

### 1.2 Conventions applied to every metric

- **Money** is nominal Brazilian Real (BRL), no inflation adjustment (A-26).
- **"Realised"** always means `order_status = 'delivered'` (revenue recognition basis, A-03).
- **"Booked"** means `order_status NOT IN ('canceled','unavailable')`.
- **Grain** states what one row of the underlying fact means; ratios inherit their inputs' grain.
- **Zero-fill:** percentages never return `NULL` for a genuine zero; all divisions use `NULLIF(denominator, 0)`.
- **Verification status:** every metric is `UNVERIFIED` until Phase 2 confirms the required fields profile as expected. No metric is quoted externally before it moves to `VERIFIED`.

---

## 2. Revenue & commercial metrics (14)

| ID | Metric | Formula | Grain | Rules & exclusions | Provenance |
|---|---|---|---|---|---|
| KPI-R-01 | Gross item sales | `SUM(fact_order_items.price)` where `is_realised` | order line | Excludes cancelled/unavailable orders. Excludes freight. One line = one unit (A-06) | REAL |
| KPI-R-02 | Freight collected | `SUM(fact_order_items.freight_value)` where `is_realised` | order line | Freight charged to customer; **not** logistics cost (see KPI-P-06) | REAL |
| KPI-R-03 | Gross order value | `KPI-R-01 + KPI-R-02` at order grain | order | Per-order item value + freight; never summed across grains | REAL |
| KPI-R-04 | Delivered net revenue | `SUM(order item value + freight)` where `order_status = 'delivered'` | order | **Headline revenue metric.** Excludes cancelled, unavailable, shipped-in-transit | REAL |
| KPI-R-05 | Booked order value | `SUM(order value)` where `status NOT IN ('canceled','unavailable')` | order | Commercial framing only; never used for growth claims | REAL |
| KPI-R-06 | Cancelled order value | `SUM(order value)` where `status IN ('canceled','unavailable')` | order | Reported as a leak item, not netted into KPI-R-04 | REAL |
| KPI-R-07 | Delivered order count | `COUNT(DISTINCT order_id)` where `is_realised` | order | Distinct at order level even when the fact is line-level | REAL |
| KPI-R-08 | Average order value (AOV) | `KPI-R-04 / KPI-R-07` | order | Denominator = delivered orders only; state denominator whenever quoted | REAL |
| KPI-R-09 | Active customers (period) | `COUNT(DISTINCT customer_unique_id)` with ≥1 delivered order in period | customer | Identity is `customer_unique_id`, not per-order `customer_id` (A-05) | REAL |
| KPI-R-10 | Revenue per active customer | `KPI-R-04 / KPI-R-09` | customer | Not annualised, not annual; per-period only | REAL |
| KPI-R-11 | Category revenue concentration | `SUM(revenue of top 20% of categories by revenue) / KPI-R-04` | category | Rank descending, cumulative share, cut at `CEIL(0.2 × n_categories)` | REAL |
| KPI-R-12 | Month-over-month revenue growth | `(rev_m − rev_{m−1}) / NULLIF(rev_{m−1},0) × 100` | month | First month in window returns `NULL`; 2016-09..2016-12 excluded (A-02) | REAL |
| KPI-R-13 | Year-over-year revenue growth | `(rev_m − rev_{m−12}) / NULLIF(rev_{m−12},0) × 100` | month | Only computable from 2018-01 onward; earlier months return `NULL`, never 0 | REAL |
| KPI-R-14 | Three-month moving average revenue | `AVG(monthly revenue) OVER (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)` | month | Requires 3 complete months; first two months `NULL` | REAL |

### 2.1 Definition notes — revenue

**Why both R-04 and R-05 exist.** Reporting a single "revenue" number invites the most common analytical error in this dataset: mixing delivered revenue with booked orders and then comparing months. R-04 is the recognition basis used for every headline KPI, chart, and growth statement. R-05 exists only to size the cancellation leak (BQ-R-10) and is never charted as a trend line beside R-04.

**Freight is revenue, not margin.** R-02 is money the customer paid. It is not logistics cost — Olist records no carrier cost. Treating freight revenue as offsetting freight cost would silently fabricate a cost basis, so it is forbidden (A-04).

**Analysis window.** 2017-01-01 → 2018-08-31. 2016-09..2016-12 has too few orders to be a real baseline; 2018-09..2018-10 is a dataset taper, not a business decline. Both boundaries are justified in Phase 2 from monthly density evidence and stored in `meta.parameters` (A-02).

---

## 3. Profitability metrics — all `[MODELLED]` (6)

| ID | Metric | Formula | Grain | Rules & exclusions | Provenance |
|---|---|---|---|---|---|
| KPI-P-01 | Modelled unit cost (COGS) | `price × ext.product_cost.cost_ratio` | order line | `cost_ratio` per category, three scenarios: low / central / high (A-21) | MODELLED |
| KPI-P-02 | Modelled gross profit | `SUM(price − modelled COGS)` where `is_realised` | order line | On item sales basis; freight excluded from both sides | MODELLED |
| KPI-P-03 | Modelled gross margin % | `KPI-P-02 / NULLIF(KPI-R-01,0) × 100` | order line → category/region/segment | Margin on item sales, **not** on order value. State the basis every time | MODELLED |
| KPI-P-04 | Modelled margin sensitivity band | `MIN(margin%) … MAX(margin%)` across the three cost scenarios | category / region | Reported as a range with scenario labels, never as a point estimate | MODELLED |
| KPI-P-05 | Modelled profit per customer | `SUM(modelled GP) / COUNT(DISTINCT customer_unique_id)` | customer / segment | Segment membership from KPI-C-14; no double counting across segments | MODELLED |
| KPI-P-06 | Delivered logistics cost | Not computable — no carrier cost, only customer-paid freight | — | **Blocked.** Freight revenue must never be presented as cost | BLOCKED |

### 3.1 Definition notes — profitability

**The margin basis is a decision, not an accident.** Margin is computed on item sales (`price`), excluding freight, because freight is a pass-through charge whose true cost is unknown. Including freight in the numerator while having no freight cost in the denominator would inflate margin in exactly the regions with the highest shipping charges.

**Why sensitivity, not a single number.** A point-estimate margin built on invented COGS is a fake fact. A range across three documented cost assumptions is a real analytical statement: *"this category is margin-fragile at any assumption above 0.70"* is defensible; *"this category has 38% margin"* is not.

**Model provenance.** `ext.product_cost` stores `cost_ratio`, `is_synthetic = true`, `assumption_source`, `assumption_version`. `ext.product_cost` rows are category-level, joined to products via `dim_product`, and every aggregation over them must be badged.

**What would unblock KPI-P-06.** A carrier invoice or logistics cost table with `order_id` + `freight_cost`. Until then it stays blocked — a documented gap, not a modelled guess (BQ-X-01).

---

## 4. Customer metrics (15)

| ID | Metric | Formula | Grain | Rules & exclusions | Provenance |
|---|---|---|---|---|---|
| KPI-C-01 | New customers | `COUNT(DISTINCT customer_unique_id)` whose first delivered order falls in period | customer | First order determined over the full analysis window, not per month | REAL |
| KPI-C-02 | New-customer revenue share | `revenue from customers whose first order is in period / KPI-R-04` | month | Same window rule as C-01 | REAL |
| KPI-C-03 | Repeat-purchase rate | `customers with ≥2 delivered orders / customers with ≥1 delivered order` | customer | All-time within window; one purchase ≠ repeat | REAL |
| KPI-C-04 | Purchase frequency | `KPI-R-07 / KPI-R-09` | customer | Mean, not median; median reported alongside in Phase 6 | REAL |
| KPI-C-05 | Median inter-purchase interval | `PERCENTILE_CONT(0.5)` of days between consecutive delivered orders | customer-order pair | Only customers with ≥2 orders; per-customer averages not used | REAL |
| KPI-C-06 | Second-order conversion within 90 days | `customers with 2nd delivered order ≤90 days after 1st / customers whose 1st order is ≥90 days before window end` | customer | **Maturity guard in the denominator** — recent acquirers excluded, not counted as failures | REAL |
| KPI-C-07 | Cohort size | `COUNT(DISTINCT customer_unique_id)` with first delivered order in cohort month | cohort month | Cohorts below the minimum size threshold are flagged, not deleted (A-15) | REAL |
| KPI-C-08 | Cohort retention rate, month *n* | `customers in cohort with ≥1 delivered order in month n / KPI-C-07` | cohort × month index | `n = 0` is 100% by construction; **immature cells = `NULL`, never 0** (A-16) | PROXY |
| KPI-C-09 | Lapse rate (churn proxy) | `customers whose last delivered order is >180 days before snapshot / customers with ≥1 delivered order` | customer | A proxy, not churn: the data cannot distinguish lapsed from never-returning | PROXY |
| KPI-C-10 | RFM — Recency | `snapshot_date − MAX(order_purchase_timestamp)` in days | customer | Snapshot fixed at `MAX(purchase) + 1 day`; never `CURRENT_DATE` (A-12) | REAL |
| KPI-C-11 | RFM — Frequency | `COUNT(DISTINCT order_id)` where `is_realised` | customer | Delivered orders only; cancellations do not count as loyalty | REAL |
| KPI-C-12 | RFM — Monetary | `SUM(item value)` where `is_realised` | customer | Item value basis (freight excluded) to align with KPI-P-03 | REAL |
| KPI-C-13 | RFM score | `NTILE(5)` per dimension: R descending (5 = most recent), F and M ascending (5 = best) | customer | Tie rule documented (A-13); ties are pervasive at F = 1 | REAL |
| KPI-C-14 | RFM segment | Deterministic mapping of (R-band, F-band) → 10 named segments (§4.1) | customer | Mutually exclusive; exhaustive; first-match-wins precedence | REAL |
| KPI-C-15 | Segment revenue share | `segment revenue / KPI-R-04` | segment | Shares sum to 100% ± rounding; the unmapped bucket must be empty | REAL |

### 4.1 RFM segment map (deterministic, exhaustive)

Scores are 1–5. Bands: **Active** R4–5, **Cooling** R3, **Lapsing** R2, **Lapsed** R1. Frequency bands: **F1** one-time, **F2** occasional, **F3** repeat, **F4–5** frequent.

| R band | F1 | F2 | F3 | F4–5 |
|---|---|---|---|---|
| **R4–5 Active** | New Customers | Potential Loyalists | Loyal Customers | Champions |
| **R3 Cooling** | Promising | Need Attention | Cooling Loyal | Cooling Loyal |
| **R2 Lapsing** | At Risk | At Risk | At Risk | At Risk |
| **R1 Lapsed** | Lost | Lost | Cannot Lose Them | Cannot Lose Them |

**Design decision:** Monetary score is **not** used to name segments. It is reported *within* each segment (segment × M band) so that segment labels stay interpretable and the mapping stays auditable. A 10-label segment set built from 3 scores would require 125 hand-written combinations — unmaintainable and impossible to defend in an interview. Rationale recorded as A-14.

**Validation invariants (Phase 6 gate):** every customer maps to exactly one segment; segment customer counts sum to the customer base; segment revenue sums to KPI-R-04.

### 4.2 Definition notes — customer

**Acquisition is a proxy and says so.** Olist has no signup date. Cohort assignment uses the first delivered order month (DR-08, A-11). This means a customer who registered in March and first purchased in July is a July cohort member. Every retention chart carries the caption *"cohort = month of first purchase (acquisition proxy)"*.

**Retention denominator is fixed.** Denominator = cohort size at month 0, never re-based to surviving customers. Re-basing flatters every later month and is the most common way retention charts mislead. Rationale: A-17.

**Immature cells are `NULL`.** A cohort acquired in 2018-06 cannot have a month-12 observation. It is stored as `NULL` and rendered as blank, never as `0` (which would read as total churn) and never forward-filled.

**Lapse is not churn.** With a marketplace where most customers buy once, a 180-day no-purchase rule mostly identifies the normal case. C-09 is reported as a *proxy* only, and the report says so.

---

## 5. Funnel metrics — REES46 only (9)

| ID | Metric | Formula | Grain | Rules & exclusions | Provenance |
|---|---|---|---|---|---|
| KPI-F-01 | Sessions | `COUNT(DISTINCT user_session)` | session | Provider-defined session ID; not re-sessionised in the primary metric (A-19) | REAL |
| KPI-F-02 | Identified users | `COUNT(DISTINCT user_id)` | user | Anonymous traffic is invisible — every event carries a `user_id`. Not "unique visitors" | REAL |
| KPI-F-03 | Product-view rate | `sessions with ≥1 view / KPI-F-01` | session | All sessions contain a view by construction; reported to prove the invariant, not as a finding | REAL |
| KPI-F-04 | Add-to-cart rate | `sessions with ≥1 cart / sessions with ≥1 view` | session | Stage-to-stage, not end-to-end | REAL |
| KPI-F-05 | Checkout-initiation rate | **Not computable** | session | **Blocked in Phase 2:** the file has no checkout event and no `remove_from_cart` events, so neither stage nor proxy exists. A proxy would duplicate KPI-F-08's cart→purchase step | BLOCKED |
| KPI-F-06 | Session purchase conversion | `sessions with ≥1 purchase / KPI-F-01` | session | End-to-end. The headline funnel metric | REAL |
| KPI-F-07 | User purchase conversion | `users with ≥1 purchase / KPI-F-02` | user | Answers a different question from F-06; never substituted for it | REAL |
| KPI-F-08 | Stage-to-stage conversion | `stage_n / NULLIF(stage_{n−1}, 0)` for each of S1→S2→S3→S4 | session | Stage counts must be monotonically non-increasing (asserted as a test) | REAL |
| KPI-F-09 | Cart-removal rate | **Not computable** | session | **Blocked in Phase 2:** 0 `remove_from_cart` events measured across 885,129 rows | BLOCKED |

### 5.1 Funnel stage definitions

| Stage | Label | Definition |
|---|---|---|
| S1 | View | Session with ≥1 `view` event |
| S2 | Add to cart | Session with ≥1 `cart` event |
| S3 | Purchase | Session with ≥1 `purchase` event |
| — | Checkout | **Not observable.** No checkout event and no `remove_from_cart` events exist in the file. The stage is removed, not proxied (Phase 2 finding F3) |

### 5.2 Definition notes — funnel

**The brief asked for five stages; the data supports three.** Phase 2 measured the file: it contains `view`, `cart` and `purchase` only — no checkout event and **zero** `remove_from_cart` events. A checkout proxy was planned, but with no removal signal it collapses into the cart→purchase step already measured by KPI-F-08, so it was removed rather than dressed up. The funnel is `view → cart → purchase` (measured: 8.45% of view sessions add to cart; 58.99% of cart sessions purchase; 4.98% end-to-end), and that structure is stated on the dashboard canvas and in `docs/12_funnel_methodology.md`.

**Correction recorded in Phase 7 (A-54).** The sentence above that "all sessions contain a view by construction" is false in this file: **2,038 sessions (0.42%)** hold cart or purchase events with no view, so the view stage is **488,360 of 490,398 = 99.584%**. Measured end-to-end conversion is 4.964% of all sessions (4.985% of view sessions — the figure quoted above). The KPI definitions themselves are unchanged; only this note was wrong. See `docs/12_funnel_methodology.md`.

**No revenue in this pillar.** REES46 purchase events carry a product `price` but no order value, quantity, or currency guarantee. Any revenue, AOV, or margin figure derived from it would be fabricated. Funnel metrics are volume-only, permanently (DR-05, A-20).

**Session vs user conversion are both reported.** Session conversion diagnoses experience friction; user conversion diagnoses traffic and loyalty. Presenting one as "the" conversion rate without stating which is a defect.

---

## 6. Discount & promotion metrics (7)

| ID | Metric | Formula | Grain | Rules & exclusions | Provenance |
|---|---|---|---|---|---|
| KPI-D-01 | Price index | `price / NULLIF(median(price) of same product over trailing 90 days, 0)` | order line | Trailing window excludes the current order; if history is insufficient, falls back to the product's all-time median and sets `price_index_fallback = true` (A-23) | PROXY |
| KPI-D-02 | Discount-depth proxy | `1 − KPI-D-01` | order line | Only meaningful when < 1; positive values mean a premium to median and are kept, not clipped | PROXY |
| KPI-D-03 | Discount band | `CASE` on `ext.discount_register.discount_pct`: `0`, `1–10`, `11–20`, `21–30`, `>30` | order line | Bands from the **synthetic** register; never described as recorded discounts | MODELLED |
| KPI-D-04 | Discounted-order share | `orders with any modelled discount / KPI-R-07` | order | Modelled only; not comparable to a real promotional calendar | MODELLED |
| KPI-D-05 | Volume & revenue by band | `COUNT(DISTINCT order_id)`, `SUM(item value)` grouped by KPI-D-03 | band | Revenue is real; the band it is grouped by is modelled — the whole figure is badged | MODELLED |
| KPI-D-06 | Modelled margin by band | `KPI-P-03` grouped by KPI-D-03 | band | Carries both modelled inputs (COGS and discount) | MODELLED |
| KPI-D-07 | Installment-mix AOV | `KPI-R-08` grouped by `max_installments` band (`1`, `2–3`, `4–6`, `7–12`) | order | Real field; association only, no causal claim about financing | REAL |

### 6.1 Definition notes — discount

**Three discount treatments exist and must never be confused:**

1. **Real proxy (D-01, D-02):** relative price position against the product's own trailing median. Real data, derived construct, labelled a proxy.
2. **Real lever (D-07):** installments, an actual recorded field, analysed as an association with order value.
3. **Synthetic register (D-03..D-06):** a labelled scenario proving the band methodology end to end.

**No causal language is permitted anywhere.** The dataset has no experiment, no variant, no promotion calendar, and no randomization. Permitted wording: *"is associated with"*, *"coincides with"*, *"the modelled scenario implies"*. Forbidden: *"discounts drove"*, *"caused"*, *"increased sales by"*. Rationale and the design that *would* support causality: `docs/09_causality_statement.md`, A-25.

**Simpson's paradox guard.** Band comparisons must be checked for category-mix shift before any band-level conclusion is drawn; a `mix_shift_check` column is carried in `mart.discount_band_summary` (A-24).

---

## 7. Provenance summary

| Provenance | Count | KPI IDs |
|---|---|---|
| REAL | 35 | R-01..R-14, C-01..C-07, C-10..C-15, F-01..F-04, F-06..F-08, D-07 |
| PROXY | 4 | C-08, C-09, D-01, D-02 |
| MODELLED | 9 | P-01..P-05, D-03..D-06 |
| BLOCKED | 3 | P-06, F-05, F-09 |
| **Total** | **51** | — |

**Rule:** the MODELLED and BLOCKED counts may never silently decrease. If a KPI moves from MODELLED to REAL, that requires a new data source and a Decision Register entry.

---

## 8. Verification status — Phase 2 outcome

All 51 metrics were verified empirically against the loaded files. 48 are computable; **3 are
defined as blocked by measurement, not by guesswork** (P-06 logistics cost, F-05 checkout, F-09
cart removal). Full evidence and per-KPI verdicts: `docs/06_feasibility_lock.md`.

Headline measured facts that every report must respect:

| Fact | Value |
|---|---|
| Delivered orders in scope | 96,478 of 99,441 (97.02%) |
| Repeat-purchase rate | **2.91%** (2,801 of 96,096 customers) |
| Payment-to-item reconciliation | 99.61% within ±0.01 |
| Order lines without a category | 1.42% → `unknown` |
| Analysis window | 2017-01-01 → 2018-08-31 (4 months under 100 orders excluded) |
| REES46 period (measured) | 2020-09-24 → 2021-02-28, not the publisher's Oct 2019–Feb 2020 |
| REES46 funnel stages | 3 observable (`view`, `cart`, `purchase`) |

Originally open verification questions (all now settled; retained for traceability):

| # | Question to settle in Phase 2 | Affects |
|---|---|---|
| V-01 | Does `order_items` have exactly one unit per line, or can `order_item_id` repeat a product with quantity > 1? | R-01, C-11 |
| V-02 | Do payments reconcile to item value + freight per order, and what is the divergence distribution? | R-03, R-05 |
| V-03 | What share of orders lack `order_delivered_customer_date` while status = delivered? | R-04, C-08 |
| V-04 | Are there zero or negative `price` values, and how many? | R-01, D-01 |
| V-05 | What share of `product_category_name` is null? | R-11, P-02 |
| V-06 | What share of REES46 events have null `category_code` / `brand`? | F-04, F-06 |
| V-07 | Do duplicate events exist at the same `(user_id, session, product, type, time)` key? | F-01, F-06 |
| V-08 | What is the observed repeat-purchase rate (expectation: very low)? | C-03, C-09 |
| V-09 | Is the 2017-11 order spike real or a data artefact? | R-12, R-14 |
| V-10 | What is the density at the 2016 and 2018 boundaries (confirming the analysis window)? | All time metrics |

---

## 9. Change log

| Date | Version | Change | Reason |
|---|---|---|---|
| 2026-11-09 | 1.0 | Created: 51 KPIs across 5 pillars, provenance-tagged, all `UNVERIFIED` | Phase 1 deliverable |
| 2026-11-09 | 1.1 | F-05 and F-09 → `BLOCKED`; funnel reduced to 3 stages; provenance counts 35/4/9/3 | Phase 2 measurement (findings F2, F3) |
