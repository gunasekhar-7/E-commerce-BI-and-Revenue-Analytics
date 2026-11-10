# Semantic model specification (Power BI Desktop, Import mode)

**Phase:** 8 · **Built from:** `mart.*`, `warehouse.*`, `funnel.*`
**Companion files:** `powerbi/measures.dax` (36 measures), `mart.bi_reconciliation` (the gate)

> **Status note.** Power BI Desktop is not installed on the machine this project was
> built on, so the model below is a **specification**, not an exported `.pbix`. The DAX
> library has not been executed; every measure's SQL twin has been executed against the
> database and reconciled to zero variance (A-60). See §8.

---

## 1. Design rules

1. **Two subject areas, two calendars, no relationship between them.** 'Date Sales'
   covers 2016-09-04 → 2018-10-18; 'Date Funnel' covers 2020-09-24 → 2021-02-28. A funnel
   visual cannot be sliced by a sales date (ADR-0001, A-59).
2. **Import mode.** ~1.9M rows total; DirectQuery would add latency for no benefit and
   break the two-calendar separation less cleanly.
3. **Star first, marts as conformed summaries.** Fact-grain tables support drill-through;
   the marts are the governed numbers the measures reconcile to.
4. **Every modelled object is visible as modelled.** Model tables sourced from `ext.*` or
   `mart.profitability_*` / `margin_sensitivity` / `discount_band_summary` carry
   `[MODELLED]` in the table or measure name, and `is_synthetic = true` on every row.
5. **Hide plumbing.** Keys, `provenance_tag`, `is_synthetic`, `load_run_id`, `loaded_at`
   are hidden from report view.

---

## 2. Tables

| Model table | Source | Rows | Role |
|---|---|---:|---|
| `Date Sales` | `warehouse.dim_date` filtered to 2016-09-04 → 2018-10-18 | 775 | date table (sales) |
| `Date Funnel` | `warehouse.dim_date` filtered to 2020-09-24 → 2021-02-28 | 158 | date table (funnel) |
| `Sales` | `warehouse.fact_sales` | 112,650 | fact |
| `Product` | `warehouse.dim_product` | 32,951 | dimension |
| `Customer` | `warehouse.dim_customer` | 96,096 | dimension |
| `Order Status` | `warehouse.dim_order_status` | 8 | dimension |
| `Seller` | `warehouse.dim_seller` | 3,095 | dimension |
| `Revenue Monthly` | `mart.revenue_monthly` | 20 | summary |
| `Revenue by Category` | `mart.revenue_by_category` | 74 | summary |
| `Revenue by State` | `mart.revenue_by_state` | 27 | summary |
| `Seller Performance` | `mart.seller_performance` | 2,945 | summary |
| `Order Status Summary` | `mart.order_status_summary` | 6 | summary |
| `Installment Mix` | `mart.installment_mix` | 6 | summary |
| `Profitability [MODELLED]` | `mart.profitability_category` | 222 | modelled |
| `Margin Sensitivity [MODELLED]` | `mart.margin_sensitivity` | 74 | modelled |
| `Discount Bands [MODELLED]` | `mart.discount_band_summary` | 5 | modelled |
| `Customer Summary` | `mart.customer_summary` | 1 | scorecard |
| `RFM` | `mart.customer_rfm` | 93,104 | customer detail |
| `RFM Segments` | `mart.rfm_segment_summary` | 10 | summary |
| `Cohorts` | `mart.cohort_summary` | 20 | summary |
| `Cohort Retention` | `mart.cohort_retention` | 260 | grid |
| `Customer Monthly` | `mart.customer_monthly` | 20 | summary |
| `Funnel Summary` | `mart.funnel_summary` | 1 | scorecard |
| `Funnel Stages` | `mart.funnel_stage_summary` | 3 | summary |
| `Funnel Daily` | `mart.funnel_daily` | 158 | summary |
| `Funnel Categories` | `mart.funnel_category` | 108 | summary |
| `Funnel Price Bands` | `mart.funnel_price_band` | 5 | summary |
| `Funnel User Types` | `mart.funnel_user_type` | 2 | summary |
| `Events` | `funnel.fact_funnel_events` | 884,312 | fact |
| `Sessions` | `funnel.fact_funnel_sessions` | 490,398 | fact |
| `Event Mix` | `mart.event_type_daily` | 474 | summary |
| `Session Depth` | `mart.funnel_session_depth` | 6 | summary |
| `Reconciliation` | `mart.bi_reconciliation` | 16 | governance |

---

## 3. Relationships

