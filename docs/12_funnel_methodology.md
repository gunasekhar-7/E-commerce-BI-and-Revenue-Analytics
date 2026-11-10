# 12 — Funnel & event analytics methodology

**Version:** 1.0 · **Phase:** 7 · **Status:** built and validated (`reports/06_funnel_validation.md`)
**Source:** REES46 `electronics-events` only — 2020-09-24 → 2021-02-28 (A-44)
**Related:** `docs/02_kpi_dictionary.md` §5, A-45…A-57, ADR-0001, ADR-0002, DR-11

---

## 1. Scope and gate

Charter §7 assigns Phase 7 **funnel and event analytics**, with the gate *"monotonicity
asserted; proxy disclosed; no cross-source mixing"*.

This is the only pillar built on behavioural events rather than orders. It describes a
**different retailer in a different period** from every revenue figure in this project,
and the two are never combined (ADR-0001).

---

## 2. What the source can and cannot observe

| Observable | Stage | Evidence |
|---|---|---|
| `view` | S1 | 488,360 sessions |
| `cart` | S2 | 41,270 sessions |
| `purchase` | S3 | 24,344 sessions |
| checkout | **absent** | 0 `begin_checkout` events in 885,129 rows |
| cart removal | **absent** | 0 `remove_from_cart` events |

KPI-F-05 and KPI-F-09 are therefore **BLOCKED**, and the scorecard row carries their IDs
in `blocked_kpis` so a reader cannot mistake a missing column for a zero rate. A three-stage
funnel is what the data supports; the brief's five stages would have required two invented
ones.

**No revenue anywhere.** Purchase events carry a unit `price` but no order value, quantity
or currency guarantee. Nothing in this pillar is expressed in money, and `DQ-funnel_mart-13`
fails the build if a revenue-shaped column ever appears (A-20, DR-05).

---

## 3. Measurement frame

| Decision | Value | Consequence |
|---|---|---|
| Events after dedupe | **884,312** of 885,129 | 655 exact duplicates + 162 session-less rows removed (A-19, A-49) |
| Session identity | provider `user_session`, not re-sessionised | F-01 measures the provider's construct; a 30-minute-timeout variant was not built, so it is not claimed |
| Sessions | **490,398** | the funnel denominator, including the 2,038 without a view |
| Identified users | **407,237** | see the reconciliation below |
| Days | **158** | first and last flagged `is_edge_day` |
| Events per session | **1.803** | 71.3% of sessions are a single event |

**The 407,237 vs 407,283 reconciliation.** The raw file contains 407,283 distinct
`user_id`s. 46 of them appear **only** in the 162 events with no `user_session`, which A-49
quarantines. They therefore exist in the file but are invisible to every session-based
metric. KPI-F-02 is 407,237 *identified users with at least one session*, and the difference
is 0.011% — stated rather than rounded away.

---

## 4. The stage counts, and why the view rate is not 100%

| Stage | Sessions | % of all sessions | Stage-to-stage | Drop-off |
|---|---:|---:|---:|---:|
| S1 view | 488,360 | 99.584% | — | — |
| S2 cart | 41,270 | 8.416% | **8.451%** of view | 447,090 |
| S3 purchase | 24,344 | 4.964% | **58.987%** of cart | 16,926 |

**2,038 sessions (0.42%) contain cart or purchase events but no view.** The KPI dictionary
claimed "all sessions contain a view by construction"; the data contradicts that (finding
F5, recorded as A-54). Two consequences, both structural:

1. Stage counts come from **independent `has_*` flags**, never from a sequential filter. A
   sequential `view → cart → purchase` filter would silently drop those 2,038 sessions and
   inflate every downstream rate.
2. The denominator is **all sessions**, not view sessions. End-to-end conversion is 4.964%
   of all sessions; expressed against view sessions it is 4.985% — which is the figure the
   Phase 2 note quoted. Both are the same numerator with a different, named denominator.

`view → cart` is therefore a rate over view sessions, while `cart → purchase` is a rate over
cart sessions; they are not multiplicatively clean, and the marts label each denominator.

---

## 5. Marts

| Table | Grain | Rows | Purpose |
|---|---|---:|---|
| `mart.funnel_summary` | one row | 1 | F-01…F-08 plus the blocked-KPI record |
| `mart.funnel_stage_summary` | one stage | 3 | counts, shares, stage conversion, drop-off |
| `mart.funnel_daily` | one day | 158 | trend of the funnel; two edge days flagged |
| `mart.funnel_category` | category × session | 108 | per-category leak (A-55) |
| `mart.funnel_price_band` | relative quintile | 5 | price-band association (A-57) |
| `mart.funnel_user_type` | prior purchase or not | 2 | BQ-F-03 (A-56) |
| `mart.event_type_daily` | day × event type | 474 | event mix (BQ-F-08) |
| `mart.funnel_session_depth` | depth bucket | 6 | does engagement associate with conversion |

---

## 6. What the numbers say — and how far they go

