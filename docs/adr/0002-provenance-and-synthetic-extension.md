# ADR-0002 — Data provenance tags and a badged synthetic extension layer

- **Status:** Accepted (Phase 1 decision DR-04, enforced from Phase 3)
- **Date:** 2026-11-09
- **Deciders:** Project author
- **Related:** `docs/00_project_charter.md` §3.1, `docs/02_kpi_dictionary.md` §1, `docs/04_data_requirements.md` §5

## Context

The brief requires profitability and discount analysis. The transactional dataset provides
neither:

- no product cost / COGS anywhere,
- no list price and no discount field,
- no tax, no refunds, no logistics cost.

Two failure modes are common in portfolio projects at this point:

1. **Silent fabrication** — invent a cost ratio, compute "gross margin", present it as a finding.
2. **Silent omission** — drop the pillars, and lose two of the five required analyses.

Both are unacceptable. The first produces a project that collapses under one interview question.
The second fails the brief.

## Decision

Introduce **four provenance tags** on every KPI and **three data layers**, with the synthetic
layer physically separated and structurally constrained.

**Tags** (defined in `docs/02_kpi_dictionary.md` §1):
`REAL` · `PROXY` · `MODELLED` · `BLOCKED`

**Layers:**
| Layer | Content | Schema |
|---|---|---|
| L1 real transactional | Olist | `raw` → `stg` → `warehouse` |
| L2 real behavioural | REES46 | `raw` → `stg` → `funnel` |
| L3 synthetic | `ext.product_cost`, `ext.discount_register` | `ext` |

**Constraints:**
1. Every `ext.*` table carries `is_synthetic BOOLEAN NOT NULL DEFAULT true` with
   `CHECK (is_synthetic)` — a synthetic row cannot exist unbadged.
2. Every `ext.*` row carries `assumption_source` and `assumption_version`.
3. Every KPI computed over `ext.*` is tagged `MODELLED` and displayed with the `[MODELLED]` badge
   in SQL output, on the dashboard canvas, and in every report sentence.
4. COGS is modelled as a **three-scenario band** (low / central / high), and margin is reported
   as a range with a sensitivity table — never as a single point estimate.
5. Reconnaissance of what the real data *can* support produces a **real proxy** where possible:
   `price_index` (price vs. the product's trailing 90-day median) stands in for promotional depth
   and is tagged `PROXY`, not `MODELLED`.
6. `meta.table_catalogue` records `data_layer` and `provenance_tag` for every table, so the
   provenance of any table is queryable rather than remembered.
7. Capabilities that remain impossible are tagged `BLOCKED` and documented (logistics cost,
   refunds, tax, CAC/ROAS) — never approximated.

## Consequences

**Positive**
- The project can deliver all five pillars without a single fabricated claim.
- The provenance system is queryable and auditable (`meta.table_catalogue`, badge grep).
- It converts the dataset's biggest weakness into a demonstrated strength: knowing exactly
  what your data can and cannot support is a senior-analyst trait.
- The three-scenario margin band is more defensible than any single invented number.

**Negative / costs**
- Extra columns and constraints on every synthetic table.
- Dashboard must explain the badge convention to a non-technical viewer.
- Some readers will find "range, not number" less satisfying — that is a correct trade.

**Neutral**
- Roughly 18% of KPIs (9/51) are `MODELLED`; this share is reported in the KPI dictionary so it
  cannot quietly grow.

## Alternatives considered

| Alternative | Why rejected |
|---|---|
| Invent a single cost ratio and report margin as fact | Fabrication; would misrepresent modelled output as observed |
| Omit profitability and discount pillars | Fails two of five explicit requirements |
| Use DataCo (has profit and discount fields) as the main dataset | Its provenance is a simulated supply-chain case study; presenting its profit as real business findings is the same failure by another route. Also has no event data |
| Present synthetic data without badges, flagged only in a README | Badge must be adjacent to the number, because that is where the reader looks |
| Derive COGS from price by assuming a fixed markup with no band | Hides the assumption's materiality; a band exposes it |

## Verification

- Phase 5: badge audit query — zero `mart` objects referencing `ext.*` without
  `provenance_tag = 'MODELLED'`.
- Phase 8: every modelled visual carries `[MODELLED]` in its title.
- Phase 9: executive report has separate "real findings" and "modelled scenarios" sections.
- Phase 10: grep for `[MODELLED]` coverage across SQL, dashboard guide and report.
