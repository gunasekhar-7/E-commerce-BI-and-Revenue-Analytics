# Mart Validation Report — Revenue, Profitability, Discount

| Field | Value |
|---|---|
| Run ID | `8c5195c0-b396-45b8-b10d-36d33673526c` |
| Generated | 2026-11-11 19:09:41 UTC |
| Assertions | 27 |
| Passed | 27 |
| Failed | 0 (0 blocking) |
| Build time | 7.2s |

**Verdict:** all blocking assertions passed; every mart total reconciles to the stars and every modelled row is badged.

## 1. Loaded tables

| Table | Rows | Kind |
|---|---:|---|
| `mart.revenue_monthly` | 20 | real |
| `mart.revenue_by_category` | 74 | real |
| `mart.revenue_by_state` | 27 | real |
| `mart.seller_performance` | 2,945 | real |
| `mart.order_status_summary` | 6 | real |
| `mart.installment_mix` | 6 | real |
| `mart.profitability_category` | 222 | synthetic (badged) |
| `mart.margin_sensitivity` | 74 | synthetic (badged) |
| `mart.discount_band_summary` | 5 | synthetic (badged) |
| `ext.product_cost` | 222 | synthetic (badged) |
| `ext.discount_register` | 112,650 | synthetic (badged) |

## 2. Headline figures (read back from the marts)

| Measure | Value |
|---|---|
| Months in window | 20 |
| Delivered net revenue (KPI-R-04) | 15,373,120.01 |
| Delivered orders (KPI-R-07) | 96,211 |
| Weighted AOV (KPI-R-04 / KPI-R-07) | 159.79 |
| Mean of the 20 monthly AOV values (unweighted) | 160.63 |
| Largest category | Health Beauty (9.33% of item revenue) |
| Top-20% categories share (KPI-R-11) | 76.33% |
| Cancelled/unavailable value share (KPI-R-06) | 0.65% |
| Sellers ranked | 2,945 |
| Max discount-band mix-shift distance (A-24) | 0.0762 |
| Modelled margin band (KPI-P-04) | central=35.00, high=25.00, low=45.00 |

## 3. Failed assertions

None.

## 4. All assertions

