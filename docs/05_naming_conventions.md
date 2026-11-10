# Naming Conventions & File Standards

| Field | Value |
|---|---|
| Document | `docs/05_naming_conventions.md` |
| Version | 1.0 (Phase 1 deliverable) — **frozen** |
| Date | 2026-11-09 |
| Related | `00_project_charter.md`, `04_data_requirements.md` |

**Purpose.** Names are the interface between phases. These rules exist so that a query written in Phase 7 is readable by a reviewer who has never opened the project, and so that no phase invents its own vocabulary.

---

## 1. Identifier schemes

All artefacts that get referenced across documents use a prefixed ID. IDs are permanent: never renumbered, never reused, never deleted.

| Prefix | Applies to | Format | Example | Lives in |
|---|---|---|---|---|
| `BQ-` | Business questions | `BQ-<pillar>-<nn>` | `BQ-C-04` | `01_business_questions.md` |
| `KPI-` | Metrics | `KPI-<pillar>-<nn>` | `KPI-P-03` | `02_kpi_dictionary.md` |
| `A-` | Assumptions | `A-<nn>` | `A-17` | `03_assumptions_log.md` |
| `V-` | Verification checks | `V-<nn>` | `V-02` | `04_data_requirements.md` |
| `DR-` | Decisions (register) | `DR-<nn>` | `DR-05` | `00_project_charter.md` §12 |
| `ADR-` | Architecture decision records | `ADR-<nnnn>` | `ADR-0001` | `docs/adr/` |
| `DQ-` | Data-quality assertions | `DQ-<table>-<nn>` | `DQ_fact_orders_01` | `sql/03_tests/` |
| `INS-` | Report findings | `INS-<nn>` | `INS-07` | `reports/07_findings_log.md` |
| `G-` | Data capability gaps | `G-<nn>` | `G-01` | `04_data_requirements.md` §5 |

**Pillar codes:** `R` revenue/commercial · `P` profitability · `C` customer · `F` funnel · `D` discount · `X` cross-cutting governance.

---

## 2. Database schemas

| Schema | Purpose | Writable by | Read by |
|---|---|---|---|
| `raw` | Immutable landing zone; all columns `TEXT` + `load_ts` + `source_file` | ingestion only | staging only |
| `stg` | Typed, cleaned, conformed | pipeline | warehouse, funnel, tests |
| `warehouse` | Star schema A (Olist) — `dim_*`, `fact_*` | pipeline | mart, tests |
| `funnel` | Star schema B (REES46) — `dim_*`, `fact_*` | pipeline | mart, tests |
| `ext` | Synthetic, badged extension tables | pipeline | warehouse, mart |
| `mart` | Business outputs — the only BI contract | pipeline | Power BI, reports |
| `qa` | `check_results`, `rejected_rows` | tests | pipeline gates |
| `meta` | `pipeline_runs`, `table_catalogue`, `parameters` | pipeline | everything |

No schema may read from a schema that is not to its left in this table's flow, and nothing writes to `mart` except the pipeline.

---

## 3. Tables

| Layer | Pattern | Example | Notes |
|---|---|---|---|
| Raw | `raw.<source>_<entity>` | `raw.olist_orders` | Mirrors the source file name |
| Staging | `stg.<entity>` | `stg.order_items` | Singular entity name, plural table |
| Dimension | `warehouse.dim_<entity>` | `warehouse.dim_customer` | One row per natural key member |
| Fact | `warehouse.fact_<process>` | `warehouse.fact_order_items` | Name states the process, not the source |
| Funnel | `funnel.dim_*` / `funnel.fact_*` | `funnel.fact_sessions` | Same patterns, separate schema |
| Synthetic | `ext.<subject>` | `ext.discount_register` | Always `is_synthetic = true` |
| Mart | `mart.<business_area>_<content>` | `mart.revenue_monthly` | Named for the business question, never for the query |
| Tests | `qa.check_results` | — | Single table for all assertions |

**Forbidden table names:** `temp_*`, `test_*` (outside `qa`), `data`, `table1`, `new_*`, `final_*`, `v2`. If a table is temporary, use a CTE; if it is superseded, drop it in the same migration.

---

## 4. Columns

### 4.1 Keys

