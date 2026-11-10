# Project Charter — E-commerce BI & Revenue Analytics Platform

| Field | Value |
|---|---|
| Document | `docs/00_project_charter.md` |
| Version | 1.0 (Phase 1 deliverable) |
| Status | **Frozen** — changes require a Decision Register entry (§12) |
| Date | 2026-11-09 |
| Owner | Project author (solo) |
| Related | `01_business_questions.md`, `02_kpi_dictionary.md`, `03_assumptions_log.md`, `04_data_requirements.md`, `05_naming_conventions.md` |

---

## 1. Project statement

Build a production-style, reproducible **e-commerce BI and revenue analytics platform** over a real public marketplace dataset: a layered PostgreSQL warehouse with a documented dimensional model, a documented analytical SQL library, automated data-quality tests, a six-page Power BI dashboard, and an executive recommendation report.

The project is a **case study of a public dataset (Olist marketplace, 2016–09 → 2018–10)**, not a live client engagement. It is never described otherwise — not in the README, not on a resume, not in an interview.

**What this project is judged on:** the defensibility of its decisions, not the polish of its charts. Specifically: why two stars, why the funnel lives in a separate schema, why profit is badged as modelled, why cohort month is a proxy, why discount analysis makes no causal claim.

---

## 2. Business context and analytical scope

Five analytical pillars, each answering decisions a real marketplace operator faces:

| # | Pillar | Primary persona | Core decision it supports |
|---|---|---|---|
| 1 | Revenue & commercial performance | EXEC (CEO/CFO) | Where growth comes from, and whether it is concentrated or broad |
| 2 | Profitability | EXEC, CAT | Which revenue is worth having, and where cost assumptions must be validated |
| 3 | Customer cohorts, retention & RFM | CRM | When and whom to target for a second purchase |
| 4 | Sales funnel & conversion | GROWTH | Where journey friction sits and which categories leak hardest |
| 5 | Discount & price-promotion effectiveness | GROWTH, CAT | Whether depth is buying volume or only giving away margin |

Personas: **EXEC** (commercial and financial leadership), **GROWTH** (marketing/growth), **CAT** (category/merchandising), **CRM** (retention/CRM).

### 2.1 Explicitly out of scope

Recorded here so later phases do not drift into them:

- Predictive modelling (churn prediction, LTV forecasting, propensity models) — the project demonstrates BI and analytical SQL, not ML.
- Real-time / streaming ingestion.
- Cloud warehouse, microservices, APIs, orchestration frameworks (dbt, Airflow, Dagster).
- Marketing attribution, CAC, ROAS, campaign analysis — no spend, channel, or campaign data exists.
- Inventory, logistics-cost, or supply-chain analysis — no cost or inventory data exists.
- A parallel Tableau build (optional Phase 10 stretch only).
- Any customer-level PII (none exists; the dataset is anonymised).
- Causal claims about discounts (see ASSUMPTION A-25).

---

## 3. Data strategy (frozen)

Three provenance layers. Layers are **never blended inside a single unlabelled figure**.

| Layer | Source | Role | Why |
|---|---|---|---|
| **L1 — REAL transactional** | Olist Brazilian E-Commerce Public Dataset (9 CSVs) | Star-schema backbone; revenue, geography, category, delivery, cohort/retention, RFM, installments | Real orders, items, prices, freight, payments, reviews, geography |
| **L2 — REAL behavioural (isolated)** | REES46 / Open CDP multi-category event log | Sessionisation and funnel conversion, in a separate `funnel` schema | The only layer with pre-purchase events |
| **L3 — SYNTHETIC, badged** | `ext.product_cost`, `ext.discount_register` | Margin and discount-band methodology | Neither COGS nor a discount field exists in L1; fabricating them silently would invalidate the project |

**Verified capability gaps that force this design** (see `04_data_requirements.md` §5): Olist has no COGS, no list price/discount, no signup date, no pre-purchase events, no quantity field, no refunds, no tax. REES46 has no checkout event, no order value, no geography, no customer profile.

### 3.1 The provenance rule (non-negotiable)

1. Every KPI carries exactly one provenance tag: `REAL`, `PROXY`, `MODELLED`, or `BLOCKED` (defined in `02_kpi_dictionary.md` §1).
2. Every modelled figure is badged **`[MODELLED]`** in SQL output, on the dashboard canvas, and in every report sentence.
3. Synthetic tables are constrained at the database level (`is_synthetic = true`), so a synthetic row cannot exist unbadged.
4. The executive report separates *findings from real data* from *modelled scenarios* into two distinct sections.
5. No resume bullet, README claim, or interview answer presents a `[MODELLED]` or `PROXY` figure as an observed business result.

