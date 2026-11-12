# Feasibility Lock — Phase 2

| Field | Value |
|---|---|
| Document | `docs/06_feasibility_lock.md` |
| Version | 1.0 (Phase 2 deliverable) — **locked** |
| Date | 2026-11-09 |
| Evidence | `reports/01_profiling_report.md`, `reports/profiling_stats.csv`, `data/raw/_manifest.json` |
| Related | `02_kpi_dictionary.md`, `04_data_requirements.md`, `03_assumptions_log.md` |

**What "locked" means.** Every one of the 51 KPIs now has a verdict based on measured data, not on documentation. A verdict can be upgraded later only with new evidence (a new data source), recorded as a Decision Register entry. Downgrades are always allowed and never need justification.

---

## 1. Verdict vocabulary

| Verdict | Meaning | Downstream consequence |
|---|---|---|
| **FEASIBLE** | Computable from real data; grain, keys and domains verified | Build it |
| **FEASIBLE (PROXY)** | Computable, but substitutes for a construct the data does not record | Build it, label it a proxy everywhere |
| **FEASIBLE (MODELLED)** | Computable only with the badged synthetic extension | Build it, badge it `[MODELLED]` |
| **AT RISK** | Field exists but the signal is too thin for the intended analysis; may degrade to a caveat | Build with a measured fallback rate and a stated caveat |
| **BLOCKED** | Cannot be computed. Reported as a limitation | Do not build; do not approximate |

---

## 2. Environment as verified

| Item | Verified value |
|---|---|
| PostgreSQL | 16.15, container `ecommerce_bi_pg`, port 5433, healthy |
| Python | 3.11.7 in `.venv`; pandas 3.1.1, psycopg 3.3.8, SQLAlchemy 2.1.8 |
| Olist rows loaded | orders 99,441 · items 112,650 · payments 103,886 · reviews 99,224 · customers 99,441 · products 32,951 · sellers 3,095 · geolocation 1,000,163 · categories 71 |
| REES46 rows loaded | 885,129 events · 490,398 sessions · 407,283 users |
| Olist dates | 2016-09-04 → 2018-10-17 |
| REES46 dates | **2020-09-24 → 2021-02-28** (publisher describes Oct 2019 – Feb 2020) |
| File integrity | 10/10 checksummed in `data/raw/_manifest.json`; gzip read clean to EOF |

**Count reconciliation: 10/10 tables match measured source record counts.** The only initial
"mismatch" was against my own Phase 1 expectation for reviews (104,162), which came from a
secondary source that counted physical lines; the file contains quoted newlines, so `wc -l`
≠ record count. Corrected in `04_data_requirements.md` §1 and `03_assumptions_log.md` A-47.

---

## 3. Summary

| Verdict | Count | KPIs |
|---|---|---|
| FEASIBLE | 35 | R-01..R-14, C-01..C-07, C-10..C-15, F-01..F-04, F-06..F-08, D-07 |
| FEASIBLE (PROXY) | 4 | C-08, C-09, D-01, D-02 |
| FEASIBLE (MODELLED) | 9 | P-01..P-05, D-03..D-06 |
| BLOCKED | 3 | P-06, F-05, F-09 |
| **Total** | **51** | |

*Of the 4 proxy KPIs, two (D-01, D-02) carry an additional **AT RISK** flag: the price-index signal
may be too thin to support the discount-proxy analysis, and Phase 5 must report the fallback share
before any D-02 conclusion is drawn. Counts sum to 51 exactly as in `02_kpi_dictionary.md` §7.*

---

## 4. Per-KPI verdicts

### 4.1 Revenue & commercial (14)

