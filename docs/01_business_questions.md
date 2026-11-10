# Business Questions Backlog

| Field | Value |
|---|---|
| Document | `docs/01_business_questions.md` |
| Version | 1.0 (Phase 1 deliverable) |
| Status | Frozen scope; questions may be parked, not silently added |
| Date | 2026-11-09 |
| Related | `00_project_charter.md`, `02_kpi_dictionary.md` |

---

## 1. Purpose

This is the **question backlog that the entire platform exists to answer**. It is not a wish list. Each question names the persona who would ask it, the decision it informs, the KPIs required to answer it, and the phase in which it is answered. Any dashboard visual or SQL query that does not trace back to a question here is decoration and does not ship.

**Rule:** if a chart cannot be mapped to a `BQ-` ID, it is removed.

---

## 2. Personas

| Code | Persona | Cares about | Typical question shape |
|---|---|---|---|
| **EXEC** | CEO / CFO | Growth, margin, concentration, risk | "Is the business getting better or just bigger?" |
| **GROWTH** | Head of Marketing / Growth | Conversion, funnel friction, promotional efficiency | "Where are we losing customers, and does discounting pay?" |
| **CAT** | Category Manager | Assortment, price position, seller and category performance | "Which categories earn their shelf space?" |
| **CRM** | CRM / Retention Manager | Cohorts, repeat behaviour, segment economics | "Who should we contact, and when?" |

Dataset codes used in this document: **OL** = Olist (`warehouse`), **RE** = REES46 (`funnel`).

---

## 3. Pillar 1 — Revenue & Commercial Performance (14 KPIs)

| ID | Business question | Persona | Decision informed | Required KPIs | Dataset | Answered in |
|---|---|---|---|---|---|---|
| BQ-R-01 | What is net realised revenue by month, and what does the trend look like once the thin 2016 tail and tapered 2018 end are excluded? | EXEC | Whether to set a growth target at all on this window | KPI-R-04, KPI-R-12, KPI-R-14 | OL | Phase 5 |
| BQ-R-02 | Is revenue growth driven by more orders, higher order value, or more active customers? | EXEC | Where to invest: acquisition, basket size, or frequency | KPI-R-04, KPI-R-07, KPI-R-08, KPI-R-09 | OL | Phase 5 |
| BQ-R-03 | What share of revenue comes from the top 20% of product categories, and how many categories are effectively immaterial? | CAT | Assortment focus and delisting candidates | KPI-R-11, KPI-R-01 | OL | Phase 5 |
| BQ-R-04 | Which states and regions over- or under-perform relative to their customer base? | EXEC | Regional logistics or marketing investment | KPI-R-04, KPI-R-09, KPI-R-10 | OL | Phase 5 |
| BQ-R-05 | Which categories earn revenue through order value versus through order volume? | CAT | Pricing and bundling strategy per category | KPI-R-08, KPI-R-07, KPI-R-01 | OL | Phase 5 |
| BQ-R-06 | How large is freight relative to order value, and does that shift materially by region? | CAT, EXEC | Freight policy and free-shipping thresholds | KPI-R-02, KPI-R-03 | OL | Phase 5 |
| BQ-R-07 | What is the split between revenue from first-time and returning customers each month? | CRM | Whether growth is retention-led or acquisition-led | KPI-C-01, KPI-C-02, KPI-R-04 | OL | Phase 5–6 |
| BQ-R-08 | How dependent is revenue on the largest sellers, and how concentrated is seller risk? | CAT | Seller diversification and account management | KPI-R-01, KPI-R-07 | OL | Phase 5 |
| BQ-R-09 | Is there seasonality by month-of-year or day-of-week in order volume and value? | EXEC | Campaign timing and staffing | KPI-R-04, KPI-R-07, KPI-R-12 | OL | Phase 5 |
| BQ-R-10 | How much order value is lost to cancelled and unavailable orders? | EXEC | Whether fulfilment is a material leak | KPI-R-05, KPI-R-06 | OL | Phase 5 |
| BQ-R-11 | How does average order value vary by payment type and installment plan? | GROWTH, EXEC | Whether financing is a basket-size lever | KPI-R-08, KPI-D-07 | OL | Phase 5 |
| BQ-R-12 | Which products are most frequently purchased together or by the same customers? | CAT | Cross-sell and bundle design | KPI-C-04, KPI-R-01 | OL | Phase 6 |
| BQ-R-13 | Does late delivery correlate with lower review scores, and does that vary by region? | EXEC, CAT | Fulfilment SLA priorities | KPI-R-02 (context), delivery metrics | OL | Phase 5 |
| BQ-R-14 | What proportion of revenue is at risk if the top region underperforms? | EXEC | Concentration risk | KPI-R-04, KPI-R-11 | OL | Phase 5 |

