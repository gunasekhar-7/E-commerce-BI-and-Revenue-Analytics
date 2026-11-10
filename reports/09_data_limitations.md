# Data limitations — what this dataset cannot answer

**Purpose:** record what the available data cannot answer, in answer to the limitations
question. Refreshed for the executive report. Claim ids resolve in `mart.insight_claim`.

## 1. Blocked metrics

Two funnel KPIs cannot be computed at all, because the source carries no checkout event and
no removal event [C-25]. They are reported as BLOCKED on the dashboard, not as zero.

| KPI | Why it is blocked | What would unblock it |
|---|---|---|
| KPI-F-05 checkout initiation | 0 `begin_checkout` events in 885,129 rows | An event stream with a checkout step |
| KPI-F-09 cart removal | 0 `remove_from_cart` events | A removal event, or cart-state snapshots |

**KPI-P-06 logistics cost** is blocked for a different reason: Olist publishes freight
*charged* to the customer, never carrier cost. A modelled substitute would be an invented
number, so the KPI stays a documented gap [C-17].

## 2. Structural limits of the data

- **Two retailers, never joined.** Revenue comes from Olist; funnel behaviour comes from
  REES46 in a different period. No key links them, and no metric combines them.
- **No cost of goods.** Every margin figure is a stated assumption across a 25.0%–45.0%
  band [C-18][C-19], central 35.0% [C-17]. Category-level profitability cannot be ranked.
- **No pre-period customer history.** Retention, cohorts and "returning" status are
  anchored on first purchase inside the window; true tenure is unobservable.
- **No account closure or intent signal.** The lapse figure is a six-month proxy, never
  churn.
- **No pre-purchase behaviour for Olist.** Abandonment and browsing cannot be attributed to
  an order, which is why the funnel lives in its own star.
- **Undocumented currency in the funnel.** REES46 unit prices support relative quintiles
  only; no price or revenue claim is derived from them.
- **Prices are unit prices, not order value.** No AOV or basket value exists on that side.

## 3. Known data-quality facts that shape the numbers

- The delivered basis covers almost every order; the cancelled/unavailable leak is small
  and is never netted into revenue [C-01].
- A small share of order lines has no category, so category shares exclude an `unknown`
  slice.
- Payment totals and item totals do not reconcile exactly; revenue uses order items, not
  payments.
- Duplicate and session-less events were quarantined before the funnel was built, and a
  few dozen users appear only in those events, invisible to session metrics.

## 4. What would change the conclusions

| Investment | Would unlock |
|---|---|
| COGS or supplier invoices | Real margin, category profitability ranking |
| Checkout + removal events | Five-stage funnel, cart-abandonment rate |
| Carrier cost per shipment | True contribution margin, not just freight charged |
| Customer account history | Real tenure, true churn, pre-period cohorts |
| Promotional calendar | Observed discounts instead of modelled bands |

## 5. How these limits are enforced, not just documented

`DQ-funnel_mart-14` fails the build if a blocked KPI is presented as a number;
`DQ-mart_meta-02` fails if a modelled row is unbadged; `test_insight_traceability` fails if
a numeric sentence in the executive report has no claim id. The limits are part of the test
suite rather than advice in a README.