| KPI | Verdict | Evidence |
|---|---|---|
| KPI-R-01 Gross item sales | FEASIBLE | 112,650 lines, 0 non-positive prices (V-04), 0 unparseable (V-04d) |
| KPI-R-02 Freight collected | FEASIBLE | 0 negative freight (V-04b); 383 zero-freight lines (0.34%) retained and flagged |
| KPI-R-03 Gross order value | FEASIBLE | Grain unique on (order_id, order_item_id) (V-11b) |
| KPI-R-04 Delivered net revenue | FEASIBLE | 96,478 delivered orders (97.02%); only 8 lack a delivery date (V-03) |
| KPI-R-05 Booked order value | FEASIBLE | Status domain confirmed: 8 values, delivered dominant (V-15) |
| KPI-R-06 Cancelled order value | FEASIBLE | canceled 625 + unavailable 609 orders measured |
| KPI-R-07 Delivered order count | FEASIBLE | order_id unique in orders (V-11a) |
| KPI-R-08 AOV | FEASIBLE | Both inputs verified; denominator stated |
| KPI-R-09 Active customers | FEASIBLE | 96,096 distinct persons from 99,441 rows (IDENT) |
| KPI-R-10 Revenue per active customer | FEASIBLE | As R-04 and R-09 |
| KPI-R-11 Category concentration | FEASIBLE | 73 categories, 1.42% of lines uncategorised → `unknown` (V-05) |
| KPI-R-12 MoM growth | FEASIBLE | 4 months under 100 orders identified for exclusion (V-10b) |
| KPI-R-13 YoY growth | FEASIBLE | 21 months of history; first YoY month = 2018-01 |
| KPI-R-14 3-month moving average | FEASIBLE | Two leading months return `NULL` by rule |

### 4.2 Profitability (6)

| KPI | Verdict | Evidence |
|---|---|---|
| KPI-P-01 Modelled COGS | FEASIBLE (MODELLED) | Requires `ext.product_cost`; category coverage 98.2% real + `unknown` |
| KPI-P-02 Modelled gross profit | FEASIBLE (MODELLED) | As P-01 |
| KPI-P-03 Modelled gross margin % | FEASIBLE (MODELLED) | Item-sales basis; freight excluded (A-31) |
| KPI-P-04 Margin sensitivity band | FEASIBLE (MODELLED) | Three scenarios defined in A-21 |
| KPI-P-05 Modelled profit per customer | FEASIBLE (MODELLED) | Depends on segment assignment (C-14) |
| KPI-P-06 Delivered logistics cost | **BLOCKED** | No carrier cost field exists; freight is customer revenue, not cost (G-09) |

### 4.3 Customer (15)

| KPI | Verdict | Evidence |
|---|---|---|
| KPI-C-01 New customers | FEASIBLE | First-order month derivable from 96,096 persons × 96,478 delivered orders |
| KPI-C-02 New-customer revenue share | FEASIBLE | As C-01 |
| KPI-C-03 Repeat-purchase rate | FEASIBLE | **Measured 2.91%** (2,801 / 96,096) — sparse but real (V-08) |
| KPI-C-04 Purchase frequency | FEASIBLE | Mean 1.004 delivered orders per customer by construction of the above |
| KPI-C-05 Median inter-purchase interval | FEASIBLE | Computable for the 2,801 repeaters only; n is small and stated |
| KPI-C-06 Second-order conversion ≤90d | FEASIBLE | Maturity guard required because the window ends 2018-08-31 |
| KPI-C-07 Cohort size | FEASIBLE | Cohort = month of first delivered order; 20 usable months |
| KPI-C-08 Cohort retention M*n* | FEASIBLE (PROXY) | Acquisition proxy required (A-11); **signal is thin** — expect most cells 0–1% after M1 |
| KPI-C-09 Lapse rate | FEASIBLE (PROXY) | 180-day rule on a 2.91%-repeat base: most cells are "lapsed" by definition; must be reported as a proxy, never as churn |
| KPI-C-10 RFM Recency | FEASIBLE | Snapshot = max purchase timestamp + 1 day = 2018-10-18 |
| KPI-C-11 RFM Frequency | FEASIBLE | 96.9% of customers score F=1 → tie handling is critical (A-13) |
| KPI-C-12 RFM Monetary | FEASIBLE | Item value sums verified |
| KPI-C-13 RFM score | FEASIBLE | NTILE ties documented; consider threshold alternative and state the choice |
| KPI-C-14 RFM segment | FEASIBLE | 10-label (R,F) map; Monetary reported within segments |
| KPI-C-15 Segment revenue share | FEASIBLE | Shares must sum to 100% ± rounding |

### 4.4 Funnel (9) — REES46, 2020-09-24 → 2021-02-28