> BQ-R-13 requires delivery-duration and review-score attributes in `fact_orders`; it is **association only**, never presented as a driver.

---

## 4. Pillar 2 — Profitability `[MODELLED]` (6 KPIs)

| ID | Business question | Persona | Decision informed | Required KPIs | Dataset | Answered in |
|---|---|---|---|---|---|---|
| BQ-P-01 | What is modelled gross margin by category, and which high-revenue categories sit below a stated margin threshold? | EXEC, CAT | Which categories need cost validation before any pricing action | KPI-P-02, KPI-P-03, KPI-R-01 | OL + L3 | Phase 5 |
| BQ-P-02 | How sensitive is each category's margin to the COGS assumption band (low / central / high)? | EXEC | Whether a margin conclusion is robust or assumption-dependent | KPI-P-04 | OL + L3 | Phase 5 |
| BQ-P-03 | Which regions combine high revenue with fragile modelled margin? | EXEC | Where to investigate cost structure first | KPI-P-03, KPI-P-04 | OL + L3 | Phase 5 |
| BQ-P-04 | Do low-value orders remain profitable under the central cost assumption? | CAT | Whether to introduce a minimum-order or freight-charging threshold | KPI-P-02, KPI-P-03, KPI-R-08 | OL + L3 | Phase 5 |
| BQ-P-05 | Which RFM segments generate the highest modelled profit per customer? | CRM | Where retention spend is economically justified | KPI-P-05, KPI-C-14 | OL + L3 | Phase 6 |
| BQ-P-06 | What share of orders are structurally unprofitable under the central assumption? | EXEC | Scale of the pricing problem | KPI-P-02, KPI-P-03 | OL + L3 | Phase 5 |

> Every metric in this pillar carries `[MODELLED]`. No result here may be described as an observed margin. All six questions are framed as *"what should we validate"*, not *"what is true"*.

---

## 5. Pillar 3 — Customer Cohorts, Retention & RFM (15 KPIs)

| ID | Business question | Persona | Decision informed | Required KPIs | Dataset | Answered in |
|---|---|---|---|---|---|---|
| BQ-C-01 | What share of customers ever place a second order, and how does it vary by acquisition cohort? | CRM | Whether retention is a viable growth lever at all | KPI-C-03, KPI-C-04 | OL | Phase 6 |
| BQ-C-02 | What is monthly retention for each cohort, and how fast does it decay? | CRM | Cadence for re-engagement messaging | KPI-C-07, KPI-C-08 | OL | Phase 6 |
| BQ-C-03 | Are newer cohorts retaining better or worse than older ones? | CRM, EXEC | Whether product/marketing changes are working | KPI-C-08 | OL | Phase 6 |
| BQ-C-04 | What is the typical gap between first and second order, and where is the targeting window for a second-purchase nudge? | CRM | Trigger timing for lifecycle campaigns | KPI-C-05, KPI-C-06 | OL | Phase 6 |
| BQ-C-05 | Which RFM segments exist, how large are they, and what share of revenue do they hold? | CRM, EXEC | Segment prioritisation | KPI-C-13, KPI-C-14, KPI-C-15 | OL | Phase 6 |
| BQ-C-06 | Which segments have decayed (high past value, low recency), and how much revenue is at stake? | CRM | Win-back list sizing | KPI-C-10, KPI-C-14, KPI-C-15 | OL | Phase 6 |
| BQ-C-07 | Is repeat purchasing concentrated in particular categories or regions? | CAT, CRM | Whether to target categories rather than customers | KPI-C-03, KPI-C-04 | OL | Phase 6 |
| BQ-C-08 | Do cross-category buyers behave differently from single-category buyers? | CAT | Assortment breadth strategy | KPI-C-03, KPI-C-04 | OL | Phase 6 |
| BQ-C-09 | Is a loyalty programme economically plausible given the observed repeat rate? | EXEC, CRM | Whether to invest in loyalty mechanics | KPI-C-03, KPI-C-04, KPI-C-08, KPI-C-09 | OL | Phase 6 |
| BQ-C-10 | How long is a typical customer's active life, and when do they effectively lapse? | CRM | Definition of "churned" for CRM purposes | KPI-C-05, KPI-C-09 | OL | Phase 6 |
| BQ-C-11 | What share of first orders come from each state, and do those cohorts retain differently? | CRM, EXEC | Regional lifecycle strategy | KPI-C-01, KPI-C-08 | OL | Phase 6 |
| BQ-C-12 | Do customers acquired in peak months behave differently from those acquired in low months? | CRM | Whether acquisition timing affects quality | KPI-C-07, KPI-C-08 | OL | Phase 6 |
| BQ-C-13 | Which segments are most exposed if the COGS assumption is worse than central? | EXEC, CRM | Margin-aware segment prioritisation | KPI-P-05, KPI-C-14 | OL + L3 | Phase 6 |
| BQ-C-14 | How concentrated is revenue within the customer base (top 1% / 5% / 10% of customers)? | EXEC | Risk of dependence on a small buyer set | KPI-C-12, KPI-C-15 | OL | Phase 6 |
| BQ-C-15 | What is the repeat-purchase rate among customers whose first order was high-value? | CRM | Whether high-value first orders predict loyalty | KPI-C-03, KPI-C-12 | OL | Phase 6 |

