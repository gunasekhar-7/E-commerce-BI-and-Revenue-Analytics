# Funnel & Event Analytics Validation Report

| Field | Value |
|---|---|
| Run ID | `0fc65481-808b-4110-a878-cf40cf01eaf7` |
| Generated | 2026-11-10 17:19:46 UTC |
| Observation window (A-44) | 2020-09-24 → 2021-02-28 |
| Assertions | 16 |
| Passed | 16 |
| Failed | 0 (0 blocking) |
| Build time | 13.7s |

**Verdict:** all blocking assertions passed; stage counts reconcile to the event star, monotonicity and the one-session-one-user precondition hold, and no object reference crosses the two subject areas.

## 1. Loaded tables

| Table | Rows |
|---|---:|
| `mart.funnel_summary` | 1 |
| `mart.funnel_stage_summary` | 3 |
| `mart.funnel_daily` | 158 |
| `mart.funnel_category` | 108 |
| `mart.funnel_price_band` | 5 |
| `mart.funnel_user_type` | 2 |
| `mart.event_type_daily` | 474 |
| `mart.funnel_session_depth` | 6 |

## 2. Headline figures

| Measure | Value |
|---|---|
| Sessions (F-01) | 490,398 |
| Identified users (F-02) | 407,237 |
| Product-view rate (F-03) | 99.584% (488,360 sessions) |
| Add-to-cart rate (F-04) | 8.451% (41,270 sessions) |
| Cart → purchase (F-08) | 58.987% |
| Session purchase conversion (F-06) | 4.964% (24,344) |
| User purchase conversion (F-07) | 5.231% (21,304 users) |
| Sessions without a view (F5 / A-54) | 2,038 |
| Events per session | 1.803 |
| Days in window | 158 |
| Categories touched | 108 |
| Largest category by purchase sessions | unknown (60.15% cart→purchase) |
| Conversion: prior purchase vs none (A-56) | 24.34% vs 4.53% |
| Conversion: lowest vs highest price band (A-57) | 4.57% vs 6.76% |
| Conversion: 1-event vs deepest session | 0.48% vs 49.15% |
| Sessions with no price | 0.00% |
| Blocked KPIs | KPI-F-05 (no checkout event); KPI-F-09 (0 remove_from_cart events) |

## 3. Failed assertions

None.

## 4. All assertions

| Check | Table | Rule | Severity | Expected | Actual | Status |
|---|---|---|---|---|---|---|
| `DQ-funnel_mart-01` | `mart.funnel_summary` | reconciliation | blocking | summary stage counts equal the session flags | 490398 / 488360 / 41270 / 24344 vs 490398 / 488360 / 41270 / 24344 | PASS |
| `DQ-funnel_mart-02` | `mart.funnel_summary` | business_rule | blocking | sessions >= view >= cart >= purchase (monotone funnel) | 490398 >= 488360 >= 41270 >= 24344 (drop at view: 2038) | PASS |
| `DQ-funnel_mart-03` | `mart.funnel_stage_summary` | reconciliation | blocking | 3 stages, conversion recomputes, counts agree with the scorecard | 3 stages, 0 wrong conversion rates | PASS |
| `DQ-funnel_mart-04` | `mart.funnel_daily` | reconciliation | blocking | daily sessions and events sum to the scorecard and the fact table | 490398/884312 daily vs 490398/884312 total | PASS |
| `DQ-funnel_mart-05` | `mart.funnel_daily` | completeness | blocking | one row per event day and conversion recomputes on every day | 158 days vs 158 in fact, 0 bad rates, 2 edge days | PASS |
| `DQ-funnel_mart-06` | `mart.funnel_category` | business_rule | blocking | category rates recompute, unknown member exists, pairs >= sessions (A-55) | 108 categories, 1 unknown, 0 bad rates, 506606 pairs for 490398 sessions | PASS |
| `DQ-funnel_mart-07` | `mart.funnel_price_band` | completeness | blocking | 5 bands partition all priced sessions, rates recompute | 5 bands covering 490398 of 490398 priced sessions (0 unpriced), 0 impossible, 0 bad rates, 0 bad ranges | PASS |
| `DQ-funnel_mart-08` | `mart.funnel_user_type` | completeness | blocking | two user types + excluded multi-user sessions = all sessions | 2 types, 490184 + 214 excluded = 490398 total | PASS |
| `DQ-funnel_mart-09` | `mart.funnel_summary` | business_rule | blocking | multi-user sessions counted on the scorecard and excluded from the split (A-56) | 214 measured vs 214 recorded | PASS |
| `DQ-funnel_mart-10` | `mart.event_type_daily` | reconciliation | blocking | event mix sums to the fact table with three types and recomputed shares | 3 types, 884312 of 884312 events, 0 bad shares | PASS |
| `DQ-funnel_mart-11` | `mart.funnel_session_depth` | completeness | blocking | depth buckets partition all sessions exactly once | 6 buckets, 490398 of 490398 sessions, 0 impossible | PASS |
| `DQ-funnel_mart-12` | `mart.funnel_summary` | architecture | blocking | no funnel or funnel-mart object references a warehouse fact (ADR-0001) | 0 such foreign keys | PASS |
| `DQ-funnel_mart-13` | `mart.funnel_summary` | architecture | blocking | no revenue, AOV, margin or currency column in any funnel mart | 0 revenue-shaped columns | PASS |
| `DQ-funnel_mart-14` | `mart.funnel_category` | business_rule | blocking | a 0/0 conversion rate is NULL, never 0 (A-58) | 0 wrong-null, 0 fake-zero, 0 missing, 0 missing view rate | PASS |
| `DQ-funnel_mart-15` | `mart.funnel_summary` | documentation | blocking | three stages and KPI-F-05 / KPI-F-09 recorded as blocked | 3 stages; blocked: KPI-F-05 (no checkout event); KPI-F-09 (0 remove_from_cart events) | PASS |
| `DQ-funnel_mart-16` | `mart.funnel_category` | business_rule | blocking | a rate above 100% only where its numerator exceeds its denominator (F5) | 0/1/0 above 100%, 0 unexplained, max cart->purchase 125.00% | PASS |

## 5. Interpretation notes

- **There are three stages, not five.** REES46 carries `view`, `cart` and `purchase` only; no checkout event and zero `remove_from_cart` events. KPI-F-05 and KPI-F-09 are BLOCKED and named on the scorecard row, so their absence cannot be read as a zero rate.
- **The view stage is 99.58%, not 100%.** 2,038 sessions contain cart or purchase events but no view. Stage counts come from independent `has_*` flags, and the funnel denominator is all sessions — a sequential filter would have silently dropped those sessions and inflated every downstream rate (F5, A-54).
- **Category rows are session-category pairs.** A session that touches two categories appears twice, so category session counts must never be summed into a total. The per-category rates are valid; the totals live in the scorecard (A-55).
- **Price bands are relative.** REES46 prices are unit prices in an undocumented currency, so bands are quintiles and support rank comparisons only — no price, revenue or AOV claim is derived from them (A-46, A-57).
- **"Returning" is bounded by the file.** The source has no pre-period history, so a returning session means the user purchased earlier in the same five months (A-56). It is a proxy for repeat traffic, not for customer tenure.
- **Nothing here is joined to Olist, and nothing is in money terms.** `DQ-funnel_mart-12` checks the catalogue for any funnel→warehouse-fact reference and `DQ-funnel_mart-13` for any revenue-shaped column; both are blocking (ADR-0001).