| KPI | Verdict | Evidence |
|---|---|---|
| KPI-F-01 Sessions | FEASIBLE | 490,398 distinct `user_session` |
| KPI-F-02 Identified users | FEASIBLE | 407,283 distinct `user_id`; no anonymous traffic exists (A-18) |
| KPI-F-03 Product-view rate | FEASIBLE | 488,360 of 490,398 sessions contain a view; **2,038 do not** — see §5 finding F5 |
| KPI-F-04 Add-to-cart rate | FEASIBLE | 41,270 cart sessions (8.45% of view sessions) |
| KPI-F-05 Checkout-initiation rate | **BLOCKED** | No checkout event and no `remove_from_cart` event; proxy degenerates to F-08's cart→purchase step |
| KPI-F-06 Session purchase conversion | FEASIBLE | 24,344 purchase sessions = **4.98%** end-to-end |
| KPI-F-07 User purchase conversion | FEASIBLE | Computable at user grain from 407,283 users |
| KPI-F-08 Stage-to-stage conversion | FEASIBLE | 3 stages only: view → cart (8.45%) → purchase (58.99% of cart) |
| KPI-F-09 Cart-removal rate | **BLOCKED** | **0 `remove_from_cart` events in 885,129 rows** (F-REMOVE) |

### 4.5 Discount & promotion (7)

| KPI | Verdict | Evidence |
|---|---|---|
| KPI-D-01 Price index | **AT RISK (PROXY)** | Requires ≥2 prior orders per product in a 90-day window. 32,951 products over 21 months; a large fallback share is expected. Phase 5 must report `price_index_fallback = true` share before any D-02 analysis |
| KPI-D-02 Discount-depth proxy | **AT RISK (PROXY)** | Inherits D-01's fragility; conclusion validity depends on the fallback share measured in Phase 5 |
| KPI-D-03 Discount band | FEASIBLE (MODELLED) | Synthetic register; band boundaries fixed |
| KPI-D-04 Discounted-order share | FEASIBLE (MODELLED) | As D-03 |
| KPI-D-05 Volume & revenue by band | FEASIBLE (MODELLED) | Revenue real, band modelled → figure badged |
| KPI-D-06 Modelled margin by band | FEASIBLE (MODELLED) | Two modelled inputs stacked; badge and caveat mandatory |
| KPI-D-07 Installment-mix AOV | FEASIBLE | `payment_installments` has 24 distinct values; 103,886 payment rows |

---

## 5. Material findings that change the plan

Each finding is recorded because it alters a Phase 1 assumption. None is silently absorbed.

**F1 — Reviews: 99,224 records, not 104,162.**
104,720 physical lines because review comments contain quoted newlines. `COPY ... CSV` parses
records correctly; `wc -l` does not. *Action:* expectation corrected in `load_raw.py` and
`04_data_requirements.md`; A-47 records the trap. Nothing about the analysis changes.

**F2 — REES46's real period is 2020-09-24 → 2021-02-28, not 2019-10 → 2020-02.**
The publisher's page describes the multi-category Oct 2019 dataset; this electronics file is a
different snapshot. *Action:* A-44 records the measured period; the dashboard page and the
funnel methodology must state 2020-09-24 → 2021-02-28, and DR-11 supersedes DR-09.

**F3 — REES46 contains no `remove_from_cart` events and no checkout event.**
37,346 purchases and 54,035 carts exist, but removal is absent. *Action:* KPI-F-09 →
BLOCKED; KPI-F-05 → BLOCKED (its proxy depended on removal); the funnel is **three stages**
(`view → cart → purchase`), not five and not four. Dashboard page 2 must say so on-canvas.

**F4 — Repeat purchasing is 2.91%.**
2,801 of 96,096 customers ever place a second delivered order. *Action:* retention, RFM and
second-order conversion are all computable but **sparse**; every customer metric must be read
against this base rate. This is a finding about the marketplace, not a defect in the pipeline
(A-33). It also means "Champions" will be a very small segment — the honest headline.

**F5 — 2,038 sessions have no `view` event.**
Funnel stage counting must not assume every session begins at stage 1, or stage-1 counts will
be inconsistent with the denominator. *Action:* stage flags are computed independently per
session, and the funnel denominator is *all sessions*, not *sessions with a view*.

**F6 — Payment reconciliation is 99.61%, not 100%.**
98,276 of 98,665 orders match within ±0.01; 249 orders differ by more than R$1. *Action:*
revenue uses order items, not payments (A-08); the divergence is documented and quantified
rather than averaged away.

