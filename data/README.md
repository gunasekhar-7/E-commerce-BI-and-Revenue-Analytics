# Data — sources, licences, integrity

No data files are committed to Git. This directory documents what to fetch, from where, how it is
verified, and what it actually contains. A clean-clone reproduction can either re-download (below)
or restore the files next to this README and verify them against `_manifest.json`
(`sha256` per file) — the log of that procedure is `reports/11_clean_clone_log.md`. Checksums and byte counts live in `data/raw/_manifest.json`,
which **is** committed.

---

## 1. What is downloaded

| File | Source | Rows (measured) | Bytes | Licence |
|---|---|---|---|---|
| `olist_orders_dataset.csv` | Olist via HuggingFace mirror | 99,441 | 17,654,914 | CC BY-NC-SA 4.0 |
| `olist_order_items_dataset.csv` | " | 112,650 | 15,438,671 | " |
| `olist_order_payments_dataset.csv` | " | 103,886 | 5,777,138 | " |
| `olist_order_reviews_dataset.csv` | " | **99,224** | 14,451,670 | " |
| `olist_customers_dataset.csv` | " | 99,441 | 9,033,957 | " |
| `olist_products_dataset.csv` | " | 32,951 | 2,379,446 | " |
| `olist_sellers_dataset.csv` | " | 3,095 | 174,703 | " |
| `olist_geolocation_dataset.csv` | " | 1,000,163 | 61,273,883 | " |
| `product_category_name_translation.csv` | " | 71 | 2,613 | " |
| `rees46_electronics_events.csv.gz` | data.rees46.com (Open CDP) | 885,129 | 21,350,374 | CC BY 4.0 |

**Attribution (required by both licences):**
- Olist. *Brazilian E-Commerce Public Dataset by Olist.* Kaggle.
  https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce
- Michael Kechinov / REES46. *eCommerce events history in electronics store* (Open CDP).
  https://data.rees46.com/ · https://www.kaggle.com/datasets/mkechinov/ecommerce-events-history-in-electronics-store

The Olist licence is **non-commercial, share-alike**. This project uses it for non-commercial
analysis and portfolio demonstration only. Do not redistribute the CSVs.

---

## 2. How to fetch

```bash
python -m venv .venv
.venv/Scripts/python -m pip install -r requirements.txt   # Windows; use bin/ on Unix
.venv/Scripts/python -m src.ingest.download_data
```

The downloader:

- streams each file to a `.part` file and renames only when complete;
- records `bytes`, `sha256`, `url`, `source` and `downloaded_at` in `_manifest.json`;
- skips a file only when its size **and** digest match the manifest;
- resumes from the current offset with `Range` requests (`--only <name>` targets one file);
- verifies gzip streams read clean to EOF before accepting them.

`--force` re-downloads everything. Partial downloads are safe to interrupt and re-run.

### Why a mirror for Olist?

The official Olist source is Kaggle, which requires API credentials. This environment had none, so
the nine files were fetched from a HuggingFace mirror of the same dataset and then **verified
empirically**: every table reconciles to the documented record counts (except reviews, explained
below), every key is unique, every foreign key resolves, and the date range matches the published
period. Verification, not trust, is the basis for using it.

To switch to the official source, set `KAGGLE_USERNAME` / `KAGGLE_KEY` in `.env` and download from
`kaggle datasets download -d olistbr/brazilian-ecommerce`; the manifest makes the provenance
difference explicit.

---

## 3. Two traps in this data

**Reviews: 104,720 lines, 99,224 records.** Review comments contain quoted newlines, so `wc -l`
overcounts. Any row count taken from line counting is wrong; `COPY ... CSV` and a CSV parser both
return 99,224. This was the only "count mismatch" in Phase 2 and it was my expectation that was
wrong, not the file.

**REES46 period: Sep 2020 – Feb 2021, not Oct 2019 – Feb 2020.** The REES46 page describes a
multi-category dataset from a different snapshot. The file's own timestamps run
2020-09-24 11:57 → 2021-02-28 23:59 UTC, and that is what every funnel chart must state.

---

## 4. What the data cannot do

Recorded here so it cannot be discovered late:

| Missing | Blocks |
|---|---|
| Product cost / COGS | Real gross margin (modelled instead, badged) |
| List price / recorded discount | Direct discount measurement (price-index proxy + labelled register instead) |
| Customer signup date | True acquisition cohorts (first-purchase proxy) |
| Pre-purchase events in Olist | Any funnel on the transactional data (separate REES46 schema) |
| Checkout event, `remove_from_cart` events | Checkout stage, cart-removal analysis (both `BLOCKED`) |
| Order-line quantity | True unit economics (one line = one unit, documented) |
| Refunds / returns, tax, logistics cost | Net-of-returns revenue, net profit, contribution margin |
| Marketing spend, channel, campaign | CAC, ROAS, attribution |

Full detail: `docs/04_data_requirements.md` §5 and `docs/06_feasibility_lock.md` §5.

---

## 5. Directory layout

```
data/
├── raw/            # downloaded files (gitignored) + _manifest.json (committed)
├── interim/        # scratch output (gitignored)
└── processed/      # exports for BI if needed (gitignored)
```

Regenerate everything downstream from `raw/` with `python -m src.pipeline.run_all`, documented in
the root `README.md` — no manual edits are ever made to files in this directory.
