# ADR-0001 — Two separate star schemas (Olist `warehouse` and REES46 `funnel`)

- **Status:** Accepted (Phase 1 decision DR-05, implemented in Phase 4)
- **Date:** 2026-11-09
- **Deciders:** Project author
- **Related:** `docs/00_project_charter.md` §3, `docs/02_kpi_dictionary.md` §5, `docs/04_data_requirements.md` §5

## Context

The project needs both transactional analytics (revenue, margin, cohorts, RFM) and behavioural
analytics (funnel conversion). No public dataset provides both on the same population:

- **Olist** has real orders, order items, prices, freight, payments, reviews, customer and seller
  geography, across Sep 2016 – Oct 2018. It has **no pre-purchase events**.
- **REES46** has 285M real behavioural events (view / cart / remove_from_cart / purchase) with
  `user_id` and `user_session`, across 2019–2020. It has **no order values, no geography, no
  customer attributes, and no cost**.

They are different retailers, in different countries, in different years, with no shared key.

## Decision

Build **two independent star schemas** in the same PostgreSQL database:

1. `warehouse` — Olist. Fact tables `fact_order_items` (order-line grain) and `fact_orders`
   (order grain), with `dim_date`, `dim_customer`, `dim_product`, `dim_seller`,
   `dim_geography`, `dim_order_status`, `dim_payment_type`.
2. `funnel` — REES46. Fact tables `fact_sessions` (session grain) and `fact_events`
   (event grain), with `dim_funnel_date` and `dim_funnel_product`.

Both feed the `mart` schema separately. `mart` objects carry their source area in the name
(`mart.funnel_*` vs `mart.revenue_*`).

**Hard rule:** no query joins `funnel` to `warehouse`, and no metric combines them
(e.g. "revenue per session", "conversion rate of Olist orders").

## Consequences

**Positive**
- Each star is dimensionally correct for its own population; no fake conformed dimensions.
- Funnel metrics cannot contaminate financial metrics, which is the most likely way this
  project could produce a misleading number.
- The dual-star design is itself interview material: it demonstrates that schema boundaries
  follow *subject areas and populations*, not convenience.
- Each schema can be rebuilt, tested and documented independently.

**Negative / costs**
- Two date dimensions and two product dimensions exist; a reviewer may see this as duplication
  until the README explains it.
- The dashboard needs two date-slicer ranges (funnel period ≠ financial period), which must be
  labelled on-canvas.
- Cross-pillar storytelling is limited: you cannot say "discounts lifted conversion" across
  datasets.

**Neutral**
- Power BI holds two independent model groups; measures are namespaced by prefix.

## Alternatives considered

| Alternative | Why rejected |
|---|---|
| Single star, funnel events appended to the Olist fact | Would create facts with no order, no revenue, no customer record; every aggregate becomes ambiguous |
| Join REES46 to Olist on product/category names | No shared keys; categories are different taxonomies; would manufacture a false relationship |
| Drop the funnel pillar and analyse only orders | Fails an explicit project requirement; removes the only genuine event-analytics demonstration |
| Synthesise events for Olist orders | Would present fabricated traffic as observed behaviour — the exact integrity failure the project forbids |

## Verification

- Phase 7 test: assert zero references from any `funnel.*` object to any `warehouse.*` object.
- Phase 10 audit: grep the SQL library and the `.pbix` measure list for cross-schema joins.
- Phase 8: both page groups display their own period and source.
