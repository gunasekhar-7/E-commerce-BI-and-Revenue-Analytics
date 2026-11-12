# Clean-clone reproduction log

**Gate:** charter §6 Phase 10 — "clean-clone reproduction succeeds"; success criterion §9 — "1
clean-clone reproduction completed and logged". Assumption A-41 moves to RESOLVED on this evidence.

Run on 2026-11-10 against commit `570899d` (`main`, 2 commits, 145 tracked files).

---

## 1. What was reproduced

A fresh clone into an empty directory, with its own virtualenv, its own database created empty in the
existing container, and data restored from the committed checksum manifest — then the full pipeline
and the full test suite.

| Artifact | Value |
|---|---|
| Clone | `git clone . .cleanclone/repo` → 145 files, 1 commit (`570899d`) |
| Environment | Python 3.11.7 venv; pandas 2.3.3, SQLAlchemy 2.1.8, psycopg 3.3.8 from `requirements.txt` |
| Database | `ecommerce_bi_clone`, created empty with `createdb` in the `ecommerce_bi_pg` container (PostgreSQL 16) |
| Data | 10 files copied from `data/raw`, **10/10 sha256 and byte counts matched `_manifest.json`** |
| Pipeline | `.venv/Scripts/python.exe -m src.pipeline.run_all` |
| Tests | `.venv/Scripts/python.exe -m pytest tests/ -q` |

The working copy's own data was verified against the same manifest before the run (10/10), so both
sides started from identical bytes.

---

## 2. Results

| Check | Result |
|---|---|
| Stages | **9/9 exit 0** — `init_db`, `load_raw`, `staging`, `warehouse`, `marts`, `customers`, `funnel`, `semantic`, `insights` |
| Stage time | 254.0 s total (init 2.7, load_raw 42.7, staging 77.8, warehouse 105.3, marts 6.3, customers 4.0, funnel 12.1, semantic 2.7, insights 0.4) |
| Tests | **65 passed, 0 failed** |
| Claims | **25/25 reproduced exactly**, 0 untraced numeric paragraphs, 5 findings |
| DQ assertions on the fresh build | 144 PASS, 1 FAIL — see §4 |
| Reports regenerated | `04_mart_validation.md` … `10_insight_validation.md` all rewritten by the clone, not copied |

The important result is not "it ran": it is that the clone reproduced the *numbers*. The claim gate
re-executed all 25 queries against a database built from scratch in a different virtualenv and got
the same values, which is what the traceability claim actually means.

---

## 3. Defect found by this gate

The first attempt failed at the customer stage:

```
psycopg.errors.UndefinedTable: relation "mart.funnel_summary" does not exist
```

`run_customers` ran `03_tests/1[7-9]_dq_*.sql`, which pulled in `19_dq_funnel_marts.sql` — a suite
asserting on `mart.funnel_*`, built by the *next* stage. On the development database the funnel had
already been built once, so the ordering error was invisible for four phases.

Fixed in commit `570899d` by narrowing the glob to `1[7-8]_dq_*.sql` (run_funnel already owns
`19_dq_*`). The defect is recorded rather than quietly patched because it is the clearest argument
for the gate existing: no amount of code reading had surfaced it.

---

## 4. Deviations and known caveats

- **Two invocations, not one.** The host caps a single command at 295 s, and the first uninterrupted
  run was cut off during the funnel stage. Stages are truncate-and-reload idempotent, so the run was
  resumed with `run_all --from funnel`; timings above are the sum of the per-stage times actually
  measured.
- **Stale locks after the interrupted run.** The killed process left idle connections holding locks,
  which blocked `TRUNCATE` on the funnel marts (the resumed run sat at 0% progress). Those backends
  were terminated, and the stage completed in 12.1 s. Not a code defect, but worth recording: an
  interrupted pipeline can leave the target schema locked.
- **One non-blocking DQ failure.** `DQ-pay-04` ("0 installments below 1") reports 2 violations in
  `stg.order_payments`. It is declared `severity = 'warning'`, so it does not gate the build, and it
  is a property of the source data rather than of the load. It is left visible in `qa.check_results`
  rather than suppressed.
- **What this does not prove.** The DAX half of the BI gate never ran (A-60: no Power BI Desktop
  here), so the reproduction covers SQL, marts, model documentation and reports — not a rendered
  dashboard. Path assumptions were exercised on Windows only; `bin/` equivalents are documented but
  untested here.
- **No CI.** This reproduction is manual and logged. A GitHub Action running `run_all` against a
  service Postgres is the obvious next step and is not built.

---

## 5. Commands, verbatim

```bash
git clone . .cleanclone/repo
python -m venv .cleanclone/repo/.venv
.cleanclone/repo/.venv/Scripts/python -m pip install -r .cleanclone/repo/requirements.txt
# restore data, then verify
python .cleanclone/verify_manifest.py .cleanclone/repo      # verified 10/10 files
docker exec ecommerce_bi_pg createdb -U bi_user ecommerce_bi_clone
cd .cleanclone/repo
POSTGRES_DB=ecommerce_bi_clone .venv/Scripts/python -m src.pipeline.run_all
POSTGRES_DB=ecommerce_bi_clone .venv/Scripts/python -m pytest tests/ -q
```

Reproducing this on another machine requires Docker Desktop, Python 3.11, and the data files
(re-download or restore, then verify against `_manifest.json`).

> **Amended after the security review.** `POSTGRES_PASSWORD` is now required (no default) and the
> container binds to `127.0.0.1` only, so a reproduction must set that variable in `.env` or the
> environment before starting. The commands above were run before that hardening; the pipeline
> itself is unchanged.

---

## 6. Post-review fresh-clone reproduction (2026-11-12, commit `e45a01f`)

Re-executed from a completely empty clone directory outside the repository, an empty PostgreSQL 16
database (`ecommerce_bi_clone`), and an empty `data/raw/` directory (live `download_data` fetch
over HTTPS instead of copying local CSVs).

| Check | Result |
|---|---|
| Clone & env | `git clone . <temp>/repo` at `e45a01f`, isolated Python 3.11.7 venv from `requirements.txt` |
| Data fetch | `.venv/Scripts/python -m src.ingest.download_data` — **10/10 files downloaded and verified** (SHA-256 + byte size + gzip EOF) |
| Pipeline | **9/9 stages exit 0** in a single invocation: `557.9s` (`init_db 2.0`, `load_raw 130.7`, `staging 157.9`, `warehouse 204.5`, `marts 31.6`, `customers 11.7`, `funnel 13.9`, `semantic 4.5`, `insights 1.2`) |
| Tests | **77 passed in 4.47s** (`pytest tests/ -v`) |
| Clean teardown | Temporary clone directory and `ecommerce_bi_clone` database dropped after verification |
