# 08 — Mart design: revenue, profitability and discount

**Version:** 1.0 · **Phase:** 5 · **Status:** built and validated (`reports/04_mart_validation.md`)
**Related:** ADR-0002 (provenance), `docs/02_kpi_dictionary.md`, `docs/07_warehouse_design.md`

---

## 1. Scope, and a correction to the Phase 4 handoff

`docs/00_project_charter.md` §6 assigns Phase 5 **"Core Analytical SQL: Revenue,
Profitability, Discount"** with the gate *"all mart totals reconcile to source; every
modelled figure badged"*. Cohorts/RFM are Phase 6 and the funnel is Phase 7.

The handoff prompt written at the end of Phase 4 listed RFM, cohorts and funnel marts
inside Phase 5. That was wrong, and this phase follows the charter rather than the
prompt. Building those now would have meant setting `meta.parameters.rfm_snapshot_date`
(which the parameter table still marks `PENDING_PHASE_6`) and pre-empting Phase 7's
assertions. The three phases are contractually separate so each can be reviewed on its
own evidence.

**In scope here:** the badged synthetic extension, nine marts, 27 assertions, and the
badge audit the charter's risk table requires in Phase 5.

---

## 2. The synthetic extension

Both `ext` tables are populated for the first time. Everything in them is invented, and
every row says so in a column that a CHECK constraint enforces.

### 2.1 `ext.product_cost` — the COGS band (A-21)

| Scenario | `cost_ratio` | Implied gross margin on item sales |
|---|---:|---:|
| `low` | 0.5500 | 45.00% |
| `central` | 0.6500 | 35.00% |
| `high` | 0.7500 | 25.00% |

Stored at **category grain** (74 categories × 3 scenarios = 222 rows) because A-21 and
KPI-P-01 define it that way. The ratio itself is **identical across categories**.

That flatness is the central design decision of this phase, so state it plainly:

> A per-category cost ratio would make the category margin ranking whatever the author
> typed into the file. "Category A is more profitable than category B" would then be a
> restatement of the assumption, not a finding. With one anchor per scenario, modelled
> margin is the same everywhere (35% central), which is the honest result of having no
> cost data at all — and it is why KPI-P-06 (delivered logistics cost) remains `BLOCKED`
> rather than guessed.

The numbers themselves are illustrative anchors chosen to bracket a plausible
marketplace range; they are not estimates from this dataset, and no document may quote
them as such. `assumption_version = 'v1.0-phase5'` travels with every row so a later
revision can be identified in any screenshot.

**What the profitability marts are therefore good for:** sizing profit *at a stated
assumption* (gross profit per category under each scenario), and demonstrating that
margin conclusions are range-shaped. **What they cannot do:** rank categories by real
profitability.

### 2.2 `ext.discount_register` — the badged register (A-22)

One row per order line (112,650), derived deterministically:

| Band | Share of lines | Depth |
|---|---:|---|
| `0` | 55% | 0 |
| `1-10` | 25% | 1–10% uniform |
| `11-20` | 12% | 11–20% uniform |
| `21-30` | 6% | 21–30% uniform |
| `>30` | 2% | 31–70% uniform |

The band and the depth are drawn from **two separate md5 slices** of
`order_id|order_item_id`, so the two draws are independent and the whole register is
reproducible from the order ids alone. Determinism is required twice over: for
idempotent rebuilds, and so a reviewer can recompute the register rather than trust it.

Because the draw is independent of revenue, any band-level revenue difference is noise
by construction. That is a **validity property, not a finding**: the register exists to
prove the band methodology and the mix-shift guard end to end (§5.3).

---

## 3. Mart inventory

All nine tables live in `mart`, the only schema Power BI reads.