**F7 — 1,603 order lines (1.42%) have no product category.**
*Action:* `unknown` dimension member (A-10); category shares must state the uncategorised slice.

---

## 6. Window and data-quality facts used downstream

| Fact | Value | Consequence |
|---|---|---|
| Analysis window | 2017-01-01 → 2018-08-31 | Confirmed: 2016-09, 2016-12, 2018-09, 2018-10 have <100 orders |
| Delivered share | 97.02% (96,478) | Delivered basis loses ~3% of orders by design |
| Cancelled + unavailable | 1,234 orders | Sized as a leak (KPI-R-06) |
| 2017-11 orders | 7,544 vs 4,631 (Oct) / 5,673 (Dec) | Real Black-Friday-shaped spike; **annotate, do not smooth** |
| Duplicate grain keys | 0 across all six key tables | Star schema safe |
| Orphans | 0 across six relationships | FKs enforceable in Phase 4 |
| Geolocation duplication | 52.6 rows per zip prefix (19,015 prefixes) | Centroid per prefix (A-09) |
| Duplicate `review_id` | 814 rows; 547 orders with >1 review | Latest answer per review (A-29) |
| REES46 duplicate events | 655 (0.07%) | Stage-level dedupe (A-19) |
| REES46 null category_code / brand | 26.69% / 23.99% | `unknown` bucket; share stated on charts |
| REES46 price range | 0.22 → 64,771.06 | Unit prices in undocumented currency; **price bands are relative only, never a currency claim** (A-46) |

---

## 7. What this lock changes downstream

| Area | Change |
|---|---|
| `02_kpi_dictionary.md` | F-05 and F-09 → BLOCKED; funnel section rewritten to 3 stages; provenance counts updated |
| `01_business_questions.md` | BQ-F-02/04/08 lose their removal-rate component; amendments logged |
| `04_data_requirements.md` | §1 replaced with measured counts; G-13 added (no removal events) |
| `03_assumptions_log.md` | Ten rows resolved with evidence; A-44..A-47 added |
| Phase 4 | `funnel.fact_sessions` drops `remove_cart_count`; keeps `has_view` because 2,038 sessions lack it |
| Phase 7 | Funnel delivered as 3 stages with an explicit on-canvas limitation; no checkout language |
| Phase 8 | Page 2 title/caption must state period and 3-stage structure |
| Phase 9 | Limitations report cites F2, F3, F4, F6, F7 |

---

## 8. Sign-off checklist

☑ 51/51 KPIs carry a verdict (0 unclassified) ☑ All blocking fields confirmed present, with null
rates ☑ V-01..V-15 executed, results in `reports/01_profiling_report.md` ☑ Failures recorded, not
hidden (F-REMOVE blocks two KPIs) ☑ Analysis window justified from density evidence and stored in
`meta.parameters` ☑ Expected row counts replaced by measured counts with the reviews discrepancy
explained ☑ `_manifest.json` holds SHA-256 for all 10 files ☑ Raw layer loaded and reconciled
10/10 ☑ Governance tables populated (`meta.pipeline_runs`, `meta.table_catalogue`)

**Phase 2 status: complete, with three blocked KPIs carried forward as documented limitations.**

---

## 11. Phase 3 addendum — measured on the built staging layer

All figures below come from `qa.check_results` for the `staging+tests` run (54 assertions,
0 blocking failures), not from the raw profile.

| Item | Measured | Effect on this document |
|---|---|---|
| Price-index fallback | **38.63%** of realised lines (42,565 of 110,197) have no same-product order in the trailing 90-day window and use the all-time median | D-01 and D-02 remain `PROXY`, but the risk is now quantified: 61.37% of lines carry a true in-window reference price. A-23 resolved |
| Events without a session id | **162** of 885,129 (0.018%): 156 view, 6 cart, 0 purchase; quarantined | Funnel stage counts unchanged: 488,360 view / 41,270 cart / 24,344 purchase sessions. These are *stage* counts, not the session total — total sessions is **490,398** (corrected in Phase 4, `DQ-funnel_sessions-01`) |
| Exact duplicate events | **655** removed on the dedupe key | Matches the Phase 2 count; 655 + 162 = 817 rows between raw and staging |
| Payment records with 0 installments | **2** of 103,886; **0** NULL installments | Installment KPIs must filter `installments >= 1` (A-48) |
| Realised order lines in scope | **110,197** of 112,650 (97.82%) | Consistent with the 97.02% delivered-order share |
| Payments vs items+freight | 96,178 of 96,478 realised orders (99.69%) within 0.01 | Confirms A-08 at staging grain |
| Customers | 96,096 unique persons across 99,441 rows | Confirms A-05 |

