# Self review — what holds up, what does not

**Purpose:** an honest audit of this project against its own charter, written before anyone else
sees it. Where something is unverified it says so; where a defect was found, it names the defect
rather than the fix.

---

## 1. Charter §9 success criteria, audited

| Criterion | Required | Actual | Status |
|---|---|---|---|
| Star schemas | 2 | 2 (`warehouse`, `funnel`), separate date dimensions, never joined | met |
| Fact grain proven by test | 3 declarations | order line, order, session, event — each has a uniqueness gate | met |
| Automated DQ assertions | ≥30 | 566 rows in `qa.check_results` across all runs; 554 pass | met |
| Analytical SQL with business header | ≥18 files | 33 files carry a `-- Business:` header (81 SQL files total) | met |
| Mart totals reconciled to stg | 100%, exact | 16/16 at zero variance, max \|variance\| 0.0000 | met |
| Dashboard pages | 6 | 6, documented in `docs/14_dashboard_guide.md` | met (documented, not rendered) |
| Governed DAX measures | ~30 | 47 measures, 33 tables, 11 relationships | met |
| DAX-to-SQL reconciliations | ≥12 at zero variance | 16 at zero variance | met (SQL side executed; DAX side not executed — A-60) |
| Executive report | 1 page, ≤5 findings, 3 recommendations | 5 findings, 3 recommendations, 25 claims | met |
| Clean-clone reproduction | 1, logged | see `reports/11_clean_clone_log.md` | met |
| Unbadged modelled claims | 0 | 0; `is_synthetic` constraint + badge audit | met |
| Causal claims about discounts | 0 | 0; `docs/11_causality_statement.md` | met |

**Where the table overstates things:** "6 dashboard pages" and "47 DAX measures" are documented
artefacts, not a rendered report. There is no `.pbix` in this repository, because Power BI Desktop
is not installed on the machine that built it. A reviewer should read the model documentation as a
design, not as a screenshot of a working dashboard.

---

## 2. Defects I found in my own work

Recorded because they are the most honest evidence of process in the project.

**The leak measure that was 4× the governed figure (Phase 8).** A revenue-leak calculation reported
2.62%; the governed definition said 0.65%. Cause: I counted "not delivered" orders instead of the
`status_group = 'lost'` set, which folds in unavailable and cancelled after approval. The
reconciliation caught it because the two numbers had to agree and did not.

**The six-cent COGS gap (Phase 8).** Profit reconciliation differed from the mart by 0.06. Cause:
the mart rounded margin per row while the check rounded the total. Fixed by rounding inside the
aggregate, not by widening the tolerance — the whole point of "zero variance" is that it stays zero.

**The stage that depended on a table another stage had not built yet (Phase 10).** The clean clone
failed at the customer stage with `relation "mart.funnel_summary" does not exist`: `run_customers`
globbed the funnel DQ suite, which asserts on marts the *next* stage creates. It worked for four
phases only because the development database had once been built in a different order. Fixed by
narrowing the glob; recorded in `reports/11_clean_clone_log.md`.

**The traceability checker that flagged its own formatting (Phase 9).** The first run of the
claim gate reported 10 untraced lines. Nine were artefacts of checking line-by-line when markdown
wraps sentences, so the `[C-xx]` marker sat on the next line. I fixed the checker to evaluate
paragraphs and to ignore identifiers (`KPI-P-06` is a name, not a quantity), then kept a self-test
that proves the checker still rejects a genuinely untraced figure. One real header was untraced and
was rewritten.

**The reviews row count (Phase 2).** `wc -l` said 104,720; the file holds 99,224 records. Quoted
newlines inside review comments. My expectation was wrong, not the file — which is why every later
count came from `COPY`/pandas rather than line counting.

**The REES46 period (Phase 2).** The dataset page describes a different snapshot than the file
actually contains. The file's own timestamps (2020-09-24 → 2021-02-28) govern every funnel chart.
Trusting the description would have mislabelled five months of behaviour.

---

## 3. What this project does not demonstrate

- **No dashboard execution.** Model and measures are designed and reconciled on the SQL side; the
  DAX has never been executed. Stated as A-60, not buried.
- **No CI.** `run_all` and `pytest` run on one laptop. A GitHub Action against a service Postgres
  would be the next step and is not built.
- **No incremental loading.** Loads are full-refresh; the upsert shape is designed and documented,
  never claimed as implemented (DR-10).
- **No cost, checkout or removal data.** Two KPIs are blocked and one whole analysis (checkout
  stage, cart abandonment) is impossible. `reports/09_data_limitations.md` lists what each feed
  would unlock.
- **No statistical inference.** No confidence intervals, no significance tests, no experiment
  design. The project is descriptive BI; where it borders on inference (discounts), it declines to
  claim (`docs/11_causality_statement.md`).
- **The funnel date dimension in the charter diagram was never built.** `funnel` ships
  `dim_product`, `fact_funnel_sessions` and `fact_funnel_events`, and date-keys to the shared
  `warehouse.dim_date`. Sharing one calendar across two stars is a conformed dimension, not a
  metric join, so the invariant holds — but the diagram promised a table that does not exist.
  Recorded in the ADR-0001 addendum rather than quietly deleted from the charter, which is
  frozen.
- **A standing `warning`-severity DQ failure remains in `qa.check_results`.** `DQ-pay-04` reports
  two payment rows with `payment_installments < 1` in the source data. It is declared a warning, not
  a blocker, so the build proceeds; older FAIL rows from runs that predate fixes sit beside it. I
  left them in rather than deleting history, because a governance table that can be quietly pruned
  is not a governance table.

---

## 4. What I would do differently

1. **Build the reconciliation before the mart.** Both real defects surfaced only when two
   independent paths had to agree. Writing the check first would have found them a phase earlier.
2. **Make every report number a claim from the start.** Traceability retrofitted in Phase 9 caught
   three sentences that were true but unattributable. Phase 5 output would have been cleaner if the
   register had existed then.
3. **Pin the environment earlier.** `requirements.txt` was version-ranged from Phase 1, but the
   reproduction test only happened now; a clean clone in Phase 3 would have caught any
   path-assumption earlier.
4. **Separate "documented" from "built" in the doc map.** The charter's status column blurred the
   two for a while (`10_data_dictionary.md` sat pending while a dictionary was implicitly assumed).

---

## 5. Judgement calls I would defend in a review

- **Blocking two KPIs instead of proxying them.** A checkout proxy exists and could have produced a
  number. A number nobody can defend is worse than an empty cell.
- **A category-invariant margin band.** A per-category cost model would have looked more
  sophisticated and would have been fiction dressed as analysis.
- **Keeping the 12 historical FAIL rows.** Deleting them would have made the table look perfect and
  made the project less honest.
- **Two stars over one wide table.** More work, no visual payoff, and the only defensible structure
  given that the two datasets share no key.