### 3.2 No-join contract

The `warehouse` (Olist) and `funnel` (REES46) subject areas are **different retailers in different periods**. They are never joined, and their metrics are never combined into a single rate, ratio, or total. This is a hard architectural rule, enforced in Phase 7 and audited in Phase 10.

---

## 4. Technology stack (frozen)

| Layer | Choice | Reason | Deliberately rejected |
|---|---|---|---|
| Database | PostgreSQL 16 (Docker Compose; native fallback) | Window functions, CTEs, `NTILE`, date spine, `EXPLAIN ANALYZE` — everything the SQL showcase needs; 100k rows needs no warehouse | Cloud warehouse (cost, latency, no added skill signal) |
| Ingestion | Python 3.11, pandas, SQLAlchemy/psycopg, Kaggle API | 100k rows fits pandas; no Spark | Spark, Airflow |
| Transform | Layered SQL executed in dependency order | The SQL *is* the portfolio artefact | dbt (hides the SQL being demonstrated) |
| Orchestration | Single `make` / `run_all.py`, idempotent, logged to `meta.pipeline_runs` | Reproducibility without infrastructure | Any scheduler |
| Data quality | SQL assertion suite + pytest wrapper → `qa.check_results` | Proportionate, transparent, CI-able | Great Expectations |
| BI | **Power BI Desktop** (Import mode) | Free, native on Windows, star-schema-native model, DAX + Power Query both on display, high job-ad frequency | Tableau (Desktop is paid; Public limits unhelpful here) |
| Docs | Markdown + Mermaid | Renders on GitHub with no build step | Wiki, static-site generator |
| VCS | Git, conventional commits, phase branches | Readable history is itself a signal | — |

---

## 5. Architecture

```mermaid
flowchart TD
    subgraph SRC["1 · SOURCES"]
        A1[Olist 9 CSVs<br/>2016-09 - 2018-10]
        A2[REES46 events<br/>2019-10 - 2020-04]
        A3[Synthetic, badged<br/>ext.product_cost<br/>ext.discount_register]
    end
    subgraph RAW["2 · raw"]
        R1[raw.olist_*<br/>TEXT + load_ts + source_file]
        R2[raw.rees46_events]
    end
    subgraph STG["3 · stg"]
        S1[typed / cleaned / conformed<br/>orders  items  customers  products<br/>payments  sellers  geo  reviews]
        S2[stg.events<br/>deduped + validated]
    end
    subgraph WH["4 · warehouse (star A)"]
        F1[fact_order_items<br/>grain: order line]
        F2[fact_orders<br/>grain: order]
        D1[dim_date  dim_customer  dim_product<br/>dim_seller  dim_geography<br/>dim_order_status  dim_payment_type]
    end
    subgraph FUN["5 · funnel (star B)"]
        F3[fact_sessions<br/>grain: session]
        F4[fact_events<br/>grain: event]
        D2[dim_funnel_date  dim_funnel_product]
    end
    subgraph MART["6 · mart"]
        M1[revenue / profitability / discount]
        M2[cohorts / retention / RFM]
        M3[funnel conversion]
    end
    subgraph GOV["7 · qa + meta"]
        Q1[qa.check_results]
        Q2[meta.pipeline_runs<br/>meta.table_catalogue]
    end
    P1[8 · Power BI<br/>6 pages, ~30 DAX measures]
    A1 --> R1 --> S1 --> WH --> MART --> P1
    A2 --> R2 --> S2 --> FUN --> MART
    A3 --> WH
    S1 --> Q1
    S2 --> Q1
    WH --> Q1
    GOV -.gates every stage.-> WH
```

**Layer rules**
- `raw` is immutable and untyped (all `TEXT`) so type problems are visible, not silently truncated.
- `stg` is typed, deduplicated, conformed, and documented; all analysis reads from here or above, never from `raw`.
- `warehouse` and `funnel` are separate subject areas with separate date dimensions.
- `mart` is the only contract Power BI sees.
- Loads are full-refresh and idempotent. Incremental loading is **designed** (`_loaded_at`, natural keys, upsert shape) but **not implemented** — documented as future state, never claimed as built.

---

## 6. Development phases and gates

