# 09 — Customer analytics: RFM, segments and cohorts

**Version:** 1.0 · **Phase:** 6 · **Status:** built and validated (`reports/05_customer_validation.md`)
**Related:** `docs/02_kpi_dictionary.md` §4, A-12…A-17, A-53, DR-08

---

## 1. Scope

Charter §6 assigns Phase 6 **customer analytics: cohorts, retention and RFM**, with the
gate *"methodology hand-verified; immature-cohort guard in place"*.

Seven marts, 17 assertions, one frozen snapshot. The emphasis is on method rather than
volume of output: this pillar is where a plausible-looking chart is most likely to be
wrong, because retention and RFM both depend on choices (denominator, snapshot, tie
handling) that are invisible in the final picture.

---

## 2. The measurement frame

| Choice | Value | Why |
|---|---|---|
| Identity | `customer_unique_id` | `customer_id` is order-scoped (A-05); using it collapses retention to 100% |
| Snapshot | **2018-10-18** = `MAX(purchase_date) + 1` | A-12. Computed from `stg.orders`, stored in `meta.parameters`, never `CURRENT_DATE` |
| Observation window | 2017-01-01 → 2018-08-31 | A-02; consistent with every other mart |
| Base population | 93,104 customers with ≥1 delivered order in the window | reconciles to KPI-R-04 by construction (A-53) |
| Acquisition | month of first delivered order | DR-08 proxy — Olist has no signup date |

**A trap worth recording.** The snapshot must come from `stg.orders`, not from
`fact_sales`. The last 20 taper orders (2018-09-04 → 2018-10-17) contain items for only
one of them, so a line-based `MAX(purchase_date)` yields **2018-09-04** and silently
shifts every recency value by 44 days — enough to move the lapse proxy from 70.78% to
60.47% without any error being raised. `DQ-cohort-01` now pins the snapshot to the
order-level maximum, which is what A-12 actually specifies.

**A-53, stated openly.** RFM and cohorts are computed on the analysis window, not on the
full 2016–2018 dataset. This is what makes segment revenue reconcile to KPI-R-04 to the
cent (15,373,120.01). The cost is that a customer whose only purchase was in 2016 or in
the 2018 taper is outside the base, and that recency is measured from a window that ends
48 days before the snapshot. The offset is documented rather than corrected, because
"fixing" it would mean mixing two different population definitions in one table.

---

## 3. RFM

### 3.1 The tie problem, and the failure it caused

A-13 warned that **~96.9% of customers have exactly one order**, so ties dominate the
frequency dimension. The first implementation applied `NTILE(5)` directly to customers,
which mechanically splits a large tie group across all five buckets. Measured result of
that version: **F=1 share of 20.00%** — one-time buyers were being scored F=5, "At Risk"
became the largest segment by revenue (20.60%), and "Champions" meant nothing.

**The rule now implemented:** `NTILE(5)` is applied to the **distinct values** of each
measure, then mapped back to customers, so equal values always receive the same score.
Ties are never split.

| | Initial (wrong) | Corrected |
|---|---:|---:|
| F=1 share | 20.00% | **97.00%** |
| Largest segment | At Risk, 20.60% of revenue | New Customers, 52.28% of revenue |
| Champions | hundreds | 9 |

`DQ-cust_rfm-09` enforces the rule in all three dimensions: every distinct value maps to
exactly one score. Without that assertion the original defect would have shipped silently,
because every other check still passed.

### 3.2 Scores are relative, not absolute

Scores rank customers **within this snapshot**. Adding a customer can move a bucket
boundary, so a score is not a stable property of a person across refreshes. That is
inherent to quantile scoring, and it is why the docs quote segment *sizes and revenue
shares* rather than individual scores.

Direction follows the dictionary: R descending recency (most recent = 5), F and M
ascending value (highest = 5).

### 3.3 Segments (A-14)

Labels derive from (R band, F band) only — 16 possible cells, 10 labels, Monetary
reported *within* segment (`mart.rfm_segment_m_band`) so labels stay auditable.

| Segment | Customers | % of base | % of revenue | Mean orders |
|---|---:|---:|---:|---:|
| New Customers | 49,999 | 53.70% | 52.28% | 1.00 |
| Promising | 19,825 | 21.29% | 20.85% | 1.00 |
| At Risk | 13,687 | 14.70% | 14.24% | 1.03 |
| Lost | 7,310 | 7.85% | 7.98% | 1.02 |
| Potential Loyalists | 1,643 | 1.76% | 3.24% | 2.07 |
| Need Attention | 593 | 0.64% | 1.17% | 2.06 |
| Loyal Customers | 29 | 0.03% | 0.16% | 4.31 |
| Champions | 9 | 0.01% | 0.05% | 7.67 |
| Cooling Loyal | 5 | 0.01% | 0.02% | 4.00 |
| Cannot Lose Them | 4 | 0.00% | 0.01% | 4.50 |

Read this table carefully. It is **not** a loyalty pyramid: 97% of the base bought once,
so the top of the pyramid is a handful of customers and the bottom three quarters are
"bought once, some time ago". The defensible statement is *"this is a single-purchase
marketplace with a small repeat tail"*, not *"we have 49,999 new customers to activate"* —
"new" here means "recent and one order", and 2017 buyers are only "New" if they are still
within the top recency quintile.

Only 13 of the 16 (R,F) cells are occupied. `DQ-cust_rfm-06` therefore asserts the
function property (no cell maps to two labels) plus the presence of all 10 labels, rather
than asserting 16 occupied cells — that would be testing the data's shape, not the map.

---

## 4. Cohorts and retention

### 4.1 Construction

- Cohort = month of first delivered order (DR-08).
- Grid is materialised for **month indices 0–12** per cohort (260 rows), then LEFT JOINed
  to actual activity. Materialising the grid is what makes a zero distinguishable from an
  absence.
