# Assumptions Log (living document)

| Field | Value |
|---|---|
| Document | `docs/03_assumptions_log.md` |
| Version | 1.1 (Phase 2) — **living**, updated every phase |
| Date | 2026-11-09 |
| Owner | Project author |

**Purpose.** Every non-obvious interpretive choice is recorded with its rationale, the impact if it
is wrong, and how it was (or will be) verified. An assumption not in this log is an undocumented
guess, and undocumented guesses make BI work indefensible.

**Status values:** `DECIDED` (frozen, argued) · `VERIFY` (must be tested in a named phase) ·
`RESOLVED` (verified — evidence cited) · `SUPERSEDED` (replaced; row kept).

**Phase 2 outcome:** 11 assumptions resolved with evidence, 2 superseded, 4 added from measurement.
Every `RESOLVED` row cites the check ID in `reports/01_profiling_report.md`.

---

## 1. Dataset and scope assumptions

| ID | Assumption | Rationale | Impact if wrong | Status | Evidence |
|---|---|---|---|---|---|
| A-01 | Olist is a marketplace snapshot suitable for commercial analysis, not a complete P&L | Only public dataset with real orders, items, prices, freight, geography, reviews over 2+ years | Commercial findings unrepresentative of the retailer's true economics | DECIDED | — |
| A-02 | Analysis window is 2017-01-01 → 2018-08-31 | Thin boundaries distort trends | Trend/growth statements include artefactual swings | **RESOLVED** | V-10b: exactly 4 months <100 orders — 2016-09 (4), 2016-12, 2018-09, 2018-10. Window confirmed |
| A-03 | "Realised" = `order_status = 'delivered'` | Revenue recognition follows delivery; delivery timestamp exists | Headline revenue overstated | **RESOLVED** | V-15: 96,478 delivered (97.02%); 8 statuses, all expected |
| A-04 | Freight is customer revenue, never a cost offset | Only the charge is recorded, not the carrier cost | Presenting freight as cost would fabricate a margin | DECIDED | — |
| A-05 | Identity is `customer_unique_id`; `customer_id` is order-scoped | Each order gets a new `customer_id` | Duplicate "new customers"; retention collapse | **RESOLVED** | IDENT: 99,441 rows / 96,096 persons |
| A-06 | One `order_items` row = one unit | No quantity column; repeats appear as separate `order_item_id` | Unit economics wrong | **RESOLVED** | V-01: 7,088 (order,product) pairs span multiple lines, each with a distinct `order_item_id` |
| A-26 | Money is nominal BRL; no inflation adjustment | No deflator applied; 21-month window | Real-terms growth differs | DECIDED | — |
| A-27 | Marketplace perspective aggregating many sellers | Orders belong to the marketplace | Category conclusions may not hold for one seller | DECIDED | — |

---

## 2. Data-quality assumptions

| ID | Assumption | Rationale | Impact if wrong | Status | Evidence |
|---|---|---|---|---|---|
| A-07 | Cancelled/unavailable orders are retained with `is_realised = false` | Deleting them destroys the leak analysis | Reports lose KPI-R-06 and hide data loss | DECIDED | — |
| A-08 | Payments reconcile to item value + freight within a documented tolerance | Payments may include adjustments or multi-method splits | Revenue basis ambiguous | **RESOLVED** | V-02: 98,276/98,665 orders (99.61%) within ±0.01; 249 orders differ by >R$1; median diff R$0.00 |
| A-09 | Geolocation deduplicated to one centroid per `zip_code_prefix` | ~1M rows for ~19k prefixes | Region mapping imprecise | **RESOLVED** | V-13: 1,000,163 rows / 19,015 prefixes (mean 52.6) |
| A-10 | Null category maps to a single `'unknown'` member | A null dimension member breaks joins | Uncategorised revenue hidden | **RESOLVED** | V-05: 1,603 lines (1.42%), 610 products |
| A-28 | Zero-price lines are retained and flagged, not dropped | May be promotions, gifts, or errors | Dropping biases volume | **RESOLVED** | V-04: **0** non-positive prices — the question is moot for Olist |
| A-29 | Duplicate `review_id` resolves to latest `review_answer_timestamp` | Reviews exceed orders | Review counts inflate | **RESOLVED** | V-14: 814 duplicate ids; 547 orders with >1 review |
| A-30 | State → macro-region is a static documented `CASE` | No region field in source | Regional rollups wrong at boundaries | DECIDED | — (test in Phase 4) |
| A-47 | **NEW:** Reviews file has quoted newlines; record count ≠ line count | 104,720 physical lines vs 99,224 CSV records | Any line-based count overstates reviews by 5,496 | **RESOLVED** | `wc -l` = 104,720; csv reader = 99,224; COPY loads 99,224 |

