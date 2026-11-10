# 14 — Dashboard design guide (6 pages)

**Version:** 1.0 · **Phase:** 8 · **Platform:** Power BI Desktop, Import mode
**Model:** `powerbi/model.md` · **Measures:** `powerbi/measures.dax` · **Docs:** `docs/13_dax_measures.md`

> Not built in Desktop. This is the build specification: a modeller can create the `.pbix`
> from `model.md` + `measures.dax` + this page. Every number quoted here is a measured
> value from the marts, not a mock-up.

---

## 1. Principles

1. **Two subject areas never share a canvas.** Pages 1/3/4/5/6 are Olist (2017-01-01 →
   2018-08-31); page 2 is REES46 (2020-09-24 → 2021-02-28). Page 2 carries its own period
   in the title, and its slicer is `Date Funnel`.
2. **Modelled is loud.** Page 5 is titled `Profitability [MODELLED]` and shows a banner:
   *"COGS is an assumption (45% / 35% / 25% margin band). This page is a scenario, not an
   observation."* Page 6 badges its band visuals the same way.
3. **Blocked is visible.** Page 6 lists KPI-F-05 and KPI-F-09 as BLOCKED with the reason.
   A blank space reads as zero; a labelled gap does not.
4. **Every visual can be traced.** Each page has a "Definition" tooltip that names the KPI
   ID and the mart grain.
5. **No 3D, no pie charts beyond two slices, no dual axes.** The audience is a hiring
   manager reading for judgement, not decoration.

---

## 2. Page 1 — Executive revenue (Olist)

**Question:** how much did we sell, to whom, and is it growing?
**Calendar:** `Date Sales`. **Slicers:** date range; category L1.

| Visual | Fields | Notes |
|---|---|---|
| 4 KPI cards | `Net Revenue`, `Delivered Orders`, `AOV`, `Active Customers` | each with a MoM delta |
| Line | `Date Sales[Month]` × `Net Revenue` + `Revenue MA3` | 20 months; taper months shaded |
| Bar (top 10) | `Revenue by Category[category_en]` × `revenue_share_pct` | top-20% categories = 76.33% of item revenue, annotated on the card |
| Bar | `Revenue by State[state]` × `net_revenue` | SP 38.36%, RJ 13.29% |
| Table | status × `order_value`, with the leak row highlighted | leak = 0.65% |
| Text box | "Delivered-order basis; cancelled/unavailable excluded from revenue (KPI-R-05)." | |

Drill-through: category → monthly trend for that category.

---

## 3. Page 2 — Funnel & conversion (REES46)

**Question:** where does the journey leak?
**Calendar:** `Date Funnel`. **Slicers:** date range only.

| Visual | Fields | Notes |
|---|---|---|
| Funnel (3 stages) | `Funnel Stages[session_count]` by `stage_order` | 488,360 → 41,270 → 24,344 |
| Caption | "3 observable stages · 2020-09-24 → 2021-02-28 · volume only, no revenue" | on canvas, not in a footnote |
| Cards | `Add-to-Cart %` 8.45% · `Cart-to-Purchase %` 58.99% · `Session Conversion %` 4.96% · `User Conversion %` 5.23% | |
| Line | `Funnel Daily[full_date]` × `session_conversion_pct` | edge days flagged, not removed |
| Bar | `Funnel Categories[category_code]` × `cart_to_purchase_pct` | `unknown` bucket shown first and labelled — it is 29.6% of pairs |
| Bar | `Funnel Price Bands[band_label]` × `purchase_rate_pct` | caption: "relative quintiles, undocumented currency (A-46)" |
| Bar | `Funnel User Types[user_type]` × `session_conversion_pct` | 24.34% vs 4.53%, labelled "selection, not effect" |
| Bar | `Session Depth[depth_bucket]` × `purchase_rate_pct` | monotone rise; note reverse causality is plausible |
| Card | `Sessions Without a View %` 0.42% | the F5 quirk, deliberately visible |

**Interaction rule:** no cross-filter from any funnel visual to any sales visual. There is
no relationship between the calendars, so this is enforced by the model, not by discipline.

---

## 4. Page 3 — Cohorts & retention (Olist)

**Question:** do cohorts come back?
**Calendar:** `Date Sales`. **Slicers:** cohort month.

| Visual | Fields | Notes |
|---|---|---|
| Matrix (heatmap) | rows `Cohorts[cohort_month]`, columns `Cohort Retention[month_index]`, values `retention_rate_pct` | **78 immature cells are blank, not 0** (A-16); conditional formatting must not colour NULL as low |
| Line | cohort month × `retention_m1_pct` | 0.18–0.72% |
| Cards | `Repeat Rate %` 3.00% · `Lapse Rate %` 70.78% (labelled "proxy, not churn") | |
| Bar | `Customer Monthly[month_label]` × new vs returning | |
| Callout | "97% of customers buy once. Retention here is structural, not a leak to fix." | |

The matrix is the one visual where a zero would be actively misleading: a missing
observation would render as total churn. The text box says which cells are unobservable.

