# Customer Analytics Validation Report

| Field | Value |
|---|---|
| Run ID | `1862abdc-86f6-4afd-a15c-ba8abb106d4c` |
| Generated | 2026-11-11 19:09:45 UTC |
| Snapshot (A-12) | 2018-10-18 |
| Window | 2017-01-01 → 2018-08-31 |
| Assertions | 18 |
| Passed | 18 |
| Failed | 0 (0 blocking) |
| Build time | 4.0s |

**Verdict:** all blocking assertions passed; RFM arithmetic, segment coverage, cohort denominators and the maturity guard all verified.

## 1. Loaded tables

| Table | Rows |
|---|---:|
| `mart.customer_rfm` | 93,104 |
| `mart.rfm_segment_summary` | 10 |
| `mart.rfm_segment_m_band` | 31 |
| `mart.cohort_retention` | 260 |
| `mart.cohort_summary` | 20 |
| `mart.customer_monthly` | 20 |
| `mart.customer_summary` | 1 |

## 2. Headline figures

| Measure | Value |
|---|---|
| Customers with a delivered order (base) | 93,104 |
| Delivered orders | 96,211 |
| Net revenue (KPI-R-04) | 15,373,120.01 |
| Orders per customer (C-04) | 1.03 |
| Repeat rate (C-03) | 3.00% |
| Second order within 90 days (C-06) | 2.28% of 75,448 eligible |
| Median inter-purchase (C-05) | 29.00 days |
| Lapse proxy (C-09) | 70.78% |
| F=1 share (A-13) | 97.00% |
| Largest segment | New Customers (52.28% of revenue) |
| Cohorts | 20 (0 below 30 customers) |
| Mean month-1 retention | 0.48% |
| Immature cohort cells (NULL by design) | 78 |

## 3. Failed assertions

None.

## 4. All assertions

| Check | Table | Rule | Severity | Expected | Actual | Status |
|---|---|---|---|---|---|---|
| `DQ-cohort-01` | `meta.parameters` | business_rule | blocking | rfm_snapshot_date = MAX(purchase) + 1, no PENDING placeholder | 2018-10-18 vs 2018-10-18 | PASS |
| `DQ-cohort-02` | `mart.cohort_summary` | reconciliation | blocking | every customer belongs to exactly one cohort (C-07) | 93104 vs 93104 | PASS |
| `DQ-cohort-03` | `mart.cohort_retention` | business_rule | blocking | month-0 retention is exactly 100% | 0 cohorts deviate | PASS |
| `DQ-cohort-04` | `mart.cohort_retention` | completeness | blocking | immature cells are NULL and mature cells are populated (A-16) | 0 mature blanks, 0 immature values | PASS |
| `DQ-cohort-05` | `mart.cohort_retention` | range | blocking | retention between 0 and 100 | 0 out of range | PASS |
| `DQ-cohort-06` | `mart.cohort_retention` | business_rule | blocking | sub-30 cohorts flagged rather than deleted (A-15) | 0 rows mislabelled | PASS |
| `DQ-cohort-07` | `mart.cohort_summary` | reconciliation | blocking | m1/m12 in the summary equal the grid values, NULLs included | 0 mismatches | PASS |
| `DQ-cohort-08` | `mart.cohort_retention` | governance | blocking | cohort marts carry PROXY provenance_tag on every row (DR-08) | 0 rows mislabelled | PASS |
| `DQ-cust_monthly-01` | `mart.customer_monthly` | reconciliation | blocking | new customers are counted exactly once across months (C-01) | 93104/93104 new; 94930 active slots | PASS |
| `DQ-cust_rfm-01` | `mart.customer_rfm` | completeness | blocking | one row per customer with a delivered order in the window | 93104 vs 93104 | PASS |
| `DQ-cust_rfm-02` | `mart.customer_rfm` | business_rule | blocking | NTILE(5) produces buckets 1..5 in R, F and M | R 1-5, F 1-5, M 1-5 | PASS |
| `DQ-cust_rfm-03` | `mart.customer_rfm` | business_rule | blocking | recency_days = snapshot - last_order_date (A-12) | 0 rows off | PASS |
| `DQ-cust_rfm-04` | `mart.customer_rfm` | reconciliation | blocking | sum(frequency) = distinct delivered orders | 96211 vs 96211 | PASS |
| `DQ-cust_rfm-05` | `mart.customer_rfm` | reconciliation | blocking | item value and net revenue each reconcile to the star | item 13181027.13/13181027.13, net 15373120.01/15373120.01 | PASS |
| `DQ-cust_rfm-06` | `mart.customer_rfm` | business_rule | blocking | each (R,F) cell maps to one segment and all 10 labels occur (A-14) | 0 ambiguous cells, 10 labels present | PASS |
| `DQ-cust_rfm-07` | `mart.rfm_segment_summary` | reconciliation | blocking | 10 segments cover the base and sum to realised revenue (C-15) | 10 segments, 93104/93104 customers, 15373120.01/15373120.01 revenue | PASS |
| `DQ-cust_rfm-08` | `mart.customer_rfm` | observation | warning | F=1 share recorded for the A-13 tie discussion | 97.00% of customers score F=1 | PASS |
| `DQ-cust_rfm-09` | `mart.customer_rfm` | business_rule | blocking | ties are never split: equal value -> equal score in R, F and M (A-13) | 0/0/0 split values | PASS |

## 5. Interpretation notes

- **The retention denominator never moves.** Month *n* is divided by month-0 cohort size (A-17); re-basing to survivors is the most common way retention charts flatter later months, and it is structurally impossible here.
- **Immature cells are NULL, not zero** (A-16). `DQ-cohort-04` fails in both directions: a mature blank or an immature value. Zero would render as total churn.
- **RFM scores are relative, not absolute.** NTILE(5) splits exact ties by `customer_unique_id`, so a rebuild is reproducible; adding customers can still move a bucket boundary. Scores compare customers within this snapshot only.
- **The F=1 share is reported, not assumed.** A-13 predicted ~96.9%; the measured value is above and is stored on the summary card so the tie discussion is auditable.

