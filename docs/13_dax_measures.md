# 13 — Governed DAX measures

**Version:** 1.0 · **Phase:** 8 · **Source of truth:** `powerbi/measures.dax`
**Model:** `powerbi/model.md` · **Gate evidence:** `mart.bi_reconciliation`, `reports/07_semantic_validation.md`

> **Execution status (A-60).** Power BI Desktop is not installed on the build machine, so
> **no measure in this document has been executed as DAX**. Each one has an SQL twin that
> runs against PostgreSQL and reconciles to its governed mart at zero variance. The DAX is
> therefore *unverified syntax and semantics* until a Desktop session runs it — this page
> says so rather than presenting the numbers as DAX output.

The report prints the library count on every run, so the measure total is never
hand-maintained here.

---

## 1. Rules every measure follows

1. **Name matches the KPI dictionary.** A measure whose name does not match
   `02_kpi_dictionary.md` is a defect even if the number is right
   (`05_naming_conventions.md` §8).
2. **Ratios end in `%`**; time comparisons end in `MoM %` / `MA3`.
3. **Modelled objects carry `[MODELLED]`** in the display name, and the page shows a
   banner. Three marts are modelled: profitability, margin sensitivity, discount bands.
4. **No measure spans the two subject areas.** A funnel measure reads only `Sessions`,
   `Events` and the funnel marts; a sales measure never reads them. `tests/test_semantic.py`
   asserts this statically.
5. **Explicit denominators.** `Product View Rate %`, `Add-to-Cart %`, `Cart-to-Purchase %`
   and `Session Conversion %` each divide by a different population, and each says which.

---

## 2. Measure catalogue

### Revenue (page 1)

| Measure | KPI | DAX core | SQL twin |
|---|---|---|---|
| `Net Revenue` | R-04 | `CALCULATE ( SUMX ( 'Sales', price + freight_value ), 'Order Status'[is_realised] = TRUE (), 'Date Sales'[is_window_complete] = TRUE () )` | `R-04`, zero variance |
| `Gross Item Revenue` | R-03 | `CALCULATE ( SUM ( 'Sales'[price] ), is_realised, is_window_complete )` | derived from R-04 |
| `Freight Revenue` | R-13 | `CALCULATE ( SUM ( 'Sales'[freight_value] ), is_realised, is_window_complete )` | derived from R-04 |
| `Delivered Orders` | R-07 | `CALCULATE ( DISTINCTCOUNT ( 'Sales'[order_id] ), is_realised, is_window_complete )` | `R-07`, zero variance |
| `AOV` | R-04/R-07 | `DIVIDE ( [Net Revenue], [Delivered Orders] )` | `R-04-AOV`, zero variance |
| `Active Customers` | R-09 | `CALCULATE ( DISTINCTCOUNT ( 'Sales'[customer_sk] ), is_realised, is_window_complete )` | `C-01` |
| `Revenue per Active Customer` | — | `DIVIDE ( [Net Revenue], [Active Customers] )` | derived |
| `Revenue MoM %` | R-10 | `DIVIDE ( [Net Revenue] - CALCULATE ( [Net Revenue], DATEADD ( …, -1, MONTH ) ), … )` | mart column `mom_pct` |
| `Revenue MA3` | R-14 | `AVERAGEX ( month table over DATESINPERIOD ( …, -3, MONTH ), [Net Revenue] )` | `R-14`, zero variance |
| `Top 20% Category Share` | R-11 | `DIVIDE ( top-20% item revenue, total item revenue )` | mart column |
| `Cancellation Leak %` | R-06 | `DIVIDE ( value where is_leak, value ALL ( 'Order Status' ) )` | `R-06`, zero variance |

**R-06 is the one that nearly slipped.** The first SQL twin used *not delivered* as the
numerator and returned 2.62% against a governed 0.65%. The difference is the seven
in-flight statuses (`approved`, `created`, `invoiced`, `processing`, `shipped`): they are
not realised, but they are not lost. The measure now filters
`dim_order_status.status_group = 'lost'`, which is canceled + unavailable.

### Customer (pages 3, 4)