---

## 6. Pillar 4 — Sales Funnel & Conversion (9 KPIs, REES46 only)

| ID | Business question | Persona | Decision informed | Required KPIs | Dataset | Answered in |
|---|---|---|---|---|---|---|
| BQ-F-01 | What is session-level conversion from product view to purchase? | GROWTH | Baseline against which any change is judged | KPI-F-01, KPI-F-06 | RE | Phase 7 |
| BQ-F-02 | At which stage is drop-off largest, and does that differ by category? | GROWTH, CAT | Where UX or merchandising effort pays most | KPI-F-03, KPI-F-04, KPI-F-05, KPI-F-08 | RE | Phase 7 |
| BQ-F-03 | How does conversion differ between users with and without a prior purchase in the period? | GROWTH | New-visitor versus returning-visitor experience | KPI-F-07 | RE | Phase 7 |
| BQ-F-04 | What is the cart-removal rate, and which categories are abandoned most? | GROWTH, CAT | Cart-recovery and pricing interventions | KPI-F-09 | RE | Phase 7 |
| BQ-F-05 | Is funnel conversion improving or deteriorating across the observation window? | GROWTH | Whether recent changes helped | KPI-F-06 | RE | Phase 7 |
| BQ-F-06 | Does product price band affect session conversion? | CAT, GROWTH | Price-band-specific merchandising | KPI-F-06, KPI-F-08 | RE | Phase 7 |
| BQ-F-07 | How sensitive are the funnel conclusions to sessionisation and deduplication assumptions? | GROWTH (analytical) | How much confidence any funnel claim deserves | KPI-F-06, KPI-F-08 | RE | Phase 7 |
| BQ-F-08 | Do sessions that reach cart but not purchase show a different event mix (repeated views, removals)? | GROWTH | Diagnosing hesitation patterns | KPI-F-04, KPI-F-09 | RE | Phase 7 |
| BQ-F-09 | What is user-level conversion, and how far does it diverge from session-level conversion? | GROWTH | Whether the problem is traffic quality or session experience | KPI-F-02, KPI-F-06, KPI-F-07 | RE | Phase 7 |

> All nine questions are answered **only** on REES46, for a different retailer and period. No funnel question may be answered with Olist numbers, and no funnel metric may be expressed in revenue terms.

---

## 7. Pillar 5 — Discount & Price-Promotion Effectiveness (7 KPIs)

| ID | Business question | Persona | Decision informed | Required KPIs | Dataset | Answered in |
|---|---|---|---|---|---|---|
| BQ-D-01 | Do orders priced below the product's trailing median price show higher volume? | GROWTH, CAT | Whether price cuts are associated with volume at all | KPI-D-01, KPI-D-02, KPI-R-07 | OL | Phase 5 |
| BQ-D-02 | What is the modelled revenue and margin profile by discount band? | EXEC, GROWTH | Where depth stops paying | KPI-D-03, KPI-D-05, KPI-D-06 | OL + L3 | Phase 5 |
| BQ-D-03 | Which categories show the strongest volume response to relative price position? | CAT | Where promotional depth is most defensible | KPI-D-01, KPI-D-02, KPI-R-07 | OL | Phase 5 |
| BQ-D-04 | Does installment financing associate with higher order values, and for which categories? | GROWTH | Whether to promote installment plans | KPI-D-07, KPI-R-08 | OL | Phase 5 |
| BQ-D-05 | Under the modelled register, at what depth does modelled margin decline without modelled volume compensation? | EXEC | A validation target, not a pricing instruction | KPI-D-03, KPI-D-05, KPI-D-06 | OL + L3 | Phase 5 |
| BQ-D-06 | Can this dataset support a causal claim about discount effectiveness, and what data would be required? | EXEC (analytical) | Whether any pricing action is justified by this analysis | KPI-D-03, KPI-D-06 | OL + L3 | Phase 5 |
| BQ-D-07 | Do discounted orders show different customer composition (segments, regions)? | CRM, GROWTH | Whether discounts buy new customers or subsidise existing ones | KPI-D-04, KPI-C-14 | OL + L3 | Phase 6 |