---

## 3. Revenue and profitability assumptions

| ID | Assumption | Rationale | Impact if wrong | Status | Evidence |
|---|---|---|---|---|---|
| A-21 | COGS modelled at category level with a low/central/high band | No cost data; a banded scenario is defensible where a point estimate is not | Margin conclusions change sign if truth is outside the band — hence the band is published | DECIDED | Phase 5: stored at category grain (74 × 3 = 222 rows) with one anchor per scenario (0.55 / 0.65 / 0.75) held **identical across categories**, so the assumption cannot manufacture a category ranking. `DQ-ext_cost-04` pins the invariance; docs/08 §2.1 records why |
| A-22 | Discount register is synthetic, existing only to prove band methodology | No discount or list-price field exists | Band-level revenue would be a scenario, not a finding | DECIDED | — |
| A-23 | `price_index` uses a trailing 90-day product median, excluding the current order | Needs enough history for a stable reference price | Promotional intensity mis-measured for slow-moving or new products | **RESOLVED** | DQ-biz-04 (Phase 3): **38.63%** of realised lines (42,565/110,197) had no in-window history and fall back to the all-time product median; 61.37% carry a true in-window reference price. KPI-D-01/D-02 stay `PROXY` but are now quantified |
| A-31 | Margin computed on item sales, excluding freight | Freight has no matching cost | Category margins shift; ranking may change | DECIDED | — |
| A-32 | Profitability reported as a range, never a point estimate | A single invented COGS is a fabricated fact | Readers over-trust the central scenario | DECIDED | — |
| A-48 | **NEW:** Payment `installments` are used as-is; the `coalesce(NULL, 1)` guard is defensive and currently inert | 0 NULL installments measured; 2 records carry an explicit 0 | Installment metrics divide by zero on 2 records | **RESOLVED** | DQ-pay-04 (2 violations), DQ-pay-05 (0 NULL, 2 zeros). Installment KPIs must filter `installments >= 1` |

---

## 4. Customer analytics assumptions

| ID | Assumption | Rationale | Impact if wrong | Status | Evidence |
|---|---|---|---|---|---|
| A-11 | Acquisition month = month of first delivered order | No signup date exists (DR-08) | Cohorts mis-date; retention curves shift right | DECIDED | — |
| A-12 | RFM snapshot = `MAX(order_purchase_timestamp) + 1 day` = **2018-10-18** | `CURRENT_DATE` makes reruns non-reproducible | RFM scores drift between runs | DECIDED | Snapshot now fixed from measured max |
| A-13 | RFM uses `NTILE(5)`, R descending, F/M ascending, with a documented tie rule | 96.9% of customers will score F=1, so ties dominate | Bucket boundaries arbitrary; F scores unstable | **RESOLVED** | Phase 6: F=1 share measured at **97.00%**, matching the prediction. Rule chosen: `NTILE(5)` over **distinct values**, mapped back — **ties are never split**. Applying NTILE directly to customers split the single-order group across all five buckets (F=1 share 20%, "At Risk" largest segment by revenue); the corrected version is asserted by `DQ-cust_rfm-09`. Scores remain relative to the snapshot |
| A-14 | Segment labels derive from (R-band, F-band); Monetary reported within segments | A 3-score map needs 125 combinations | Less granular labels | DECIDED | — |
| A-15 | Cohorts below a minimum size are flagged, not deleted | Small cohorts produce volatile rates | Retention dominated by noise | **RESOLVED** | Phase 6: threshold set at **30 customers** (one customer = 3.3pp below that) and applied as `is_below_min_size`, never a filter. Measured: **0 of 20 cohorts** below 30 (smallest 718), so the guard is present but currently inert — reported as such (`DQ-cohort-06`) |
| A-16 | Immature cohort-months are `NULL`, never 0 | Zero reads as total churn | Retention understated at the recent edge | DECIDED | — |
| A-17 | Retention denominator fixed at month-0 cohort size | Re-basing flatters later months | Retention overstated progressively | DECIDED | — |
| A-33 | Low repeat rate is reported as a finding, not tuned away | Marketplace datasets commonly show this | Loosening thresholds would be data dredging | **RESOLVED** | V-08: **2.91%** (2,801/96,096) — lower than expected, and now a headline finding |
| A-34 | "Lapse" ≠ churn; 180-day no-purchase is a proxy | The data cannot observe intent or account closure | Churn language would overstate knowledge | DECIDED | — |