| Concept | Convention | Example |
|---|---|---|
| Surrogate key | `<entity>_sk`, integer, PK of the dimension | `customer_sk` |
| Natural key | `<entity>_id` (or the source's exact name) | `order_id`, `product_id` |
| Composite fact PK | Natural keys of the grain, in grain order | `PRIMARY KEY (order_id, order_item_id)` |
| Foreign key | `<dimension>_sk` | `product_sk` |
| Date key | `date_key` (integer `YYYYMMDD`) or `purchase_date` | `purchase_date` |
| Degenerate dimension | Natural key kept on the fact | `order_id` on `fact_orders` |

### 4.2 Flags, dates, measures

| Kind | Prefix / suffix | Example |
|---|---|---|
| Boolean | `is_` / `has_` | `is_realised`, `has_purchase`, `is_synthetic` |
| Timestamp | `_at` | `approved_at`, `order_purchase_at` |
| Date | `_date` | `purchase_date`, `first_order_date` |
| Duration / count | `_days`, `_count`, `_qty` | `delivery_days`, `event_count` |
| Money | `_value`, `_amount` | `price`, `freight_value`, `total_order_value` |
| Rate / ratio | `_pct`, `_rate`, `_index` | `margin_pct`, `retention_rate`, `price_index` |
| Score | `_score` | `review_score`, `r_score` |
| Provenance | `is_synthetic`, `provenance_tag`, `assumption_source` | `is_synthetic` |

### 4.3 Column rules

- `snake_case`, lowercase, no spaces, no camelCase, ASCII only.
- No abbreviations except the approved list: `id`, `sk`, `fk`, `pct`, `qty`, `amt`, `avg`, `min`, `max`, `ts`, `dt`, `l1/l2` (hierarchy level).
- Units belong in the name when ambiguous: `weight_g`, `volume_cm3`, `duration_minutes`.
- Currency is never in the name (`price`, not `price_brl`) because the project is single-currency; currency is documented once in the data dictionary.
- Never name a column after its source system (`olist_status`) — name it after its meaning (`order_status`).

---

## 5. Constraints and indexes

| Object | Pattern | Example |
|---|---|---|
| Primary key | `pk_<table>` | `pk_fact_order_items` |
| Foreign key | `fk_<table>__<dimension>` | `fk_fact_order_items__dim_product` |
| Unique | `uq_<table>__<columns>` | `uq_dim_customer__customer_unique_id` |
| Check | `ck_<table>__<rule>` | `ck_product_cost__is_synthetic` |
| Index | `ix_<table>__<columns>` | `ix_fact_order_items__purchase_date_product` |

Constraint and index names are written explicitly (never auto-generated), so migration diffs are readable.

---

## 6. SQL files

### 6.1 Path convention

```
sql/<layer_number>_<layer>[/<sub-area>]/<nn>_<verb>_<object>.sql
```

| Example | Meaning |
|---|---|
| `sql/00_ddl/01_create_schemas.sql` | schema creation |
| `sql/01_raw/01_create_raw_tables.sql` | landing DDL |
| `sql/02_staging/03_stg_order_items.sql` | staging transform |
| `sql/03_tests/05_dq_fact_orders.sql` | quality assertions |
| `sql/04_warehouse/02_load_fact_order_items.sql` | fact load |
| `sql/05_analytics/revenue/01_monthly_revenue_trend.sql` | analytical query |
| `sql/06_funnel/02_session_stages.sql` | funnel query |

Ordering numbers are two digits and are executed in ascending order within a layer.

### 6.2 Mandatory file header

Every analytical file starts with this block, filled in. A query without a header does not merge.

```sql
-- =============================================================================
-- File:      sql/05_analytics/revenue/01_monthly_revenue_trend.sql
-- Business:  BQ-R-01 — monthly net realised revenue and trend, analysis window only
-- Grain:     one row per calendar month
-- KPIs:      KPI-R-04, KPI-R-12, KPI-R-14
-- Sources:   warehouse.fact_orders, warehouse.dim_date
-- Provenance: REAL
-- Assumes:   A-02 (analysis window), A-03 (delivered = realised)
-- Output:    mart.revenue_monthly (month, revenue, orders, aov, mom_pct, ma3)
-- Validated: totals reconcile to stg revenue (reports/04_sql_results_review.md)
-- =============================================================================
```

### 6.3 SQL style rules

- Keywords uppercase (`SELECT`, `FROM`, `WHERE`); identifiers lowercase.
- One clause per line; `JOIN` conditions on the `ON` line; leading commas avoided.
- Every `JOIN` states its cardinality in a comment (`-- 1:N orders → items`).
- CTEs named for what they contain (`base_orders`, `monthly_revenue`), not `cte1`.
- `NULLIF` on **every** division; `COALESCE` only where a zero is semantically correct.
- No `SELECT *` outside exploratory profiling notebooks.
- No `CURRENT_DATE` / `NOW()` in any analytical query — use `meta.parameters.snapshot_date`.
- Money cast to `NUMERIC(12,2)`; percentages to `NUMERIC` with explicit `ROUND(..., 2)` at presentation only.
- Comments explain **why**, not what.

---

## 7. Python

| Item | Convention | Example |
|---|---|---|
| Modules | lowercase, `snake_case` | `load_facts.py` |
| Functions | `snake_case`, verb-first | `load_dimension_customer()` |
| Constants | `UPPER_SNAKE` | `ANALYSIS_START_DATE` |
| Config | environment variables via `src/utils/config.py`, loaded from `.env` | `DB_HOST` |
| Logging | module-level logger, no `print` in pipeline code | `logger.info("loaded %s rows", n)` |
| Errors | raise with context; never bare `except` | `raise LoadError(f"table={t}")` |
| Files | one responsibility per module; no notebook logic imported by the pipeline | — |

---

## 8. DAX measures

| Kind | Pattern | Example |
|---|---|---|
| Base measure | plain business name, Title Case | `Total Revenue` |
| Ratio | `<Measure> %` | `Gross Margin %` |
| Time comparison | `<Measure> LM` / `<Measure> MoM %` / `<Measure> YTD` | `Revenue MoM %` |
| Modelled | suffix `[MODELLED]` in the display name | `Gross Profit [MODELLED]` |
| Display folder | one per pillar | `Revenue`, `Customer`, `Funnel`, `Discount` |

A measure whose name does not match its KPI definition in `02_kpi_dictionary.md` is a defect, regardless of whether the number is right.

---

## 9. Documents

`docs/<nn>_<topic_in_snake_case>.md`, numbered in creation order, never renumbered:

`00_project_charter.md` · `01_business_questions.md` · `02_kpi_dictionary.md` · `03_assumptions_log.md` · `04_data_requirements.md` · `05_naming_conventions.md` · `06_feasibility_lock.md` …

Reports: `reports/<nn>_<topic>.md`. ADRs: `docs/adr/<nnnn>-<slug>.md` (e.g. `0001-two-star-schemas.md`).

---

## 10. Git

| Item | Convention | Example |
|---|---|---|
| Default branch | `main` | — |
| Phase branch | `phase/<nn>-<slug>` | `phase/03-staging-dq` |
| Feature branch | `feat/<slug>` | `feat/rfm-scoring` |
| Commit | `<type>(<scope>): <imperative summary>` | `feat(staging): dedupe review rows by latest answer` |
| Types | `feat`, `fix`, `docs`, `test`, `refactor`, `chore`, `perf` | — |
| Merge | `--no-ff` so phase boundaries stay visible in history | — |
| Tags | `v<major>.<minor>.<patch>` at phase completion | `v1.0.0` |

Commit messages state **why**, not what the diff already shows. No commit contains data files, `.env`, `.pbix` temp files, or generated credentials.

---

## 11. Forbidden patterns

| Forbidden | Why | Instead |
|---|---|---|
| `SELECT *` in analytics | Hides grain and column drift | Explicit column list |
| `CURRENT_DATE` in analysis | Makes results irreproducible | `meta.parameters.snapshot_date` |
| Division without `NULLIF` | Division-by-zero errors and silent infinities | `NULLIF(x,0)` |
| `0` for an unobserved retention cell | Reads as total churn | `NULL` |
| Joining `funnel` to `warehouse` | Different retailer, different period | Keep them separate; never blend |
| Unbadged synthetic dependency | Fabricated-looking findings | `[MODELLED]` badge + `is_synthetic` |
| `temp_*` tables | Untraceable state | CTEs |
| Numbers in prose without a query | Unverifiable claims | Cite the `KPI-`/`INS-` ID |
| "Discounts drove / caused" | Unsupported causality | "is associated with" (A-25) |
| Renaming or renumbering an ID | Breaks cross-document traceability | Append a new ID; mark the old `SUPERSEDED` |

---

## 12. Quick reference card

```
schemas    raw → stg → warehouse | funnel → mart → (BI)
           ext (synthetic) · qa · meta

tables     raw.<src>_<entity>      stg.<entity>
           dim_<entity>            fact_<process>
           mart.<area>_<content>   ext.<subject>

columns    <entity>_sk    <entity>_id    <dim>_sk
           is_/has_  *_at  *_date  *_days  *_count
           *_value  *_pct  *_rate  *_index  *_score

ids        BQ-R-01  KPI-P-03  A-17  V-02  DR-05  DQ_fact_orders_01  INS-07

files      sql/<nn>_<layer>/<nn>_<verb>_<object>.sql
           docs/<nn>_<topic>.md   reports/<nn>_<topic>.md

commit     feat(staging): dedupe review rows by latest answer
```

---

## 13. Change log

| Date | Change |
|---|---|
| 2026-11-09 | v1.0 created and frozen |