> These are **associational** questions by construction. BQ-D-06 exists specifically to document the absence of a causal design.

---

## 8. Cross-cutting governance questions

| ID | Question | Persona | Output | Answered in |
|---|---|---|---|---|
| BQ-X-01 | Which business questions cannot be answered with the available data, and what would each require? | All | `reports/09_data_limitations.md` | Phase 2, refreshed Phase 9 |
| BQ-X-02 | How reliable are the source data (completeness, duplication, referential integrity), and where are the known gaps? | All (analytical) | `reports/02_data_quality_report.md` | Phase 3 |

---

## 9. Coverage summary

| Pillar | Questions | KPIs | Answering phase | Dashboard page |
|---|---|---|---|---|
| Revenue & commercial | 14 | 14 | 5 | 1, 5 |
| Profitability `[MODELLED]` | 6 | 6 | 5 | 5 |
| Cohorts, retention, RFM | 15 | 15 | 6 | 3, 4 |
| Funnel & conversion | 9 | 9 | 7 | 2 |
| Discount & promotion | 7 | 7 | 5–6 | 6 |
| Governance | 2 | — | 2–3 | — |
| **Total** | **53** | **51** | — | — |

*Requirement was ≥30 questions and ≥35 KPIs; delivered 53 and 51.*
*BQ count exceeds the KPI count because several questions share a metric set (e.g. BQ-R-01/BQ-R-09 both use the monthly revenue series).*

---

## 10. Questions deliberately excluded (and why)

Recorded so that scope decisions are visible rather than accidental.

| Excluded question | Why |
|---|---|
| "What is our CAC and ROAS?" | No marketing spend, channel, or campaign data exists in either dataset |
| "What is customer lifetime value?" | LTV requires a retention/margin horizon the data cannot support honestly; RFM descriptive analysis is delivered instead |
| "Which customers will churn next month?" | Predictive modelling is out of scope (§2.1 of charter) |
| "What is our return/refund rate?" | No returns table; cancellations are the only observable analogue and are reported as such |
| "What is our net profit after tax?" | No tax, no operating cost, no logistics cost — gross margin on a modelled COGS is the honest ceiling |
| "How did the checkout redesign perform?" | No experiment, no variant, no pre/post design in the data |
| "What is our market share?" | No market-size reference data |
| "Which ad creative drove the most purchases?" | No attribution or channel data |

Each excluded question is a legitimate **"what I would need to answer this"** answer in an interview — which is why the list is documented rather than deleted.

---

## 11. Prioritisation (if time runs short)

If the schedule compresses, cut in this order — highest value retained first:

1. **Keep:** BQ-R-01..R-04, BQ-C-01..C-06, BQ-F-01..F-04, BQ-D-01, BQ-D-06.
2. **Keep if possible:** all remaining Pillar 1 and 3 questions.
3. **Cut first:** BQ-P-02 (sensitivity), BQ-D-05, BQ-C-12, BQ-F-08, BQ-R-12.
4. **Never cut:** BQ-D-06 (causality statement) — removing it would risk the project's integrity claim.

---

## 12. Phase 2 amendments

Phase 2 measured the data and changed three funnel questions. Nothing is deleted; each is re-scoped:

| ID | Amendment | Reason |
|---|---|---|
| `BQ-F-02` | **Partially answerable.** Drop-off measurable for `view -> cart -> purchase` only; the checkout stage cannot be measured | No checkout event and no `remove_from_cart` events (finding F3) |
| `BQ-F-04` | **Blocked.** Cart-removal and abandonment cannot be computed; replaced by cart->purchase drop-off (complement of KPI-F-08) | 0 `remove_from_cart` events in 885,129 rows |
| `BQ-F-08` | **Blocked** in its removal-based form; hesitation is instead evidenced by repeated views inside unconverted cart sessions | 0 `remove_from_cart` events |

Also amended: all nine funnel questions now report the **measured** period (2020-09-24 -> 2021-02-28),
not the publisher's stated period, and remain volume-only (no revenue, no currency claim).

Customer questions are unaffected but must be read against a measured repeat-purchase rate of
**2.91%** (BQ-C-01..C-09). Retention and segment questions are answerable, but the signal is sparse
and the report must state that rather than presenting thin retention as a trend.

## 13. Change log

| Date | Change |
|---|---|
| 2026-11-09 | v1.0 created | Phase 1 |
| 2026-11-09 | v1.1 Phase 2 amendments to BQ-F-02/04/08; funnel period corrected to measured values | Phase 2 |