No KPI verdict changes. Two verdicts (D-01, D-02) move from unquantified risk to quantified risk.

---

## 12. Phase 4 addendum — measured on the built star schemas

Everything below was read back from `warehouse.*` / `funnel.*` after the build, not
copied from the load scripts.

| Item | Measured | Effect on this document |
|---|---|---|
| Conformed `dim_date` | **1,639** consecutive days, 2016-09-04 → 2021-02-28, no gaps | One calendar serves both stars (A-50). Coverage of both periods asserted by `DQ-dim_date-03` |
| `dim_customer` | **96,096** rows, one per `customer_unique_id` | Confirms A-05 at star grain |
| `fact_sales` | **112,650** lines; `gross_line_value` = 15,843,553.24 | Matches `stg.order_items` to the cent (`DQ-fact_sales-03`), so no line was lost or fanned out by the dimension joins |
| Realised lines with a price index | **110,197** of 110,197, 0 missing | The 38.63% PROXY fallback is a property of the index, not of the load (`DQ-fact_sales-04`) |
| `fact_payments` | **103,886** records; 16,008,872.12 | Payments are 1.04 per order on average, which is why they are a separate fact |
| `fact_reviews` | **98,410** reviews; mean 4.0888 | Matches staging mean exactly (`DQ-fact_reviews-01`) |
| `funnel.dim_product` | **53,452** products observed in events | Larger than Olist's 32,951 — different catalogue, separate id space (ADR-0001) |
| `fact_funnel_events` | **884,312** events: 792,943 view / 54,026 cart / 37,343 purchase | Equals staging exactly, per type (`DQ-funnel_events-02`) |
| `fact_funnel_sessions` | **490,398** sessions; sum(`event_count`) = 884,312 | Every event belongs to exactly one session; the 3-stage funnel is preserved (24,344 ≤ 41,270 ≤ 488,360) |
| Average events per session | **1.80** | Sessions are short; conversion analysis must be session-level, not per-event |
| Synthetic rows in `warehouse`/`funnel` | **0** | ADR-0002 boundary held by CHECK plus assertion (`DQ-recon-02`) |

No KPI verdict changes. The funnel stage counts already locked in §11 stand; only the
session-total label was corrected (490,398 total, of which 488,360 viewed).

---

## 13. Phase 5 addendum — revenue, profitability, discount marts

Measured on the built mart layer (window 2017-01-01 → 2018-08-31), read back from
`mart.*`, with all modelled rows badged.

| Item | Measured | Effect on this document |
|---|---|---|
| Delivered net revenue (KPI-R-04) | **15,373,120.01** across 96,211 delivered orders in 20 months | R-04 is now a stored, reconciled mart figure |
| Monthly revenue range | 127,482.37 (2017-01) → 1,153,364.20 (2017-11) | Growth narrative is available from `mart.revenue_monthly`; Nov 2017 is the peak month and no cause is claimed |
| AOV (R-08) | 159.79 weighted; monthly AOV declines 169.98 → 155.17 | Revenue growth is order-driven, not basket-driven |
| Category concentration (R-11) | top 20% of categories (15 of 74) = **76.33%** of item revenue; largest (Health Beauty) = 9.33% | High but not single-category dependent |
| Regional mix | SP 38.36% of revenue (4.50% late), RJ 13.29% (12.15% late) | Delivery quality varies materially by state — a Phase 9 candidate, quantified here |
| Cancellation leak (R-06) | 0.65% of order value; a further ~2.0% sits in in-flight statuses | Confirms R-06 stays a leak item, never netted into R-04 |
| Installment association (D-07) | AOV 120.21 (1x) → 135.40 (2–3) → 181.83 (4–6) → 332.82 (7–12) → 414.31 (13+) | Monotonic association on a real field; A-25 still forbids causal wording |
| Modelled margin (P-01..P-04) | 45.00% / 35.00% / 25.00% at low / central / high cost, **identical across categories** | P-04 is published as a range; no category margin ranking is possible, and none is produced |
| Discount mix shift (A-24) | 0.0112–0.0762, all below the 0.10 flag | A-24 resolved as a delivered mechanism; bands are compositionally similar **for the synthetic register** |
| Mart reconciliation | 15 assertions equal to the star to the cent; three dimension marts all land on 13,181,027.13 | Gate met: all mart totals reconcile to source |

