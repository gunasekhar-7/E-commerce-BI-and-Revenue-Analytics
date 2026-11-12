# 15 — Case studies behind the five findings

**Version:** 1.0 · **Phase:** 9 · **Companion:** `reports/08_executive_report.md`
**Evidence:** `mart.insight_claim` (25 claims), `reports/07_semantic_validation.md`

Each case study answers: what was asked, how it was computed, what the evidence is, and
what it may **not** be used to claim. Claim ids (C-xx) resolve to a stored query.

---

## Case 1 — Revenue concentration

**Question (BQ-R-11):** how concentrated is revenue, and does the tail matter?

**Method.** Item revenue is rolled up by `dim_product.category_en` over the analysis
window, ranked, and the cumulative share computed. Top-20% is defined by *count of
categories*, not by a revenue threshold, so the label cannot be tuned after the fact.

**Evidence.** 15,373,120.01 net revenue across 20 months [C-01][C-02]; 96,211 orders
[C-03]; weighted AOV 159.79 [C-04]; top 20% of categories = 76.33% of item revenue [C-05];
largest category 9.33% [C-06].

**Reading.** Concentration is high at the top but not extreme: the leader holds under a
tenth of item revenue, so no single category is a business on its own.

**May not claim.** That concentration is a risk to fix, or that focus on the top 20% would
raise revenue. Both would be causal. The `unknown` category slice also sits outside every
named category's share.

---

## Case 2 — Service quality diverges between the two largest states

**Question (BQ-R-12):** does delivery performance differ across the states that carry the
revenue?

**Method.** Revenue share and late-delivery rate per `customer_state`, from the same mart,
so numerator and denominator come from one governed population. "Late" is delivered after
the estimated date, computed at order grain before aggregation.

**Evidence.** SP: 38.36% of revenue [C-07], 4.50% late [C-08]. RJ: 13.29% of revenue [C-09],
12.15% late [C-10].

**Reading.** The second-largest state experiences roughly 2.6× the late rate of the first on
less than half the revenue. This is a service gap on business already being won.

**May not claim.** That late delivery *causes* lower repeat purchase or lower revenue in RJ.
The data shows co-occurrence; it has no experiment and no pre/post variation.

---

## Case 3 — A single-purchase marketplace

**Question (BQ-C-01…C-06):** do customers come back?

**Method.** Identity is `customer_unique_id` (A-05); a repeat is a second delivered order in
the window. RFM scores use `NTILE(5)` over **distinct values** so ties are never split
(A-13). Cohorts use first-purchase month with a fixed month-0 denominator (A-17) and NULL
for immature cells (A-16).

**Evidence.** Repeat 3.00% [C-11]; 1.03 orders per customer [C-12]; 97.00% at F=1 [C-13];
2.28% second order within 90 days [C-14]; median inter-purchase 29 days [C-15]; mean
month-1 retention 0.48% [C-16].

**Reading.** The base is structurally single-purchase. Retention is not a leaking bucket;
it is a bucket that was never filled twice. Any loyalty narrative has to start here.

**May not claim.** That retention is broken, or that a campaign would lift it. The 0.48%
month-1 figure is also *point-in-time activity*, not cumulative survival.

---

## Case 4 — Profitability is an assumption

**Question (BQ-P-01…P-04):** what margin would the business earn under stated cost
assumptions?

**Method.** COGS is anchored to a category-invariant cost ratio (A-21) at three scenarios,
so the assumption cannot manufacture a category ranking. Every row is badged
`is_synthetic = true` / `MODELLED`, and the DDL makes an unbadged row unwritable.

**Evidence.** Central 35.0% [C-17]; low 25.0% [C-18]; high 45.0% [C-19].

**Reading.** The deliverable is a *range with a stated mechanism*, plus the proof that the
mechanism cannot produce a spurious ranking.

**May not claim.** Any category margin, any "most profitable segment", or that the central
case is the true margin. With no cost feed, all three would be the assumption read back.

---

## Case 5 — The funnel has three stages, and the leak is post-cart

**Question (BQ-F-01…F-09):** where does the journey lose sessions?

**Method.** Stage membership comes from independent `has_*` flags on the session fact, never
from a sequential filter, because 2,038 sessions hold cart or purchase events with no view
(A-54). The denominator is all sessions. Monotonicity is asserted (A-52).

**Evidence.** 490,398 sessions [C-20]; 8.451% of view sessions add to cart [C-21]; 58.987%
of cart sessions purchase [C-22]; 4.964% end-to-end [C-23]; 5.231% at user level [C-24].

**Reading.** Most sessions never reach a cart (8.45%). Of those that do, 41% end without a
purchase in that session. The largest in-session loss is therefore *after* cart, not before.

**May not claim.** That 41% "abandoned" — there is no removal event and no cross-session
recovery. Nor may any funnel figure be combined with revenue: different retailer, different
period, no shared key (ADR-0001).

---

## What the five cases have in common

Each one states its grain, its denominator and its provenance before its number, and each
one names what it cannot support. That is the deliverable: not five charts, but five
arguments that survive a reviewer asking "how do you know?".