---

## 5. Funnel assumptions (REES46)

| ID | Assumption | Rationale | Impact if wrong | Status | Evidence |
|---|---|---|---|---|---|
| A-18 | Only identified users are observable; no anonymous traffic | Every event carries a `user_id` | "Visitor" language misrepresents the denominator | DECIDED | — |
| A-19 | Sessions are provider-defined via `user_session`; no re-sessionisation in primary metrics | Re-sessionising invents a definition the platform did not use | Conversion shifts under re-sessionisation — hence a sensitivity table | **RESOLVED** | 490,398 sessions measured; 655 duplicate events (0.07%) to dedupe |
| A-20 | No revenue, AOV, or margin from REES46 | Purchase events lack order value and quantity | Any such figure is fabricated | DECIDED | — |
| A-35 | Checkout would be proxied via `remove_from_cart` | Planned in Phase 1 | The proxy is impossible | **SUPERSEDED** by A-45 | V-check F-09: **0** `remove_from_cart` events |
| A-36 | REES46 analysed on the 2019-11 monthly file | Kept pipeline fast | Period and content differ | **SUPERSEDED** by A-44 | DR-11 |
| A-37 | Funnel data is never joined to Olist data | Different retailer, period, no shared key | Any joined metric is a category error | DECIDED | — |
| A-44 | **NEW:** REES46's measured period (2020-09-24 → 2021-02-28) overrides the publisher's description (Oct 2019–Feb 2020) | The file's own timestamps are the evidence; the page describes a different snapshot | Funnel findings mis-dated by a year | **RESOLVED** | F-DATE: min/max `event_time` measured across 885,129 rows |
| A-45 | **NEW:** The funnel has **three** observable stages; no checkout, no removal | 37,346 purchase events, 54,035 carts, zero removals | A 5-stage funnel would be fabricated | DECIDED | V-check F-09; KPI-F-05 and F-09 → BLOCKED |
| A-46 | **NEW:** REES46 `price` is a unit price in an undocumented currency; bands are relative only | Dataset documents price but not currency or tax basis | A currency claim would be false; cross-dataset price comparison invalid | DECIDED | price range 0.22 → 64,771.06 |
| A-49 | **NEW:** Events without a `user_session` are quarantined and excluded from the funnel | 162 events (0.018%) have NULL session: 156 view, 6 cart, 0 purchase | Session counts unchanged either way; per-event counts lose 156 views | **RESOLVED** | DQ-ev-04 (817 removed = 655 exact duplicates + 162 null-session), DQ-ev-05 (session counts by stage 488,360 view / 41,270 cart / 24,344 purchase). Total sessions = **490,398**, confirmed in Phase 4 by `DQ-funnel_sessions-01` |
| A-50 | **NEW:** `warehouse.dim_date` is conformed across both stars; a single calendar is referenced by the funnel facts, while the two fact sets remain unjoined | A calendar has no owner; duplicating 1,639 rows into `funnel` risks drift and buys nothing | A second calendar would need maintenance and could disagree with the first. ADR-0001 forbids joining populations, not sharing a reference list | DECIDED | `DQ-dim_date-03` (dimension spans 2016-09-04 → 2021-02-28, covering both periods); `DQ-funnel_events-01` proves funnel facts resolve to it |
| A-51 | **NEW:** `funnel.fact_funnel_events` carries `product_id` as a degenerate dimension alongside `product_sk` | The staging dedupe identity is `(user_id, user_session, product_id, event_type, event_ts)`; enforcing it on the fact requires the natural key to be present | Dedupe could not be enforced at fact level without a join; duplicate events would inflate funnel counts | DECIDED | `uq_fact_funnel_events__natural_key`; `DQ-funnel_events-01` (884,312 = staging exactly) |
| A-52 | **NEW:** Funnel monotonicity (`purchase ⇒ cart ⇒ view`) is enforced by assertion, not by a table CHECK | A CHECK would abort the load on a single source quirk, hiding the row-level detail a reviewer needs | A source quirk would fail the build instead of being reported as a counted finding | DECIDED | `DQ-funnel_sessions-02` (stage vs flags), `DQ-funnel_sessions-03` (24,344 ≤ 41,270 ≤ 488,360) |
| A-53 | **NEW:** RFM and cohort analytics use the analysis window as their population, not the full 2016–2018 dataset | Segment revenue must reconcile to KPI-R-04, whose definition is window-bound (A-02); mixing populations would break the reconciliation the gate requires | Customers whose only purchase falls outside the window are excluded from the 93,104 base, and recency is measured to a snapshot 48 days after the window ends — a documented offset, not a corrected one | DECIDED | `DQ-cust_rfm-01` (base = 93,104 = star distinct customers), `DQ-cust_rfm-07` (segment revenue = 15,373,120.01 = KPI-R-04) |
| A-54 | **NEW:** The view stage is **99.584%** of sessions, not 100% — 2,038 sessions contain cart or purchase events with no view | Measured on `funnel.fact_funnel_sessions`; contradicts the Phase 1 note "all sessions contain a view by construction" | A sequential `view → cart → purchase` filter would silently drop those sessions and inflate every downstream rate; the funnel denominator is all sessions | **RESOLVED** | `DQ-funnel_mart-01` (summary = flags), `DQ-funnel_mart-05`, `test_view_stage_is_not_assumed_to_be_all_sessions` (2,038 measured) |
| A-55 | **NEW:** Category funnel rows are **session-category pairs**, not a partition of sessions | A session can touch several categories (A-51's event grain allows it) | `sessions_touching` is non-additive across categories and must never be summed into a total; per-category rates remain valid | DECIDED | `DQ-funnel_mart-06` (rates recompute, pairs ≥ sessions, unknown member present); measured 506,606 pairs for 490,398 sessions |
| A-56 | **NEW:** "Prior purchase" means a purchase **earlier in the same five-month file**, and sessions with more than one `user_id` are excluded from that split | No pre-period history exists; 214 sessions carry >1 `user_id` | The prior-purchase comparison is a within-file proxy, not customer tenure; `min(user_id)` assignment would be arbitrary | DECIDED | `DQ-funnel_mart-08` (2 types + 214 excluded = 490,398), `DQ-funnel_mart-09` (214 measured = 214 recorded) |
| A-57 | **NEW:** Price bands are relative quintiles of session `max_price` in an undocumented currency | REES46 documents `price` but not currency or tax basis (A-46) | Bands support rank comparison only; no price, revenue or AOV claim may be derived | DECIDED | `DQ-funnel_mart-07` (5 bands partition all priced sessions); bands 0.22–42.27 → 340.56–64,771.06 |
| A-58 | **NEW:** A conversion rate with a zero denominator is stored as NULL, never 0 | 37 categories have view sessions but zero cart sessions | A stored 0 would claim "nobody converts" where the rate is undefined — the same trap as immature cohort cells (A-16) | DECIDED | `DQ-funnel_mart-14` (no fake zeros, no missing values); DDL CHECK pairs each rate with its denominator |
| A-59 | **NEW:** The semantic model carries **two calendar tables** ('Date Sales', 'Date Funnel') with **no relationship** between them, rather than one shared date dimension | A single shared calendar would let a funnel visual be sliced by a sales date and invite a join at report level; ADR-0001 is easier to keep in the model than in reviewers' memories | The report needs two date slicers, and a user cannot cross-filter page 2 by a sales date — a usability cost accepted for a structural guarantee | DECIDED | `tests/test_semantic.py::test_model_declares_no_cross_subject_relationship`; `powerbi/model.md` §3 "deliberately absent" |
| A-60 | **NEW:** Phase 8 reconciles each measure's **SQL twin** against the governed mart and stores the DAX text beside it, because Power BI Desktop is not installed on the build machine | No DAX engine is available (checked: no Desktop, no `pbi-tools`, no Python DAX/ADOMD package). Claiming a DAX-to-SQL reconciliation without executing DAX would be a fabricated test result | The gate's DAX half is **open** until a Desktop session runs the library; `mart.bi_reconciliation` carries the expected value each measure must return | VERIFY | `reports/07_semantic_validation.md` shows 16/16 at zero variance with an explicit "DAX has not run" statement; due in Phase 10 |
| A-61 | **NEW:** Every sentence in the executive report that states a quantity must carry a `[C-xx]` claim id resolvable in `mart.insight_claim`, and the build fails otherwise | "Traceable" is otherwise an honour system; a paragraph-level check plus a re-executable query per claim makes it a test | A numeric sentence must be registered before it can be published, which is slower to write but cannot silently drift | DECIDED | `reports/10_insight_validation.md` (25 claims, 0 untraced paragraphs); `tests/test_insights.py` includes a self-test proving the checker rejects an untraced figure |
| A-62 | **NEW:** Recommendations are stated as evidence-linked actions, never as predicted effects; a recommendation resting on a MODELLED figure must say so | Phase 5–8 established association-only language (A-25); a recommendation that predicts an outcome would reintroduce the causal claim the project refuses to make | Recommendations read as priorities, not forecasts — the report cannot say what will happen if one is followed | DECIDED | `reports/08_executive_report.md` §What this report does not say; `docs/15_case_studies.md` "may not claim" per case |
| A-63 | **NEW:** Every artefact is rebuilt by one command (`run_all`), which sequences the nine stages and stops at the first non-zero exit | Charter §4 and §7 require a single documented reproduction command; nine manual commands invite a partial rebuild that silently reports stale numbers | A stage failure cannot be masked by a later stage succeeding; resuming is explicit (`--from <stage>`) | DECIDED | `src/pipeline/run_all.py`; `reports/11_clean_clone_log.md` |

---

## 6. Analytical inference assumptions

| ID | Assumption | Rationale | Impact if wrong | Status | Evidence |
|---|---|---|---|---|---|
| A-24 | Discount-band comparisons are checked for category-mix shift first | Composition effects can reverse a band conclusion (Simpson's paradox) | A band may look profitable only via mix | **RESOLVED** | Phase 5: `mart.discount_band_summary.mix_shift_check` = total-variation distance between band and overall category mix; measured 0.0112–0.0762 across 5 bands, none above the 0.10 flag (`DQ-mart_mix-01`). Mechanism delivered and measured — it does not prove real promotional bands would be mix-neutral |
| A-25 | No causal claim about discounts, pricing, or installments | No experiment, variant, calendar, or randomisation | Causal language is unsupportable | DECIDED | — |
| A-38 | Delivery timing vs review score is association, not cause | Confounders (region, category, seller) uncontrolled | "Late delivery causes bad reviews" overstates evidence | DECIDED | — |
| A-39 | Concentration uses revenue, not order counts | Revenue concentration is the commercially meaningful measure | Concentration misstated | DECIDED | — |

---

## 7. Engineering assumptions

| ID | Assumption | Rationale | Impact if wrong | Status | Evidence |
|---|---|---|---|---|---|
| A-40 | Full-refresh loads are acceptable at this volume (~1.5M rows) | Simplicity and reproducibility beat incremental complexity | Runtime grows if data expands | DECIDED | Full load completed in ~70 s |
| A-41 | Docker Compose Postgres is available; native install is the fallback | Reproducibility for reviewers | Setup docs must cover both paths | RESOLVED | `reports/11_clean_clone_log.md` — clone of commit `570899d`, 10/10 checksums, 9/9 stages, 65/65 tests, 25/25 claims on a database created empty in the same container |
| A-42 | Power BI Import mode is sufficient | 100k rows refresh in seconds | DirectQuery adds latency for no benefit | DECIDED | — |
| A-43 | Dashboard sharing uses `.pbix` + PDF + screenshots, not publish-to-web | Tenant licensing is not guaranteed | Reviewers cannot see a live report — mitigated by screenshots and a recorded demo | DECIDED | — |

---

## 8. How this log is used

1. Before writing SQL for a phase, scan rows whose verification phase matches and design queries to test them.
2. On verification, change `VERIFY` → `RESOLVED`, cite the evidence, and date it.
3. On failure, do not adjust the analysis silently: record the corrected assumption as a new row, mark the old one `SUPERSEDED`, and note which KPIs change.
4. Never delete a row. The history of what was believed and when is part of the evidence.

---

## 9. Summary

| Status | Count |
|---|---|
| DECIDED (frozen, argued) | 39 |
| RESOLVED (verified with evidence) | 21 |
| VERIFY (due in a named later phase) | 1 |
| SUPERSEDED (replaced, row retained) | 2 |
| **Total** | **63** |

*Tally re-derived from the table rows in Phase 4; the Phase 3 figure (29/12/4/2 = 49) did not sum to its own total and is superseded by the counts above.*

| Outstanding verification | Phase |
|---|---|
| A-24 category-mix shift | 5 |
| A-13 RFM tie handling · A-15 minimum cohort size | 6 |
| A-41 clean-clone reproduction | 10 |

---

## 10. Change log

| Date | Change |
|---|---|
| 2026-11-09 | v1.0 created with 43 assumptions |
| 2026-11-09 | v1.1 Phase 2: 11 resolved with evidence, A-35/A-36 superseded, A-44..A-47 added (47 total) |
| 2026-11-09 | v1.2 Phase 3: A-23 resolved (38.63% fallback), A-48/A-49 added from staging measurement (49 total) |
| 2026-11-09 | v1.3 Phase 4: A-50/A-51/A-52 added from the star-schema build; A-49 evidence corrected (488,360 is view sessions; total sessions 490,398); §9 tally re-derived from rows — now 30/16/4/2 = 52, correcting the inconsistent Phase 3 figure |
| 2026-11-09 | v1.4 Phase 5: A-24 resolved (mix-shift guard measured, max 0.0753); A-21 evidence added (category-invariant anchor, no manufactured ranking); tally now 30/17/3/2 = 52 |
| 2026-11-09 | v1.5 Phase 6: A-13 resolved (97.00% F=1; ties never split) and A-15 resolved (threshold 30, 0 cohorts below); A-53 added (window-bounded customer population); tally now 31/19/1/2 = 53, with only A-41 (clean-clone reproduction, Phase 10) outstanding |
| 2026-11-10 | v1.9 Phase 10: A-63 added (single-command `run_all` reproduction, stops at first failure); A-41 resolved by an executed clean clone (fresh clone, fresh venv, empty database, 65/65 tests); A-60 still open — no DAX engine; tally now 39/21/1/2 = 63 |
| 2026-11-10 | v1.8 Phase 9: A-61 added (numeric sentences require resolvable claim ids, enforced) and A-62 added (recommendations are evidence-linked, never forecast); tally now 38/20/2/2 = 62 |
| 2026-11-10 | v1.7 Phase 8: A-59 added (two model calendars, no relationship) and A-60 added (DAX not executed here; reconciliation via SQL twins); tally now 36/20/2/2 = 60, with A-41 and A-60 outstanding |
| 2026-11-10 | v1.6 Phase 7: A-54 resolved (view stage 99.584%, 2,038 sessions without a view); A-55..A-58 added (non-additive category pairs, within-file prior-purchase proxy with 214 excluded sessions, relative price quintiles, NULL for 0/0 rates); tally now 35/20/1/2 = 58 |