| Observation | Measured | Defensible reading |
|---|---|---|
| Cart sessions convert at 58.99% | 24,344 / 41,270 | The in-session step from cart to purchase is where most cart sessions do **not** complete: 41% end the session with a cart and no purchase. This is **not** "cart abandonment": there is no removal event and no cross-session recovery to observe. |
| Prior-purchase sessions convert at 24.34% vs 4.53% | 10,692 sessions, 4,754 users | Users who already bought in the period convert ~5.4× more often. **Selection, not effect**: these are self-selected returning buyers, and the file has no pre-period history to separate the two. |
| Engagement tracks conversion | 1-event sessions 0.48% → 21+ events 49.15% | Deeper sessions convert more. Reverse causality is at least as plausible — a purchase *adds* events to a session. No causal claim is made. |
| Higher price bands convert more | Q1 4.57% → Q5 6.76% purchase; cart rate 6.92% → 13.37% | An association between unit-price band and session conversion in an **undocumented currency** (A-46). Confounded by product type and desirability; not a pricing recommendation. |
| Category conclusions are limited | 108 categories, 149,995 of 506,606 pairs are `unknown` (29.6%) | The uncategorised slice is the largest single "category". Any category ranking must state that the unknown bucket outranks all named categories. |

One artefact worth naming: `computers.peripherals.vr` shows a 125% cart→purchase rate (4
cart sessions, 5 purchase sessions). A purchase without a cart event is possible, so a
per-category ratio can exceed 100%. `DQ-funnel_mart-16` requires every such row to be
explained by numerator > denominator, and the DDL deliberately imposes no 100% cap that
would force the number to be falsified.

---

## 7. Guards

| Guard | Mechanism | Evidence |
|---|---|---|
| Monotonicity | asserted over stage counts, not a table CHECK (A-52) | `DQ-funnel_mart-02` |
| Stage flags are independent | counts compared to `has_*` aggregates | `DQ-funnel_mart-01`, `DQ-funnel_mart-03` |
| Undefined rates are NULL | 0/0 → NULL, CHECK enforces the pairing (A-58) | `DQ-funnel_mart-14` |
| At most 100% is not capped | >100% allowed only when numerator > denominator | `DQ-funnel_mart-16` |
| Categories are non-additive | per-row rates valid; totals live in the scorecard (A-55) | `DQ-funnel_mart-06` |
| Multi-user sessions excluded | 214 sessions counted on the scorecard, not assigned (A-56) | `DQ-funnel_mart-08/09` |
| No cross-source mixing | catalogue scan for funnel→warehouse-fact FKs, and no money columns | `DQ-funnel_mart-12/13`, `test_no_funnel_object_references_a_warehouse_fact` |
| Grain partitions | daily, depth and user-type grains reconcile to the scorecard | `DQ-funnel_mart-04/08/11` |

`funnel.dim_date` does not exist: the funnel facts reference the conformed
`warehouse.dim_date` (A-50). That is a shared **calendar**, not a shared population — the
catalog assertion forbids references to warehouse *facts*, which is the distinction
ADR-0001 actually draws.

---

## 8. What this layer may and may not support

**May:** quote session and user counts, the three stage conversions with their denominators,
the daily trend, per-category leak rates (with the unknown slice), the price-band and
engagement associations as associations, and the prior-purchase comparison as a comparison.

**May not:**

- Present a four- or five-stage funnel, a checkout rate or a removal rate.
- Describe 41% non-completion of cart sessions as "abandonment", or infer recovery.
- Combine any funnel figure with any Olist figure, or express funnel output in money.
- Call the price-band or engagement patterns causal, or read them as merchandising advice.
- Quote KPI-F-02 as "unique visitors": anonymous traffic is invisible in this file.

---

## 9. Verification

16 assertions, 0 failed, 0 blocking; 10 funnel tests plus the 29 earlier ones (39 total);
two builds producing identical fingerprints across all eight tables.

The three defects this phase's own assertions caught are worth recording, because each
would have shipped silently:

1. `cart_to_purchase_pct` was declared NOT NULL — 37 categories are viewed but never
   carted, so 0/0 crashed the load. Fixed by making undefined rates NULL (A-58).
2. A `BETWEEN 0 AND 100` CHECK was wrong for category grain; one category legitimately
   reaches 125% because sessions buy without carting (F5).
3. 214 sessions carry more than one `user_id`; the first implementation assigned them
   `min(user_id)`, quietly misstating the prior-purchase split. They are now excluded and
   surfaced on the scorecard.

---

## 10. Phase 7 gate

| Requirement | Evidence | Status |
|---|---|---|
| Monotonicity asserted | 490,398 ≥ 488,360 ≥ 41,270 ≥ 24,344 (`DQ-funnel_mart-02`) | PASS |
| Proxy disclosed | three stages, F-05/F-09 blocked and named; prior-purchase bounded by the file; price bands relative | PASS |
| No cross-source mixing | 0 funnel→warehouse-fact FKs, 0 money columns, 0 Olist reads in the build | PASS |
| Stage counts reconcile | summary = stage table = daily = flags | PASS |
| Grain partitions | daily/depth/user-type all reconcile | PASS |
| Undefined ≠ zero | NULL rates with paired CHECK (A-58) | PASS |
| Assertions | 16 checks, 0 failed | PASS |
| Idempotent rebuild | identical fingerprints | PASS |
| Tests | 10 funnel tests, 39 total | PASS |

**Gate: passed.** Phase 8 (semantic model and dashboards) may proceed, with the funnel
page carrying two independent date slicers and the three-stage label on the canvas.
