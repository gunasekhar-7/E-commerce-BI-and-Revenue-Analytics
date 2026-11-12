# Semantic Layer Validation Report

| Field | Value |
|---|---|
| Run ID | `153b0d95-67b5-465d-ad7c-26ce53cc255c` |
| Generated | 2026-11-11 19:10:04 UTC |
| Reconciliations | 18 |
| At zero variance | 18 |
| Failing | 0 |
| DAX measures in library | 44 |
| Build time | 7.2s |

**Verdict:** every measure reconciles to its governed baseline at zero variance. The DAX text itself has NOT been executed: Power BI Desktop is not installed on this machine (A-60), so the DAX-to-SQL comparison is a pre-flight over the SQL twin, not a runtime check inside the model.

## 1. Reconciliations

| Check | Page | Pillar | Measure | Path | Baseline source | Baseline | Semantic | Variance | Status |
|---|---|---|---|---|---|---:|---:|---:|---|
| `R-04` | 1 | Revenue | Net Revenue | star | `mart.revenue_monthly` | 15,373,120.0100 | 15,373,120.0100 | 0.0000 | PASS |
| `R-04-AOV` | 1 | Revenue | AOV | star | `mart.revenue_monthly` | 159.7900 | 159.7900 | 0.0000 | PASS |
| `R-06` | 1 | Revenue | Cancellation Leak % | star | `mart.order_status_summary` | 0.6500 | 0.6500 | 0.0000 | PASS |
| `R-07` | 1 | Revenue | Delivered Orders | star | `mart.revenue_monthly` | 96,211.0000 | 96,211.0000 | 0.0000 | PASS |
| `R-14` | 1 | Revenue | Revenue MA3 | star | `mart.revenue_monthly` | 1,008,425.7400 | 1,008,425.7400 | 0.0000 | PASS |
| `F-01` | 2 | Funnel | Sessions | star | `mart.funnel_summary` | 490,398.0000 | 490,398.0000 | 0.0000 | PASS |
| `F-07` | 2 | Funnel | User Conversion % | star | `mart.funnel_summary` | 5.2310 | 5.2310 | 0.0000 | PASS |
| `F-08` | 2 | Funnel | Cart-to-Purchase % | mart | `mart.funnel_summary` | 58.9870 | 58.9870 | 0.0000 | PASS |
| `F-EVENTS` | 2 | Funnel | Events | star | `mart.event_type_daily` | 884,312.0000 | 884,312.0000 | 0.0000 | PASS |
| `C-01` | 3 | Customer | Customers | star | `mart.customer_summary` | 93,104.0000 | 93,104.0000 | 0.0000 | PASS |
| `C-03` | 3 | Customer | Repeat Rate % | mart | `mart.customer_summary` | 3.0000 | 3.0000 | 0.0000 | PASS |
| `C-08` | 3 | Customer | Cohort Retention Month 1 % | mart | `mart.cohort_summary` | 0.4800 | 0.4800 | 0.0000 | PASS |
| `C-15` | 4 | Customer | Segment Revenue | mart | `mart.rfm_segment_summary` | 15,373,120.0100 | 15,373,120.0100 | 0.0000 | PASS |
| `P-01` | 5 | Profitability | Modelled COGS [MODELLED] | mart | `mart.profitability_category` | 8,567,667.6900 | 8,567,667.6900 | 0.0000 | PASS |
| `P-03` | 5 | Profitability | Gross Margin % [MODELLED] | mart | `mart.profitability_category` | 35.0000 | 35.0000 | 0.0000 | PASS |
| `D-03` | 6 | Discount | Discounted Band Revenue | mart | `mart.discount_band_summary` | 13,181,027.1300 | 13,181,027.1300 | 0.0000 | PASS |
| `D-04` | 6 | Discount | AOV by Band [MODELLED] | mart | `mart.discount_band_summary` | 131.0400 | 131.0400 | 0.0000 | PASS |
| `D-07` | 6 | Discount | AOV by Installment Band | mart | `mart.installment_mix` | 120.2100 | 120.2100 | 0.0000 | PASS |

## 2. Failures

None — variance is 0.0000 on all checks.

## 3. Paths exercised

| Path | Meaning | Checks |
|---|---|---:|
| `star` | recomputed from the fact tables, which is what a DAX measure over the model does | 9 |
| `mart` | re-aggregated from the presentation table with a different expression | 9 |

## 4. Measure library

`powerbi/measures.dax` defines **44** measures across the Revenue, Customer, Profitability, Discount, Funnel and Governance folders.

```text
Net Revenue
Gross Item Revenue
Freight Revenue
Delivered Orders
AOV
Active Customers
Revenue per Active Customer
Revenue MoM %
Revenue MA3
Top 20% Category Share
Cancellation Leak %
Customers
Repeat Rate %
Orders per Customer
Median Inter-Purchase Days
Second Order 90d %
Lapse Rate %
Segment Revenue Share
Cohort Retention M1 %
Cohort Size
Immature Cohort Cells
Modelled COGS [MODELLED]
Gross Profit [MODELLED]
Gross Margin % [MODELLED]
Margin Low % [MODELLED]
Margin High % [MODELLED]
Band Revenue Share [MODELLED]
AOV by Band [MODELLED]
Max Mix Shift [MODELLED]
AOV by Installment Band
Sessions
View Sessions
Cart Sessions
Purchase Sessions
Product View Rate %
Add-to-Cart %
Cart-to-Purchase %
Session Conversion %
User Conversion %
Prior-Purchase Conversion %
Sessions Without a View %
Reconciliation Checks
Reconciliations Passing
Blocked KPI Count
```

## 5. Limitations

- **DAX has not run.** No Power BI Desktop on this machine, and no DAX engine is available in Python. Calling this a *DAX-to-SQL* reconciliation would overstate what was verified; it is a reconciliation of each measure's **SQL twin** against the governed mart, with the DAX text stored beside it for the Desktop pass.
- **Model is a specification, not a .pbix.** `powerbi/model.md` lists every table, relationship and hidden column. It has not been opened in Desktop.
- **RLS is documented, not tested.** The role exists on paper only; enabling it would make the published numbers unverifiable by a reviewer.

