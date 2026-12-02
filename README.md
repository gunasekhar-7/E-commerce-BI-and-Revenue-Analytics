# E-commerce BI & Revenue Analytics Platform

A layered PostgreSQL warehouse, an analytical SQL library, an automated data-quality suite, a
Power BI semantic model and an executive report — built over **two real public datasets** that are
deliberately never joined.

This is a **case study of a public dataset**, not a client engagement. It is Olist's Brazilian
marketplace (delivered orders, 2017-01 → 2018-08) and REES46's electronics event log
(2020-09 → 2021-02), used to demonstrate warehouse design, metric governance and analytical
judgement.

---

## Business question

> **Where does marketplace revenue concentrate across categories and regions, why doesn't repeat purchasing compound, where do pre-purchase shopping sessions drop off, and which profitability or discount questions cannot be answered honestly without missing cost and checkout feeds?**

Every analytical SQL script and dashboard page maps to a persona-owned question (`EXEC`, `GROWTH`, `CAT`, `CRM`) in `docs/01_business_questions.md`.

---

## The short version

| | |
|---|---|
| Warehouse | `raw` → `stg` → `warehouse` (star A) / `funnel` (star B) → `mart` → Power BI |
| Facts | order line, order, session, event — each grain proven by a test |
| Tests | 77 pytest gates, every assertion also written to `qa.check_results` |
| Traceability | 25 executive-report claims, each re-executed against its source query on every build |
| BI | 33 tables, 11 relationships, 44 DAX measures, 18 reconciliations at zero variance |
| Report | 1 page, 5 findings, 3 recommendations, 0 untraced numbers |

Run `python -m src.pipeline.run_all` to rebuild every artefact from `data/raw`.

---

## Architecture

```mermaid
flowchart LR
    subgraph SRC["1 · Public & Badged Sources"]
        OL["Olist Marketplace (9 CSVs)<br/>2017-01 → 2018-08"]
        RE["REES46 Event Log (.csv.gz)<br/>2020-09 → 2021-02"]
        EXT["ext (Synthetic, Badged)<br/>product_cost · discount_register"]
    end
    subgraph ING["2 · Raw & Staging"]
        RAW["raw.* (10 tables)<br/>immutable TEXT"]
        STG["stg.* (11 tables)<br/>typed · deduped"]
        QA["qa.check_results<br/>qa.rejected_rows"]
    end
    subgraph STARS["3 · Two Isolated Stars"]
        WH["warehouse.* (Star A)<br/>3 facts · 7 dims"]
        FN["funnel.* (Star B)<br/>2 facts · 1 dim"]
    end
    subgraph OUT["4 · Governance & BI"]
        MRT["mart.* (26 tables)<br/>REAL · PROXY · MODELLED"]
        PBI["powerbi/<br/>44 DAX measures · 18 reconciliations"]
        RPT["reports/08_executive_report.md<br/>25 verified [C-xx] claims"]
    end
    OL --> RAW --> STG --> WH --> MRT --> PBI
    RE --> RAW
    EXT --> MRT
    STG --> FN --> MRT
    STG --> QA
    WH --> QA
    FN --> QA
    MRT --> RPT
```

---

## Why it is built this way

Three decisions carry most of the project's value, and each is documented rather than assumed:

1. **Two stars, never joined.** Olist and REES46 are different retailers in different periods.
   Joining them at fact level would be a category error, so they live in separate schemas with
   separate date dimensions and separate metrics. Enforced by `tests/test_hardening.py`, which
   fails if a single SQL statement touches both schemas.
   → `docs/adr/0001-two-star-schemas.md`
2. **Profit is modelled, and says so.** Olist has no cost data. Rather than fabricate a margin,
   the project ships a badged synthetic cost table with a stated sensitivity band, constrained at
   the database level (`is_synthetic = true`) so an unbadged modelled figure cannot exist.
   → `docs/adr/0002-provenance.md`
3. **Every published number is a database row.** Each figure in the executive report carries a
   `[C-xx]` marker resolving to `mart.insight_claim`, which stores the sentence, the value, the
   provenance tag and a **re-executable query**. The build fails if a claim stops reproducing, or
   if a numeric sentence carries no claim.
   → `reports/10_insight_validation.md`

The project is judged on those decisions, not on chart polish.

---

## Quickstart

Requires Docker Desktop, Python 3.11 and ~150 MB of free data files.

```bash
# 1. Database
cp .env.example .env                      # then set POSTGRES_PASSWORD (required; no fallback)
docker compose up -d                      # postgres binds to 127.0.0.1 only

# 2. Python environment
python -m venv .venv
.venv/Scripts/python -m pip install -r requirements.txt     # bin/ on Unix

# 3. Data (~141 MB, checksum-verified, not committed)
.venv/Scripts/python -m src.ingest.download_data            # or restore from data/raw + verify

# 4. Everything
.venv/Scripts/python -m src.pipeline.run_all

# 5. Verify
.venv/Scripts/python -m pytest tests/ -q
```