- **Denominator is fixed** at month-0 cohort size (A-17). It is never re-based to
  survivors.
- **Maturity cutoff is the window end** (2018-08-31). A cell beyond it is `NULL`, not 0
  (A-16): 78 cells are NULL in this build.

### 4.2 What month-n retention means here

KPI-C-08 defines retention as *customers with ≥1 delivered order **in** month n*, divided
by cohort size. This is **point-in-time activity, not cumulative survival**. With 97%
one-time buyers, month-1 values of 0.18–0.72% are the expected shape — not a
calculation error, and not "97% churn in month 1". A cumulative "retained by month n"
measure would be a different KPI; it is not silently substituted here, because that would
change the definition behind a frozen ID.

`mart.cohort_summary.repeat_rate_pct` is the more interpretable per-cohort figure: the
share of a cohort that ever bought a second time (3.00% overall).

### 4.3 Small cohorts (A-15)

Threshold set at **30 customers** and applied as a flag, never a filter. At n=30 one
customer moves a rate by 3.3pp, so below that the line is noise. Measured: **0 of 20
cohorts fall below 30** (smallest is 718), so the guard is present but currently inert —
stated rather than implied.

---

## 5. KPI results

| KPI | Measure | Value |
|---|---|---|
| C-01 | New customers (sum across months) | 93,104 (each once) |
| C-02 | New-customer revenue share | per month in `mart.customer_monthly` |
| C-03 | Repeat-purchase rate | **3.00%** |
| C-04 | Purchase frequency (orders per customer) | **1.03** |
| C-05 | Median inter-purchase interval | **29 days** (repeat buyers only) |
| C-06 | Second order within 90 days | **2.28%** of 75,448 eligible |
| C-07 | Cohort size | 20 cohorts, 718–7,061 customers (none below the flag threshold) |
| C-08 | Cohort retention, month n | 0.18–0.72% at month 1 (see §4.2); NULL for the 2018-08 cohort, whose month 1 is past the window |
| C-09 | Lapse proxy (>180 days) | **70.78%** |
| C-10–C-13 | R/F/M and scores | `mart.customer_rfm` |
| C-14 | Segment | 10 labels, every customer exactly one |
| C-15 | Segment revenue share | sums to 100.00% of KPI-R-04 |

C-06's denominator is customers whose first order is ≥90 days before the window end.
Recent acquirers are excluded, not counted as failures: without that guard the rate falls
every time acquisition rises, which is an artefact rather than a signal.

---

## 6. Verification

| Check | What it proves |
|---|---|
| `DQ-cust_rfm-01` | Base population equals the star's distinct customers (93,104) |
| `DQ-cust_rfm-02` | All five buckets present in R, F and M |
| `DQ-cust_rfm-03` | `recency_days` = snapshot − last order, for every row |
| `DQ-cust_rfm-04/05` | `sum(frequency)` = orders; item value and net revenue reconcile separately |
| `DQ-cust_rfm-06` | Map is a function; all 10 labels occur |
| `DQ-cust_rfm-07` | 10 segments cover the base and sum to KPI-R-04 |
| `DQ-cust_rfm-08` | F=1 share measured (97.00%) for the A-13 record |
| `DQ-cust_rfm-09` | **Ties never split** in R, F or M |
| `DQ-cust_monthly-01` | New customers counted exactly once across months |
| `DQ-cohort-01` | Snapshot frozen, equals max purchase + 1, no placeholder |
| `DQ-cohort-02` | Every customer in exactly one cohort |
| `DQ-cohort-03` | Month-0 retention exactly 100% |
| `DQ-cohort-04` | Immature cells NULL, mature cells populated (both directions) |
| `DQ-cohort-05/06` | Rate bounded 0–100; small cohorts flagged not dropped |
| `DQ-cohort-07` | Summary milestones equal the grid, NULLs included |

Plus: **idempotent** (identical counts and sums across two builds) and
`pytest tests/test_customers.py` → 7 passed.

---

## 7. What this layer may and may not support

**May:** quote repeat rate, frequency, median inter-purchase, segment sizes and revenue
shares, cohort sizes, and the maturity-guarded C-06.

**May not:**

- Call low month-n retention "churn". It is monthly activity; C-09 is a lapse *proxy*.
- Present RFM scores as stable customer attributes across refreshes.
- Rank segments as a loyalty pyramid (§3.3) or claim "Champions drive revenue" — 9
  customers hold 0.05%.
- Compare cohorts without the maturity guard (recent cohorts cannot have month-12 data).
- Attach any causal statement to acquisition, retention or lapse (A-25).

---

## 8. Phase 6 gate

| Requirement | Evidence | Status |
|---|---|---|
| RFM method verified | scores, recency arithmetic, tie rule, 10-label map (`DQ-cust_rfm-02/03/06/09`) | PASS |
| Segments exhaustive and revenue-reconciled | `DQ-cust_rfm-07` equals KPI-R-04 to the cent | PASS |
| Immature-cohort guard in place | 78 NULL cells, both-direction assertion (`DQ-cohort-04`) | PASS |
| Fixed denominator | month-0 = 100%, never re-based (`DQ-cohort-03`) | PASS |
| Small-cohort flag | threshold 30 applied, 0 cohorts below (`DQ-cohort-06`) | PASS |
| Snapshot frozen | equals max purchase + 1, stored in `meta.parameters` (`DQ-cohort-01`) | PASS |
| Assertions | 17 checks, 0 failed, 0 blocking | PASS |
| Idempotent rebuild | identical fingerprints | PASS |
| Tests | 7 customer tests pass; 23 earlier tests still pass | PASS |

**Gate: passed.** Phase 7 (funnel and event analytics) may proceed.