---

## 5. Page 4 — RFM segments (Olist)

**Question:** who are the customers we have, and what do they contribute?

| Visual | Fields | Notes |
|---|---|---|
| Bar | `RFM Segments[segment]` × `customer_count` | New Customers 49,999; Champions 9 |
| Bar | `RFM Segments[segment]` × `revenue_share_pct` | sums to 100.00% |
| Scatter | `RFM[recency_days]` vs `RFM[monetary_item_value]`, size = frequency | sampling on for 93k points |
| Card | `F=1 Share %` 97.00% | names the A-13 tie rule in the tooltip |
| Callout | "Scores are quantiles within this snapshot; a score is not a stable customer attribute." | |

**Do not** present this as a loyalty pyramid. The page says "single-purchase marketplace"
above the segment bars, because 97% of the base bought once and the top three segments hold
24 customers between them.

---

## 6. Page 5 — Profitability `[MODELLED]` (Olist)

**Question:** what would margin look like under stated COGS assumptions?

| Visual | Fields | Notes |
|---|---|---|
| Banner | "MODELLED — COGS is an assumption, not data" | full width, top |
| Slicer | `Profitability [MODELLED][scenario]` | low / central / high |
| Cards | `Modelled COGS [MODELLED]`, `Gross Profit [MODELLED]`, `Gross Margin % [MODELLED]` | 45% / 35% / 25% |
| Bar | category × `margin_pct` | visually flat **by construction** — the anchor is category-invariant (A-21); caption says so |
| Table | `Margin Sensitivity [MODELLED]` × low/central/high + `is_rank_stable` | every row stable: a property of the anchor, not the business |
| Text | "With no cost data, a per-category margin ranking would be the assumption read back." | |

This page exists to demonstrate provenance discipline. If it looked like a finding, it
would be wrong.

---

## 7. Page 6 — Discount & governance (Olist)

**Question:** which levers are real, and can the numbers be trusted?

| Visual | Fields | Notes |
|---|---|---|
| Bar | `Installment Mix[installment_band]` × `aov` | 120.21 → 414.31; the only real lever |
| Bar | `Discount Bands [MODELLED][band]` × `aov` | badge: band label invented (A-22) |
| Table | band × `mix_shift_check` | max 0.0753, below the 0.10 flag (A-24) |
| Cards | `Blocked KPI Count` = 2 · `Reconciliations Passing` = 16 | |
| Table | `Reconciliation[measure_name, baseline_value, semantic_value, variance, status]` | the gate, on the page |
| Text | "KPI-F-05: no checkout event. KPI-F-09: zero remove_from_cart events." | |
| Card | refresh timestamp + source row counts | |

Putting the reconciliation table on a page is unusual and deliberate: the claim "every
number reconciles" is only credible if a reader can see it.

---

## 8. Interaction and layout

- **Navigation:** left rail with six buttons + a Definitions page (bookmark-navigated).
- **Cross-filter:** enabled within a page, disabled between subject areas (no relationship).
- **Drill-through:** category detail (from p1), segment detail (from p4), stage detail (p2).
- **Tooltips:** custom tooltip page per pillar, each naming the KPI ID and grain.
- **Colour:** one accent per pillar; modelled pages use a hatched background so a
  screenshot cannot be mistaken for observed data.

---

## 9. Accessibility and performance

| Concern | Approach |
|---|---|
| Colour blindness | no red/green-only encoding; stage bars labelled with values |
| Contrast | text ≥ 4.5:1; the weak grey used for taper months is ≥ 3:1 with a text label |
| Alt text | every visual has alt text naming the measure and period |
| Screen readers | tab order follows the visual reading order |
| Model size | 1.9M rows in Import mode; RFM (93k) is the largest single table |
| Refresh | full refresh ~90 s locally; no incremental refresh, because the marts are already aggregates |

---

## 10. What this guide may not claim

- That the dashboard exists: **it does not**. This is a specification.
- That DAX was executed: it was not (A-60).
- That the funnel page can show checkout or removal: neither stage exists.
- That page 5 shows profitability: it shows a stated scenario.

---

## 11. Phase 8 gate status

| Requirement | Evidence | Status |
|---|---|---|
| Model specified | `powerbi/model.md` — 33 tables, 11 relationships, 2 calendars | PASS |
| ~30 governed measures | `powerbi/measures.dax` | PASS |
| 12+ reconciliations | 16 checks, all at zero variance | PASS |
| DAX-to-SQL parity | SQL twins reconciled; **DAX not executed** | **OPEN (A-60)** |
| 6 dashboard pages designed | this document | PASS |
| Cross-source mixing prevented | no calendar relationship; static measure test | PASS |
| Modelled visuals badged | pages 5 and 6 | PASS |

**Gate: not signed off.** The reconciliation requirement is met on the SQL side and the
design is complete, but a DAX-to-SQL reconciliation cannot be claimed until the measures
run in Desktop. That is one session on a machine with Power BI installed; it is recorded
as A-60 rather than papered over.