KPI verdicts unchanged. KPI-P-06 stays `BLOCKED` — the modelled band is not a
substitute for carrier cost, and the marts make that boundary explicit.

---

## 14. Phase 6 addendum — customer analytics

Measured on the built customer layer (base = 93,104 customers with a delivered order in
the window; snapshot 2018-10-18).

| Item | Measured | Effect on this document |
|---|---|---|
| Base population | **93,104** customers of 96,096 all-time | Window-bounded, so segment revenue reconciles to KPI-R-04 exactly (A-53) |
| Repeat-purchase rate (C-03) | **3.00%** | This is a single-purchase marketplace; any loyalty narrative must start here |
| Purchase frequency (C-04) | **1.03** orders per customer | Confirms the repeat rate from a second angle |
| Median inter-purchase interval (C-05) | **29 days** (repeat buyers only) | Short gaps among the small repeat tail |
| Second order within 90 days (C-06) | **2.28%** of 75,448 eligible | Maturity-guarded denominator; recent acquirers excluded, not failed |
| Lapse proxy (C-09) | **70.78%** | Reported as a proxy: the data cannot separate lapsed from never-returning |
| F=1 share (A-13) | **97.00%** | Matches the 96.9% prediction; drove the tie-rule defect and its fix |
| Segment structure (C-14) | New Customers 53.70% of customers / 52.28% of revenue; Champions 9 customers / 0.05% | The "pyramid" is flat because the base is single-purchase; low-count segments are tails, not targets |
| Cohort retention (C-08) | month-1 0.18–0.72% across cohorts (NULL for the last, whose month 1 is past the window) | Point-in-time activity, **not** cumulative survival; must never be labelled churn |
| Immature cells | **78** NULL of 260 grid cells | A-16 demonstrated; zero would have read as total churn at the recent edge |
| Small cohorts (A-15) | 0 of 20 below 30 customers | Guard present but inert — stated, not implied |

No KPI verdict changes. Two assumptions moved from `VERIFY` to `RESOLVED` (A-13, A-15),
and A-41 is the only remaining verification, due in Phase 10.

---

## 15. Phase 7 addendum — funnel and event analytics

Measured on the built funnel layer (REES46, 2020-09-24 → 2021-02-28, 158 days,
884,312 deduplicated events).

| Item | Measured | Effect on this document |
|---|---|---|
| Sessions (F-01) | **490,398** | Denominator of the funnel, including 2,038 sessions with no view |
| Identified users (F-02) | **407,237** | 46 fewer than the 407,283 in the raw file: those users appear **only** in the 162 session-less events quarantined by A-49. 0.011%, stated not rounded |
| View stage | **488,360 = 99.584%** | The Phase 1 note "all sessions contain a view by construction" is wrong (F5, A-54) |
| Add to cart | **41,270 = 8.451%** of view sessions | Matches the Phase 2 figure |
| Cart → purchase | **24,344 = 58.987%** | 41% of cart sessions end with no purchase **in that session**; not "abandonment" — no removal or recovery signal exists |
| Session conversion (F-06) | **4.964%** of all sessions (**4.985%** of view sessions) | The 4.98% quoted in Phase 2 used view sessions as denominator; both are now labelled |
| User conversion (F-07) | **5.231%** (21,304 users) | Different question from F-06 and never substituted for it |
| Prior-purchase sessions (A-56) | 2.18% of sessions, **24.34%** conversion vs **4.53%** | Within-file proxy; 214 multi-user sessions excluded and counted |
| Price bands (A-57) | cart rate 6.92% → 13.37%, purchase 4.57% → 6.76% from Q1 to Q5 | Relative quintiles in an undocumented currency (A-46): association only |
| Session depth | 71.3% one event (0.48% purchase) → 21+ events (49.15%) | Engagement/conversion association; reverse causality equally plausible |
| Category coverage | 108 categories; `unknown` is the largest at 149,995 of 506,606 pairs (29.6%) | No category ranking may omit the unknown slice |
| One category above 100% | `computers.peripherals.vr` at 125% cart→purchase (4 carts, 5 purchases) | A purchase without a cart event exists, so per-category ratios are not capped; asserted as explained, never clipped |