| Measure | KPI | Note |
|---|---|---|
| `Customers` | C-01 | `DISTINCTCOUNT` over the customer dimension; reconciles to 93,104 |
| `Repeat Rate %` | C-03 | over `RFM[is_repeat]`; reconciles to 3.00% |
| `Orders per Customer` | C-04 | `DIVIDE ( SUM ( order_count ), SUM ( customer_count ) )` |
| `Median Inter-Purchase Days` | C-05 | **snapshot-level only** — computed in the pipeline, not sliceable |
| `Second Order 90d %` | C-06 | maturity-guarded denominator; recent acquirers excluded |
| `Lapse Rate %` | C-09 | proxy, not churn (A-34) |
| `F=1 Share %` | A-13 | 97.00%; carried so the tie rule stays auditable |
| `Segment Revenue Share` | C-15 | reconciles to KPI-R-04 exactly |
| `Cohort Retention M1 %` | C-08 | fixed month-0 denominator (A-17) |
| `Cohort Size` | C-07 | |
| `Immature Cohort Cells` | A-16 | should read 78; a drop means the grid lost its NULLs |

`Median Inter-Purchase Days` uses `MAX` over the one-row scorecard. A reviewer will ask
why a "median" is not computed in DAX: because the inter-purchase distribution needs order
dates the RFM table does not carry, and recomputing it per visual would disagree with the
pipeline. The card is labelled "snapshot".

### Profitability `[MODELLED]` (page 5)

| Measure | KPI | Note |
|---|---|---|
| `Modelled COGS [MODELLED]` | P-01 | `SUMX ( …, ROUND ( item_revenue * cost_ratio, 2 ) )` |
| `Gross Profit [MODELLED]` | P-02 | |
| `Gross Margin % [MODELLED]` | P-03 | 35.0% at central scenario |
| `Margin Low % [MODELLED]` / `Margin High % [MODELLED]` | P-04 | the range is the finding; a point estimate is not available |

The `ROUND` inside `SUMX` is deliberate: rounding the total instead of each row leaves a
6-cent gap against the mart (measured, and the reason the first reconciliation failed).
A reconciliation that tolerates a silent 6 cents is not a reconciliation.

### Discount (page 6)

| Measure | KPI | Note |
|---|---|---|
| `Band Revenue Share [MODELLED]` | D-03 | real revenue, invented band label (A-22) |
| `AOV by Band [MODELLED]` | D-04 | |
| `Max Mix Shift [MODELLED]` | A-24 | 0.0762 measured; a guard, not a finding |
| `AOV by Installment Band` | D-07 | the only real financing lever |

### Funnel (page 2)

| Measure | KPI | Denominator |
|---|---|---|
| `Sessions` | F-01 | — (490,398; reconciles) |
| `View Sessions` / `Cart Sessions` / `Purchase Sessions` | F-03/04/06 | — |
| `Product View Rate %` | F-03 | **all sessions** (99.584%, A-54) |
| `Add-to-Cart %` | F-04 | view sessions (8.451%) |
| `Cart-to-Purchase %` | F-08 | cart sessions (58.987%; reconciles) |
| `Session Conversion %` | F-06 | all sessions (4.964%) |
| `User Conversion %` | F-07 | identified users (5.231%; reconciles) |
| `Prior-Purchase Conversion %` | A-56 | prior-purchase sessions (24.34%) |
| `Sessions Without a View %` | F5 | 0.42%; a card, not a footnote |

`Session Conversion %` and `User Conversion %` are both present because they answer
different questions. Showing one as "the" conversion rate is a defect, so neither is
marked as primary.

### Governance (page 6)

| Measure | Meaning |
|---|---|
| `Reconciliation Checks` | 18 |
| `Reconciliations Passing` | must equal the above |
| `Blocked KPI Count` | 2 (KPI-F-05, KPI-F-09) — a missing metric is not a zero |

---

## 3. Browser-only limitations baked into the measures

- No measure returns a currency-labelled funnel price: REES46's `price` has no documented
  currency (A-46), so `Funnel Price Bands` are described as quintiles.
- No measure divides funnel sessions by sales revenue (ADR-0001).
- No measure derives a checkout or removal rate: those stages do not exist (A-45).

---

## 4. What remains for a Desktop session

| Step | Why it cannot be done here |
|---|---|
| Load `measures.dax` into the model | No Power BI Desktop installed |
| Confirm all 16 measures return the reconciled values | requires the DAX engine |
| Verify time intelligence on `Date Sales` | marked date table, untested |
| Confirm page 2 cannot be sliced by `Date Sales` | model has no such relationship; untested |
| Test the RLS role | documented only |

A-60 carries this as `VERIFY`, due at the Phase 10 clean-clone run.