| Mart | Grain | KPIs | Provenance |
|---|---|---|---|
| `mart.revenue_monthly` | one month in the window (20 rows) | R-01, R-02, R-04, R-07, R-08, R-09, R-10, R-12, R-13, R-14 | REAL |
| `mart.revenue_by_category` | one category (74) | R-01, R-02, R-04, R-07, R-08, R-11 | REAL (price index PROXY, named) |
| `mart.revenue_by_state` | one customer state (27) | R-01, R-02, R-04, R-07, R-08 | REAL |
| `mart.seller_performance` | one seller (2,945) | R-01, R-04, R-07, R-08 | REAL |
| `mart.order_status_summary` | one order status (6) | R-05, R-06 | REAL |
| `mart.installment_mix` | one installment band (6) | D-07 | REAL |
| `mart.profitability_category` | category × scenario (222) | P-01, P-02, P-03 | **MODELLED** |
| `mart.margin_sensitivity` | one category (74) | P-04 | **MODELLED** |
| `mart.discount_band_summary` | one modelled band (5) | D-03, D-04, D-05, D-06 | **MODELLED** |

### 3.1 Rules applied to every mart

- **Window, not wall clock.** Every load joins `meta.parameters` for
  `analysis_start_date` / `analysis_end_date` (2017-01-01 → 2018-08-31). No query uses
  `CURRENT_DATE`, so results are reproducible.
- **Denominators stated.** AOV is always `net revenue / delivered orders`; `NULLIF`
  guards every division.
- **Unobserved is `NULL`, never `0`.** `mom_pct` is NULL in the first month; `yoy_pct` is
  NULL until 12 months exist; `revenue_ma3` is NULL until three months exist. Zero would
  read as "no growth", which is a different claim.
- **Reviews are aggregated at order grain before joining anything at line grain.** A
  review joined directly to `fact_sales` would fan out revenue and double-count reviews.
- **`is_window_complete`** flags boundary months so a partial month cannot be read as a
  decline.

### 3.2 Why `mart.installment_mix` exists at all

It is the one *real* lever in the discount pillar (KPI-D-07). Installments are a
recorded field, so the relationship between financing and order value can be measured —
but only stated as an association. There is no experiment, no variant and no
randomisation, so "installments increase basket size" is not a supportable sentence (A-25).

---

## 4. Measured results

Read back from the marts after the build (window 2017-01 → 2018-08):

| Measure | Value |
|---|---|
| Delivered net revenue (R-04) | **15,373,120.01** |
| Delivered orders (R-07) | 96,211 |
| Months | 20 |
| Revenue range across months | 127,482.37 (2017-01) → 1,153,364.20 (2017-11) |
| AOV (R-08) | 159.79 weighted (15,373,120.01 / 96,211); unweighted mean of the 20 monthly AOVs 160.63; monthly AOV drifts 169.98 → 155.17 |
| Largest category | Health Beauty, 9.33% of item revenue |
| Top-20% categories (15 of 74) | **76.33%** of item revenue |
| Largest state | SP, 38.36% of item revenue; late delivery 4.50% |
| RJ | 13.29% of revenue; late delivery 12.15% |
| Cancelled/unavailable value (R-06) | 0.65% (in-flight statuses a further ~2.0%) |
| Sellers with delivered revenue | 2,945; largest is 1.72% of revenue |
| Installment AOV (D-07) | 120.21 (1x) → 135.40 (2–3) → 181.83 (4–6) → 332.82 (7–12) → 414.31 (13+) |
| Modelled margin (P-04) | 45.00% / 35.00% / 25.00% under low / central / high cost |
| Max discount-band mix shift (A-24) | 0.0762 (< 0.10 threshold, no flag raised) |

Two properties are worth naming because they are structural, not incidental:

1. **Concentration is high but not extreme at the top.** 15 categories carry 76.33% of
   item revenue while the single largest carries 9.33% — a long tail with no runaway
   dependence on one category.
2. **Installment AOV rises monotonically across every band boundary.** This is a real
   association in a real field. It is also exactly the pattern that invites an
   unsupportable causal sentence, so the mart comment and the KPI dictionary both forbid
   one.

---

## 5. Reconciliation and the badge audit

### 5.1 Reconciliation (the Phase 5 gate)

`sql/03_tests/15_dq_marts.sql` recomputes each star aggregate inside the same run rather
than comparing to a constant, so a filter change cannot leave a stale number passing:

| Check | Compares | Result |
|---|---|---|
| `DQ-mart_rev-01` | Σ monthly `net_revenue` = realised star revenue | equal to the cent |
| `DQ-mart_rev-02` | item and freight components separately | both equal |
| `DQ-mart_rev-03` | Σ monthly orders = distinct realised orders | equal (no fan-out) |
| `DQ-mart_cat-01` / `_state-01` / `_seller-01` | Σ item revenue per dimension | all equal to 13,181,027.13 |
| `DQ-mart_status-01` | all statuses = total known order value | equal |
| `DQ-mart_inst-01` | bands cover realised revenue once | equal |
| `DQ-mart_disc-01` | register covers every realised line, 5 bands | 13,181,027.13, 5 bands |

Three dimension marts landing on the *same* total is the strongest available evidence
that none of them lost or duplicated a line.

### 5.2 Badge audit

The charter's risk table requires a badge audit in Phase 5. It is enforced twice:

- **Structurally:** `ck_profitability_category__badge`, `ck_margin_sensitivity__badge`
  and `ck_discount_band_summary__badge` require `is_synthetic = true` and
  `provenance_tag = 'MODELLED'`; the real marts carry the inverse CHECK. The forbidden
  state is unwritable.
- **As a gate:** `DQ-mart_meta-02` fails if any modelled mart is not 100% flagged or any
  real mart has one flagged row; `DQ-mart_meta-04` fails if a modelled row claims
  `REAL`. Both pass with 0 violations.

### 5.3 The mix-shift guard (A-24, previously `VERIFY`)

`mart.discount_band_summary.mix_shift_check` is the total-variation distance between a
band's category revenue mix and the overall mix: 0 = identical composition, 1 = disjoint.

Measured 0.0112 → 0.0762 across the five bands, all below the 0.10 flag. Interpretation:
the modelled bands are compositionally similar, so a band-level comparison in Phase 9
would not be confounded by category mix — **for this register**. A-24 is therefore
`RESOLVED` as a *mechanism delivered and measured*, not as evidence that real
promotional bands would be mix-neutral.

---

## 6. What Phase 9 may and may not say with these marts

**May:** quote any REAL mart total, with its denominator; state concentration facts;
describe the installment association as an association; report modelled profit only with
the scenario label and as a range.

**May not:** call modelled margin a finding; rank categories by profitability; describe
discount bands as observed promotions; imply any causal effect of installments,
discounts or price on revenue (A-25); combine any `funnel` figure with any `warehouse`
figure (ADR-0001).

---

## 7. Deferred to later phases

| Item | Phase | Why not now |
|---|---|---|
| Cohorts, retention, RFM | 6 | **Delivered in Phase 6** — see `docs/09_customer_analytics.md`; that phase sets `rfm_snapshot_date` |
| Funnel conversion marts | 7 | **Delivered in Phase 7** — see `docs/12_funnel_methodology.md`; monotonicity, NULL-for-undefined and ADR-0001 are asserted there |
| KPI-P-06 logistics cost | blocked | No carrier cost exists in the data; stays a documented gap |
| Power BI semantic model | 8 | Import mode over these marts, with DAX-to-SQL reconciliation |

---

## 8. Phase 5 gate

| Requirement | Evidence | Status |
|---|---|---|
| `ext` populated and badged | 222 + 112,650 rows, 100% `is_synthetic` (`DQ-ext_cost-03`, `DQ-ext_disc-02`) | PASS |
| Every mart total reconciles to source | 15 reconciliation assertions, all equal to the star | PASS |
| Every modelled figure badged | schema CHECKs + badge audit, 0 violations (`DQ-mart_meta-02/04`) | PASS |
| Assertion suite | 27 checks, 0 failed, 0 blocking | PASS |
| Idempotent rebuild | identical counts **and** sums across two builds | PASS |
| Catalogue completeness | 11 new tables registered with grain (`DQ-mart_meta-01`) | PASS |
| Tests | `pytest tests/test_marts.py` 7 passed; warehouse 6 and staging 10 still pass | PASS |

**Gate: passed.** Phase 6 (customer analytics: cohorts, retention, RFM) may proceed.