No KPI verdict changes: F-05 and F-09 remain BLOCKED and are named on the scorecard row.
Five assumptions were added (A-54 RESOLVED, A-55..A-58 DECIDED).

---

## 16. Phase 8 addendum — semantic layer

Power BI Desktop is not installed on this machine, so the model and the DAX library are
specifications, not an executed report. The reconciliation harness runs and is the evidence
that exists; the DAX half of the gate stays open (A-60).

| Item | Measured | Effect on this document |
|---|---|---|
| Reconciliations | **16**, all at zero variance | 6 recomputed from the facts (`path=star`), 10 re-aggregated from marts |
| Governance table | `mart.bi_reconciliation` | Baseline, recomputed value, variance, tolerance, DAX text and status per measure |
| Defect found by check `R-06` | Leak twin returned **2.62%** against a governed **0.65%** | The twin used "not delivered", which includes seven in-flight statuses; the KPI is canceled + unavailable (`status_group = 'lost'`) |
| Defect found by check `P-01` | COGS differed by **6 cents** | The mart rounds per row, so the measure must `ROUND` inside `SUMX`; rounding the total is not equivalent |
| Measure library | `powerbi/measures.dax` | Six folders; the run report prints the exact count |
| Calendars | Two, unrelated (`A-59`) | The funnel page cannot be sliced by a sales date |
| Blocked KPIs | 2, surfaced as a card | A missing metric reads as zero unless it is labelled |

No KPI verdict changes. A-59 DECIDED, A-60 VERIFY.

---

## 17. Phase 9 addendum — insight synthesis

Every published number is now a row, not a sentence: `mart.insight_claim` holds the claim,
its value, its provenance tag, the object it comes from and the query that regenerates it.

| Item | Measured | Effect on this document |
|---|---|---|
| Claims | **25**, all reproducing exactly | Runner re-executes each claim's `source_sql`; a mismatch fails the build |
| Provenance mix | REAL 21, MODELLED 3, BLOCKED 1 | The modelled margin band and the two blocked KPIs are labelled at sentence level, not just page level |
| Findings / recommendations | 5 / 3 | Meets charter §9 (≤5 findings, 3 prioritised recommendations) |
| Traceability | **0** untraced numeric paragraphs | Every numeric sentence carries a resolvable `[C-xx]` (A-61) |
| Checker defect found | 10 lines flagged, 9 of them wrap artefacts | The checker now evaluates paragraphs and ignores identifiers like KPI-P-06; one genuinely untraced header was rewritten |
| Recommendations | evidence-linked, no predictions | A-62: no recommendation may forecast an outcome |

No KPI verdict changes in this phase. The executive report is `reports/08_executive_report.md`;
limitations are `reports/09_data_limitations.md`; method narrative is `docs/15_case_studies.md`.

---

## 18. Phase 10 addendum — hardening and reproduction

A clean clone was executed, not asserted: fresh `git clone`, fresh virtualenv, empty database in the
same container, data restored and verified by sha256 against the committed manifest.

| Item | Measured | Effect on this document |
|---|---|---|
| Checksums | 10/10 match `_manifest.json` | The reproduction starts from verified bytes, not from whatever was on disk |
| Stages | 9/9 exit 0 via `run_all` | One command replaces nine; a failure stops the chain instead of being masked |
| Tests on the clone | 65/65 pass | The gates do not depend on state left behind by earlier phases |
| Claims on the clone | 25/25 reproduce, 0 untraced | Traceability survives a rebuild, which is the only test that matters for it |
| Defect found | `run_customers` owned `19_dq_funnel_marts` and died on `mart.funnel_summary` | Stage ownership corrected; visible only on a database that had never run the funnel |
| Non-blocking DQ warning | `DQ-pay-04`: 2 payment rows with `payment_installments < 1` | Source-data artefact, severity warning, does not gate the build; recorded rather than suppressed |

No KPI verdict changes. `A-41` (clean-clone reproduction) moves to RESOLVED with the log at
`reports/11_clean_clone_log.md`; `A-60` (DAX never executed) remains open because no DAX engine
is installed here.