| # | Phase | Gate signal |
|---|---|---|
| 1 | Business Discovery, Requirements & Metric Dictionary | Every KPI has formula, grain, provenance, and a data-availability flag |
| 2 | Data Acquisition, Profiling & Feasibility Lock | 100% of KPIs classified; row counts reconciled to source |
| 3 | Raw → Staging: Cleaning, Conforming & Data Quality | 0 blocking DQ failures; ≥30 automated assertions |
| 4 | Dimensional Model & PostgreSQL Warehouse | Grain proven by test; 0 FK orphans; dictionary complete |
| 5 | Core Analytical SQL: Revenue, Profitability, Discount | All `mart` totals reconcile to source; every modelled figure badged |
| 6 | Customer Analytics: Cohorts, Retention & RFM | Methodology hand-verified; immature-cohort guard in place |
| 7 | Funnel & Event Analytics | Monotonicity asserted; proxy disclosed; no cross-source mixing |
| 8 | Semantic Model & Power BI Dashboards | 12+ DAX-to-SQL reconciliations at zero variance |
| 9 | Insight Synthesis & Executive Report | Every sentence traceable to a query and a provenance tag |
| 10 | Hardening, Documentation, GitHub & Interview Pack | Clean-clone reproduction succeeds |

```mermaid
flowchart LR
    P1[1 Business<br/>& Metrics] --> P2[2 Data<br/>Feasibility] --> P3[3 Staging<br/>& Quality] --> P4[4 Warehouse<br/>Modelling]
    P4 --> P5[5 Revenue / Profit<br/>/ Discount] --> P8[8 Power BI]
    P4 --> P6[6 Cohorts /<br/>RFM] --> P8
    P4 --> P7[7 Funnel] --> P8
    P8 --> P9[9 Insights &<br/>Exec Report] --> P10[10 Hardening &<br/>Portfolio]
```

**Execution order for a solo builder:** 1 → 2 → 3 → 4 → 5 → 6 → 7 → 8 → 9 → 10. Phases 5–7 are technically independent after Phase 4 but are built in order so each reuses shared SQL patterns.

---

## 7. Definition of done (applies to every phase)

A phase is complete only when **all five** hold:

1. Every item on its gate checklist is ticked.
2. Its tests/assertions pass on a clean run.
3. Its report is committed under `reports/`.
4. A single documented command reproduces its artefacts.
5. Any new assumption is logged in `03_assumptions_log.md` with an impact statement.

Code existing is never sufficient.

---

## 8. Cross-phase invariants

1. Definitions frozen in Phase 1 change only via a Decision Register entry (§12) **and** a changelog entry, followed by a re-run of every dependent mart.
2. No synthetic table is referenced without a `[MODELLED]` badge anywhere in the stack.
3. `funnel` metrics are never combined with `warehouse` metrics.
4. Any number appearing in both SQL and DAX must reconcile exactly.
5. No number appears in a report, README, resume, or interview answer that cannot be regenerated by a named query.

---

## 9. Success criteria (what "portfolio-ready" means, measurably)

- 2 star schemas, 3 fact-grain declarations each proven by a test.
- ≥30 automated data-quality assertions, all stored in `qa.check_results`.
- ≥18 documented analytical SQL queries, every file with a business-question header.
- 100% of `mart` totals reconciled to `stg` (exact, not approximate).
- 6 dashboard pages, ~30 governed DAX measures, ≥12 reconciliations at zero variance.
- 1 one-page executive report, ≤5 headline findings, 3 prioritised recommendations.
- 1 clean-clone reproduction completed and logged.
- 0 unbadged modelled claims; 0 causal claims about discounts.

---

## 10. Document map

| Document | Status | Owner phase |
|---|---|---|
| `00_project_charter.md` | ✅ Phase 1 | 1 |
| `01_business_questions.md` | ✅ Phase 1 | 1 |
| `02_kpi_dictionary.md` | ✅ Phase 1 | 1 |
| `03_assumptions_log.md` | ✅ Phase 1 (living) | 1–10 |
| `04_data_requirements.md` | ✅ Phase 1 | 1 |
| `05_naming_conventions.md` | ✅ Phase 1 | 1 |
| `06_feasibility_lock.md` | ✅ Phase 2 (living addenda per phase) | 2 |
| `07_warehouse_design.md` | ✅ Phase 4 | 4 |
| `08_mart_design.md` | ✅ Phase 5 | 5 |
| `09_customer_analytics.md` | ✅ Phase 6 | 6 |
| `10_data_dictionary.md` | ✅ Phase 10 (generated from the live catalogue) | 10 |
| `11_causality_statement.md` | ✅ Phase 10 | 10 |