| From | To | Cardinality | Cross-filter | Active |
|---|---|---|---|---|
| `Sales`[purchase_date_key] | `Date Sales`[date_key] | many-to-one | single | yes |
| `Sales`[product_sk] | `Product`[product_sk] | many-to-one | single | yes |
| `Sales`[customer_sk] | `Customer`[customer_sk] | many-to-one | single | yes |
| `Sales`[status_sk] | `Order Status`[status_sk] | many-to-one | single | yes |
| `Sales`[seller_sk] | `Seller`[seller_sk] | many-to-one | single | yes |
| `Revenue Monthly`[month_date] | `Date Sales`[full_date] | many-to-one | single | yes |
| `Customer Monthly`[month_date] | `Date Sales`[full_date] | many-to-one | single | yes |
| `RFM`[first_order_date] | `Date Sales`[full_date] | many-to-one | single | yes |
| `Funnel Daily`[date_key] | `Date Funnel`[date_key] | many-to-one | single | yes |
| `Event Mix`[date_key] | `Date Funnel`[date_key] | many-to-one | single | yes |
| `Events`[event_date_key] | `Date Funnel`[date_key] | many-to-one | single | yes |

**Deliberately absent relationships**

- `Date Sales` ↔ `Date Funnel` — none, by design (ADR-0001).
- Any `Funnel*` table ↔ any `Sales`/`Revenue*`/`Customer*` table — none.
- `Revenue by Category`, `Revenue by State`, `Seller Performance`, `RFM Segments`,
  `Cohorts`, `Funnel Categories`, `Funnel Price Bands`, `Funnel User Types`,
  `Session Depth` — standalone summaries. They are **not** dimension-linked to the facts,
  because each is an independently governed aggregate with its own grain; joining them to
  a slicer would fan out and double-count.

---

## 4. Date tables

Both are marked as date tables. `Date Sales[full_date]` is the date column used by
time-intelligence; `Date Funnel[full_date]` has time intelligence **disabled** in the
report (`Auto date/time` off) because the funnel is a 158-day window, not a fiscal calendar.

`Date Sales` carries `is_window_complete`, so a visual can grey out the taper months
rather than showing a fall that is an artefact of the window.

---

## 5. Hierarchies and drill paths

| Hierarchy | Levels |
|---|---|
| `Date Sales` | Year → Quarter → Month → Day |
| `Category` | `Product[category_l1]` → `Product[category_code]` |
| `Cohort` | Cohort month → month index |
| `Funnel stage` | `Funnel Stages[stage_order]` → `stage_label` |

Drill-through pages: Category detail (from page 1), Segment detail (page 4),
Stage detail (page 2).

---

## 6. Row-level security

One role, `Region — state`, filtering `Revenue by State[state]` and
`Customer[state]` to `USERPRINCIPALNAME()`-mapped regions via a small `State → Region`
table. Not enabled by default: the delivered report is a portfolio artefact, and an
enabled RLS role would make the published numbers unverifiable by a reviewer. Documented
so the capability is visible, not claimed as tested.

---

## 7. Page-to-model mapping

| Page | Primary tables | Calendar |
|---|---|---|
| 1 Executive revenue | `Revenue Monthly`, `Revenue by Category`, `Revenue by State`, `Order Status Summary`, `Sales` | `Date Sales` |
| 2 Funnel & conversion | `Funnel Summary`, `Funnel Stages`, `Funnel Daily`, `Funnel Categories`, `Funnel Price Bands`, `Funnel User Types`, `Session Depth`, `Events` | `Date Funnel` |
| 3 Cohorts & retention | `Customer Summary`, `Cohort Retention`, `Cohorts`, `Customer Monthly` | `Date Sales` |
| 4 RFM segments | `RFM`, `RFM Segments`, `Customer Summary` | `Date Sales` |
| 5 Profitability `[MODELLED]` | `Profitability [MODELLED]`, `Margin Sensitivity [MODELLED]`, `Revenue by Category` | `Date Sales` |
| 6 Discount & governance | `Discount Bands [MODELLED]`, `Installment Mix`, `Reconciliation` | `Date Sales` |

---

## 8. What is and is not verified

| Claim | Evidence |
|---|---|
| Every measure's definition matches a governed mart | `mart.bi_reconciliation`, 16 rows, zero variance |
| The two subject areas cannot be cross-filtered | no relationship exists between the calendar tables; `tests/test_semantic.py` asserts the spec declares none |
| No measure blends funnel and sales objects | static check over `powerbi/measures.dax` |
| The DAX itself computes these values | **NOT verified here** — no Power BI Desktop on this machine (A-60). Each measure's DAX text is stored beside its SQL twin so a Desktop session can confirm it in one pass |
