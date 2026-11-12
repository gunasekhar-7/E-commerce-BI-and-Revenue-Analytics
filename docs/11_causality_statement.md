# Causality statement — what this project may and may not claim

**Purpose:** fix, in one place, the boundary between association and causation, so that no report,
dashboard, resume line or interview answer crosses it by accident.

This document exists because a BI project dealing with discounts, delivery delays and repeat
purchase is one careless sentence away from a claim the data cannot support.

---

## 1. The rule

**Every relationship here is stated as an association.** The project never claims that one
variable caused another, because it observes none of the conditions required to do so:

| Requirement for a causal claim | Status in this project |
|---|---|
| Randomised or quasi-experimental assignment | None. Discounts, delays and prices are not assigned; they are outcomes of seller, category and geography. |
| A control group | None. There is no untreated counterfactual in the data. |
| A time order that rules out reverse causality | Partial at best. A late order and a low review are observed together, not sequenced with enough resolution to separate cause from effect. |
| Measurement of the mechanism | None. No cost, spend, exposure or competitor data exists. |

Approved wording: *"is associated with"*, *"co-occurs with"*, *"sessions that add to cart are more
likely to purchase"*. Rejected wording: *"causes"*, *"drives"*, *"leads to"*, *"because of"*,
*"the effect of"*, *"boosts"*.

---

## 2. The four specific temptations, and the answer to each

**Discounts.** A price-index proxy exists, so deeper price cuts can be compared with volumes. The
observed pattern is an association between promotional depth and units sold. It is **not** evidence
that the discount produced the volume: promoted products are selected for promotion, the discount
is not randomised, and no margin data exists to say whether the volume paid for itself. Hence a
discount register with a labelled methodology and **no causal claim** — recorded as A-25.

**Late delivery and reviews.** Late orders score lower. This is an association in observational
data, and it is reported as one. The actionable recommendation — fix delivery in Rio de Janeiro —
rests on a *service gap* that is real and measured (12.15% late versus 4.50% in São Paulo), not on a
prediction that fixing it will raise revenue.

**Repeat purchase.** The 3.00% repeat rate is a property of this marketplace in this window. It is
not a leak to be plugged, and the report does not treat it as one: the recommendation is to buy
acquisition rather than run retention campaigns against a base that barely repeats, which is a
statement about where spend is likely to be *wasted*, not a causal claim about retention marketing.

**Funnel stages.** Session-level conversion is a real behavioural measurement in REES46, but the
retailer, period and catalogue differ from Olist. Funnel figures are never used to explain Olist
revenue, and no Olist figure is used to explain funnel behaviour.

---

## 3. Where the rule is enforced

| Control | Where |
|---|---|
| No causal language in the executive report | `reports/08_executive_report.md` §"What this report does not say" |
| Closed list of rejected verbs | this document, §1 |
| Case studies state what they may not claim | `docs/15_case_studies.md`, "May not claim" per case |
| Discount register carries a methodology label, not a finding | `mart.discount_band_summary`, `ext.discount_register` |
| Recommendations are evidence-linked, never forecasts | assumption A-62 |
| Modelled figures cannot be presented as observed | `[MODELLED]` badge + `is_synthetic` constraint (ADR-0002) |

---

## 4. What would licence a causal claim

Recorded so the gap is explicit rather than papered over: a holdout or randomised discount
experiment, marketing spend and exposure data, cost data to measure margin, and a pre-period long
enough to test parallel trends. None exists here. Until one does, the wording in §1 stands.