`run_all` is idempotent: it recreates schemas, reloads, rebuilds every mart and rewrites every
report.

### Measured pipeline telemetry (full rebuild)

- **Rows processed:** `2,436,051` raw rows across 10 source tables → `1,563,469` staged rows → `1,895,917` star-schema rows (`467,755` `warehouse` + `1,428,162` `funnel`) → `97,625` mart rows
- **Quarantine & DQ error rate:** `162` malformed events routed to `qa.rejected_rows` (`0.0066%` of raw rows: `null user_session` in REES46); `145 / 146` SQL DQ checks pass (`0` blocking failures; `1` non-blocking source warning `DQ-pay-04`)
- **Runtime & verification:** `319.1s` end-to-end across all `9` stages, `18 / 18` DAX-to-SQL semantic reconciliations at zero variance, `25 / 25` report claims verified, `77 / 77` pytest checks passing

Single stages, if you want them:

```bash
python -m src.pipeline.init_db        # schemas, governance tables, DDL
python -m src.ingest.load_raw         # CSV/gzip → raw.*
python -m src.pipeline.run_staging    # typing, dedup, conformity + DQ suite
python -m src.pipeline.run_warehouse  # star A: dimensions, facts, grain tests
python -m src.pipeline.run_marts      # revenue, profitability, discount + badges
python -m src.pipeline.run_customers  # cohorts, retention, RFM
python -m src.pipeline.run_funnel     # star B: sessions, funnel conversion
python -m src.pipeline.run_semantic   # BI reconciliation mart + DAX cross-check
python -m src.pipeline.run_insights   # 25 claims, re-executed; exec report gate
```

---

## What the analysis found

Full detail with claim ids: **`reports/08_executive_report.md`**.

| Finding | Evidence |
|---|---|
| Revenue is concentrated but not top-heavy — the top 20% of categories hold 76.33% of item revenue while the leader holds 9.33% | [C-05] [C-06] |
| São Paulo and Rio de Janeiro get measurably different service: 4.50% vs 12.15% late delivery, on 38.36% vs 13.29% of revenue | [C-07]–[C-10] |
| The customer base does not compound: 3.00% repeat rate, 1.03 orders per customer, 97.00% single-purchase customers | [C-11]–[C-13] |
| Margin is a scenario, not an observation — a 25.0%–45.0% band with a 35.0% central case, because no cost field exists | [C-17]–[C-19] |
| In the funnel the leak is post-cart: 8.451% of view sessions add to cart and 58.987% of those purchase | [C-21] [C-22] |

Numbers above are claim-marked on purpose: each resolves to a row in `mart.insight_claim` and is
regenerated by `run_insights`. Anything structural (test counts, table counts) is regenerated by
`pytest` and `reports/07_semantic_validation.md`.

---

## Provenance discipline

Every KPI carries exactly one tag — `REAL`, `PROXY`, `MODELLED` or `BLOCKED` — and the tag travels
with the number into the report.

| Tag | Meaning | Example here |
|---|---|---|
| REAL | Measured in the source data | Delivered revenue, late-delivery rate |
| PROXY | A real derived signal standing in for an unmeasured concept | Acquisition month = first delivered order month; price index |
| MODELLED | Rests on a stated assumption or synthetic input | Gross margin band, discount-band methodology |
| BLOCKED | Cannot be computed from available data | Checkout stage, cart-removal analysis, logistics cost |

Two KPIs are blocked rather than approximated, and the report says so at sentence level. What each
missing feed would unlock: `reports/09_data_limitations.md`.

No causal claim is made about discounts anywhere in the stack:
`docs/11_causality_statement.md`.

---

## Repository layout

```
docs/         charter, KPI dictionary, assumptions log, method docs, ADRs, interview pack
sql/          DDL, raw, staging, tests, warehouse, marts, customers, funnel, semantic, insights
src/          ingest, pipeline runners, profiling, utilities
tests/        pytest gates for every layer (77)
reports/      validation and analysis reports, executive report, clean-clone log
powerbi/      model documentation and DAX measures (text; no binary .pbix committed)
data/         documented sources + checksum manifest (data files are not committed)
```

Start at `docs/00_project_charter.md` for the full plan, or `docs/17_self_review.md` for an honest
account of what this project does and does not demonstrate.

---

## Data and licence

Olist Brazilian E-Commerce Public Dataset (CC BY-NC-SA 4.0) via Kaggle/HuggingFace mirror;
REES46 eCommerce events (CC BY 4.0). Attribution and integrity detail: `data/README.md`.
No data is redistributed here — only the manifest of what to fetch and how it is verified.
"# E-commerce-BI-and-Revenue-Analytics" 