*Row note (Phase 5): documents are numbered in creation order and never renumbered, so the two unfinished items above take the next free numbers rather than the ones sketched here in Phase 1.*
| ~~`10_rfm_methodology.md` / `11_retention_methodology.md`~~ | SUPERSEDED — both methodologies were written into `09_customer_analytics.md` rather than split across two files | 6 |
| `12_funnel_methodology.md` | ✅ Phase 7 | 7 |
| `13_dax_measures.md` / `14_dashboard_guide.md` | ✅ Phase 8 | 8 |
| `15_case_studies.md` | ✅ Phase 9 | 9 |
| `16_interview_prep.md` / `17_self_review.md` | ✅ Phase 10 | 10 |
| `adr/0001-two-star-schemas.md` / `adr/0002-provenance-and-synthetic-extension.md` | ✅ Phase 2/10 | 2 |
| `README.md` (root) | ✅ Phase 10 | 10 |

---

## 11. Known risks

| Risk | Mitigation |
|---|---|
| Fabricating COGS/discount findings | Provenance rule §3.1; `is_synthetic` constraints; badge audit in Phase 5 |
| Grain errors (fan-out from payments) | Grain tests on every fact from Phase 4 |
| Funnel presented as 5 real stages | Checkout proxy labelled in methodology docs and on the dashboard canvas |
| Immature-cohort retention flattery | `has_full_window` guard; `NULL` instead of `0` |
| Scope creep | §2.1 out-of-scope list; gates enforced |
| Over-modelling the warehouse | Every table must justify its grain and consumer |

---

## 12. Decision register

| ID | Decision | Rationale | Locked at |
|---|---|---|---|
| DR-01 | Power BI as primary BI platform | Free, Windows-native, strongest dimensional-modelling signal, high job-ad frequency | Phase 1 |
| DR-02 | Olist as the transactional backbone | Only candidate with real orders + items + prices + geography + reviews over 2+ years | Phase 1 |
| DR-03 | REES46 as the funnel source, in an isolated schema | Only candidate with real pre-purchase events | Phase 1 |
| DR-04 | Badged synthetic extension for COGS and discounts | Requirements that cannot be met from real data must be modelled explicitly, never fabricated | Phase 1 |
| DR-05 | Two stars, never joined | Different retailers and periods; joining them would be a category error | Phase 1 |
| DR-06 | No dbt / Airflow / cloud warehouse | Keeps the SQL visible and the project proportionate | Phase 1 |
| DR-07 | Power BI Import mode, not DirectQuery | 100k rows; DirectQuery adds latency with no benefit | Phase 1 |
| DR-08 | Acquisition month = first delivered order month (proxy) | Olist has no signup date; proxy is documented, not hidden | Phase 1 |
| DR-09 | REES46 analysed on the 2019-11 monthly file | Keeps the pipeline fast and reproducible; expansion is an explicit later option. **Superseded by DR-11** | Phase 1 |
| DR-10 | Full-refresh idempotent loads; incremental designed but not built | Proportionate to data volume; avoids claiming unbuilt sophistication | Phase 1 |
| DR-11 | REES46 source changed to `electronics-events.csv.gz` (885,129 events, **2020-09-24 → 2021-02-28**) | DR-09's 2019-11 file is 2.69 GB compressed / ~9 GB uncompressed against 33 GB free disk; this file carries the same schema (`user_session`, view/cart/purchase) at 21 MB, and was measured rather than assumed. Cost: the funnel describes one retailer over five months, and the file contains no `remove_from_cart` events — which blocks F-05 and F-09 | Phase 2 |

New decisions are appended, never edited in place. Superseded entries keep their row and gain `Superseded by DR-xx`.

---

## 13. Glossary

| Term | Meaning in this project |
|---|---|
| **Grain** | The exact meaning of one row in a table, stated in one sentence and proven by a uniqueness test |
| **Provenance tag** | `REAL` / `PROXY` / `MODELLED` / `BLOCKED` — what kind of evidence a KPI rests on |
| **Star schema** | Fact tables (measures, keys, grain) surrounded by denormalised dimensions |
| **Acquisition month (proxy)** | First *delivered order* month, used because no signup date exists |
| **Snapshot date** | Fixed RFM reference date = max purchase timestamp + 1 day; never `CURRENT_DATE` |
| **Price index** | Item price ÷ the product's trailing 90-day median price; a real derived proxy for promotional depth |
| **Checkout proxy** | A session with a cart whose next purchase has no intervening `remove_from_cart`; not an observed checkout |
| **Immature cohort cell** | A cohort-month combination whose observation window has not elapsed; stored as `NULL`, never `0` |
| **Badge** | The literal string `[MODELLED]` attached to any figure resting on synthetic or assumption-driven inputs |
| **Feasibility lock** | The Phase 2 document that assigns each KPI a verdict and cannot be silently changed later |
