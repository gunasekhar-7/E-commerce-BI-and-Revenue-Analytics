# Executive report — where the revenue is, and why it does not compound

> Scope: Olist delivered orders, 2017-01-01 → 2018-08-31 (warehouse star). Funnel:
> REES46 behavioural events, 2020-09-24 → 2021-02-28 (separate retailer, its own star).
> Every number carries a claim id resolved in `mart.insight_claim`; a number without one
> cannot be published.

## Five findings

### One — revenue is concentrated, and the tail is long

Delivered net revenue was 15,373,120.01 over a window of 20 months [C-01][C-02], from
96,211 orders at a weighted AOV of 159.79 [C-03][C-04]. The top 20% of categories produce
76.33% of item revenue [C-05], while the largest single category holds 9.33% [C-06].

### Two — the two biggest states do not get the same service

Sao Paulo is 38.36% of net revenue [C-07] with a 4.40% late-delivery rate [C-08]. Rio de
Janeiro is 13.29% of revenue [C-09] with an 11.66% late rate [C-10] — nearly three times
the delay on less than half the revenue.

### Three — the customer base does not compound

Repeat purchase is 3.00% [C-11] at 1.03 orders per customer [C-12]; 97.00% of customers
score F=1 on frequency [C-13]. Only 2.28% of eligible customers place a second order within
90 days [C-14]. Among the few who repeat, the median gap is 29 days [C-15]; mean month-1
cohort retention is 0.48% [C-16].

### Four — profit is a scenario, not an observation

With no cost data, margin is modelled across a 25.0%–45.0% band with a 35.0% central case
[C-17][C-18][C-19]. The anchor is deliberately category-invariant, so no category
profitability ranking is defensible from this data.

### Five — in the funnel, the leak is between cart and purchase

Across 490,398 sessions [C-20], 8.451% of view sessions add to cart [C-21] and 58.987% of
those cart sessions go on to purchase [C-22], giving 4.964% end to end [C-23] and 5.231% at
user level [C-24].

## Three recommendations

- **Buy acquisition, not retention campaigns.** With repeat at 3.00% [C-11] and 97.00%
  one-time buyers [C-13], retention spend targets a base that barely exists; the second
  order window is the only measurable one [C-14].
- **Fix delivery in Rio de Janeiro before scaling spend there.** The state carries 13.29%
  of revenue [C-09] at an 11.66% late rate [C-10] against 4.40% in Sao Paulo [C-08]; this
  is a service gap on revenue already being won.
- **Commission two data feeds: COGS and checkout/removal events.** Two KPIs are blocked
  today [C-25]; a cost feed turns margin from a range into a measurement, and checkout plus
  removal events would make the funnel a five-stage instrument instead of a three-stage one.

## What this report does not say

- It makes **no causal claim**. Every association here is stated as an association.
- It **never compares the two retailers**. Funnel figures describe a different retailer in
  a different period and are never combined with revenue.
- It does **not present modelled profit as a finding**. The margin band is an assumption
  with a stated range.
- It does **not call the low repeat rate a leak to fix**. It is a property of this
  marketplace, and the recommendation follows from that, not from a target.

## Traceability

Each claim carries a source object, a re-executable query and a provenance tag, and is held
in `mart.insight_claim`. The build fails if a claim's query does not reproduce its sentence,
if a cited object or file is missing, or if a numeric sentence in this report carries no
claim id. Case studies: `docs/15_case_studies.md`.
