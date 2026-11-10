# Insight Traceability Report

| Field | Value |
|---|---|
| Run ID | `23dfbfca-24a6-47de-88ca-e475e6d41641` |
| Generated | 2026-11-10 18:45:26 UTC |
| Claims | 25 |
| Reproduced exactly | 25 |
| Findings | 5 |
| Markers in reports | 25 |
| Untraced numeric lines | 0 |

**Verdict:** traceability holds — every published number re-executes from its cited query, every numeric sentence in the report carries a claim id, and every claim is used.

## 1. Claims

| Claim | Finding | Section | Value | Unit | Verified | Var | Provenance | KPI | Source |
|---|---|---|---:|---|---:|---:|---|---|---|
| `C-01` | F1 | headline | 15,373,120.0100 | BRL | 15,373,120.01 | 0.0 | REAL | KPI-R-04 | `mart.revenue_monthly` |
| `C-02` | F1 | support | 20.0000 | months | 20.0 | 0.0 | REAL | KPI-R-01 | `mart.revenue_monthly` |
| `C-03` | F1 | support | 96,211.0000 | count | 96,211.0 | 0.0 | REAL | KPI-R-07 | `mart.revenue_monthly` |
| `C-04` | F1 | support | 159.7900 | BRL | 159.79 | 0.0 | REAL | KPI-R-04 | `mart.revenue_monthly` |
| `C-05` | F1 | headline | 76.3300 | % | 76.33 | 0.0 | REAL | KPI-R-11 | `mart.revenue_by_category` |
| `C-06` | F1 | support | 9.3300 | % | 9.33 | 0.0 | REAL | KPI-R-11 | `mart.revenue_by_category` |
| `C-07` | F2 | headline | 38.3600 | % | 38.36 | 0.0 | REAL | KPI-R-12 | `mart.revenue_by_state` |
| `C-08` | F2 | support | 4.4000 | % | 4.4 | 0.0 | REAL | KPI-R-12 | `mart.revenue_by_state` |
| `C-09` | F2 | support | 13.2900 | % | 13.29 | 0.0 | REAL | KPI-R-12 | `mart.revenue_by_state` |
| `C-10` | F2 | headline | 11.6600 | % | 11.66 | 0.0 | REAL | KPI-R-12 | `mart.revenue_by_state` |
| `C-11` | F3 | headline | 3.0000 | % | 3.0 | 0.0 | REAL | KPI-C-03 | `mart.customer_summary` |
| `C-12` | F3 | support | 1.0300 | count | 1.03 | 0.0 | REAL | KPI-C-04 | `mart.customer_summary` |
| `C-13` | F3 | headline | 97.0000 | % | 97.0 | 0.0 | REAL | A-13 | `mart.customer_summary` |
| `C-14` | F3 | support | 2.2800 | % | 2.28 | 0.0 | REAL | KPI-C-06 | `mart.customer_summary` |
| `C-15` | F3 | support | 29.0000 | days | 29.0 | 0.0 | REAL | KPI-C-05 | `mart.customer_summary` |
| `C-16` | F3 | support | 0.4800 | % | 0.48 | 0.0 | REAL | KPI-C-08 | `mart.cohort_summary` |
| `C-17` | F4 | headline | 35.0000 | % | 35.0 | 0.0 | MODELLED | KPI-P-03 | `mart.profitability_category` |
| `C-18` | F4 | support | 25.0000 | % | 25.0 | 0.0 | MODELLED | KPI-P-04 | `mart.profitability_category` |
| `C-19` | F4 | support | 45.0000 | % | 45.0 | 0.0 | MODELLED | KPI-P-04 | `mart.profitability_category` |
| `C-20` | F5 | headline | 490,398.0000 | count | 490,398.0 | 0.0 | REAL | KPI-F-01 | `mart.funnel_summary` |
| `C-21` | F5 | support | 8.4510 | % | 8.451 | 0.0 | REAL | KPI-F-04 | `mart.funnel_summary` |
| `C-22` | F5 | headline | 58.9870 | % | 58.987 | 0.0 | REAL | KPI-F-08 | `mart.funnel_summary` |
| `C-23` | F5 | support | 4.9640 | % | 4.964 | 0.0 | REAL | KPI-F-06 | `mart.funnel_summary` |
| `C-24` | F5 | support | 5.2310 | % | 5.231 | 0.0 | REAL | KPI-F-07 | `mart.funnel_summary` |
| `C-25` | F1 | limitation | 2.0000 | count | 2.0 | 0.0 | BLOCKED | KPI-F-05 / KPI-F-09 | `mart.funnel_summary` |

## 2. Problems

None.


## 3. Provenance mix

| Provenance | Claims |
|---|---:|
| BLOCKED | 1 |
| MODELLED | 3 |
| REAL | 21 |