| Check | Table | Rule | Severity | Expected | Actual | Status |
|---|---|---|---|---|---|---|
| `DQ-ext_cost-01` | `ext.product_cost` | completeness | blocking | 3 scenarios for every product category | 222 rows vs expected 222 | PASS |
| `DQ-ext_cost-02` | `ext.product_cost` | completeness | blocking | every category carries low, central and high | 0 categories incomplete | PASS |
| `DQ-ext_cost-03` | `ext.product_cost` | governance | blocking | 100% of rows are badged synthetic (ADR-0002) | 0 unbadged rows | PASS |
| `DQ-ext_cost-04` | `ext.product_cost` | business_rule | blocking | one anchor per scenario, identical across categories (no invented ranking) | 3 scenarios, 3 distinct ratios: central=0.6500, high=0.7500, low=0.5500 | PASS |
| `DQ-ext_disc-01` | `ext.discount_register` | uniqueness | blocking | one register row per order line (112,650) | 112650 rows, 112650 unique | PASS |
| `DQ-ext_disc-02` | `ext.discount_register` | governance | blocking | 100% of rows are badged synthetic (A-22) | 0 unbadged rows | PASS |
| `DQ-ext_disc-03` | `ext.discount_register` | business_rule | blocking | band agrees with discount_pct for every row | 0 inconsistent rows | PASS |
| `DQ-ext_disc-04` | `ext.discount_register` | range | blocking | discount_pct within the documented 0-70 band | 0 out of range | PASS |
| `DQ-mart_cat-01` | `mart.revenue_by_category` | reconciliation | blocking | category item revenue sums to the star | 13181027.13 vs 13181027.13 | PASS |
| `DQ-mart_cat-02` | `mart.revenue_by_category` | business_rule | blocking | cumulative share rises monotonically to 100% | 0 regressions, final 100.00% | PASS |
| `DQ-mart_disc-01` | `mart.discount_band_summary` | reconciliation | blocking | register covers every realised line once; 5 bands present | 13181027.13 vs 13181027.13, 5 bands | PASS |
| `DQ-mart_disc-02` | `mart.discount_band_summary` | completeness | warning | band revenue shares sum to 100% +/- 0.1 | 100.00% | PASS |
| `DQ-mart_inst-01` | `mart.installment_mix` | reconciliation | blocking | installment bands cover realised revenue exactly once | 15373120.01 vs 15373120.01 | PASS |
| `DQ-mart_meta-01` | `meta.table_catalogue` | governance | blocking | every mart table is catalogued with a grain | 0 undocumented mart tables | PASS |
| `DQ-mart_meta-02` | `mart` | governance | blocking | badge audit: modelled marts fully flagged, real marts unflagged | 0 tables mis-badged | PASS |
| `DQ-mart_meta-03` | `mart` | completeness | blocking | no mart table is empty | 0 empty tables | PASS |
| `DQ-mart_meta-04` | `mart` | governance | blocking | every modelled row says MODELLED and is_synthetic | 0 rows mislabelled | PASS |
| `DQ-mart_mix-01` | `mart.discount_band_summary` | business_rule | blocking | mix_shift_check in [0,1] with a consistent flag (A-24) | 0 rows inconsistent | PASS |
| `DQ-mart_prof-01` | `mart.profitability_category` | business_rule | blocking | COGS, gross profit and margin follow KPI-P-01..P-03 exactly | 0 rows break the formula | PASS |
| `DQ-mart_prof-02` | `mart.profitability_category` | completeness | blocking | every category is modelled under all three scenarios | 0 categories incomplete | PASS |
| `DQ-mart_rev-01` | `mart.revenue_monthly` | reconciliation | blocking | monthly net revenue sums to realised revenue in the window | 15373120.01 vs 15373120.01 | PASS |
| `DQ-mart_rev-02` | `mart.revenue_monthly` | reconciliation | blocking | item and freight components each reconcile separately | item 13181027.13/13181027.13, freight 2192092.88/2192092.88 | PASS |
| `DQ-mart_rev-03` | `mart.revenue_monthly` | reconciliation | blocking | monthly order counts sum to distinct realised orders (no fan-out) | 96211 vs 96211 | PASS |
| `DQ-mart_seller-01` | `mart.seller_performance` | reconciliation | blocking | seller item revenue sums to the star | 13181027.13 vs 13181027.13 | PASS |
| `DQ-mart_sens-01` | `mart.margin_sensitivity` | business_rule | blocking | margin(low cost) > margin(central) > margin(high cost), spread = low - high (KPI-P-04) | 0 rows inconsistent | PASS |
| `DQ-mart_state-01` | `mart.revenue_by_state` | reconciliation | blocking | state item revenue sums to the star | 13181027.13 vs 13181027.13 | PASS |
| `DQ-mart_status-01` | `mart.order_status_summary` | reconciliation | blocking | all statuses together reconcile to total known order value | 15786203.57 vs 15786203.57 | PASS |

## 5. Interpretation notes

- **Reconciliation is computed, not declared.** Each mart total is compared to a fresh aggregate over `warehouse.*` inside the same run, so a schema or filter change cannot leave a stale constant passing.
- **The badge audit is a gate, not a note.** `DQ-mart_meta-02` fails if a modelled mart is not 100% flagged or a real mart has a single flagged row; the DDL CHECKs make the opposite state unwritable in the first place.
- **Modelled margin is a range.** `mart.profitability_category` repeats the same margin for every category because the A-21 ratio carries no category information. That is the honest outcome: with no cost data, any per-category ranking would be the assumption read back. `margin_sensitivity.is_rank_stable = true` everywhere is a property of the anchor, not evidence about the business.
- **Discount bands are synthetic.** Item revenue and AOV inside them are real numbers grouped by an invented label; the register exists to prove the band methodology and the mix-shift guard, and no sentence may describe it as observed promotional activity.

