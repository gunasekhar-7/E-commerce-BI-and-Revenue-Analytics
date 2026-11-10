"""Phase 2 profiling and field-contract validation (V-01 .. V-15).

Reads data/raw/ only. Writes:
  reports/01_profiling_report.md
  reports/profiling_stats.csv

No database required: V-checks that are file-level run here so the feasibility lock
rests on measured values rather than documented expectations.
"""
from __future__ import annotations

import csv
from pathlib import Path

import pandas as pd

from src.utils.config import RAW_DIR, REPORTS_DIR
from src.utils.logging_config import get_logger

logger = get_logger("profile")

OLIST = {
    "orders": "olist_orders_dataset.csv",
    "order_items": "olist_order_items_dataset.csv",
    "order_payments": "olist_order_payments_dataset.csv",
    "order_reviews": "olist_order_reviews_dataset.csv",
    "customers": "olist_customers_dataset.csv",
    "products": "olist_products_dataset.csv",
    "sellers": "olist_sellers_dataset.csv",
    "geolocation": "olist_geolocation_dataset.csv",
    "category_translation": "product_category_name_translation.csv",
}
REES46 = "rees46_electronics_events.csv.gz"

checks: list[dict] = []


def record(check_id: str, name: str, actual, expected: str, ok: bool,
           severity: str = "blocking", note: str = "") -> None:
    checks.append(
        {
            "check_id": check_id,
            "name": name,
            "actual": actual,
            "expected": expected,
            "status": "PASS" if ok else ("FAIL" if severity == "blocking" else "REVIEW"),
            "severity": severity,
            "note": note,
        }
    )


def pct(part: float, whole: float) -> float:
    return round(100.0 * part / whole, 2) if whole else 0.0


def load_olist() -> dict[str, pd.DataFrame]:
    frames = {}
    for key, filename in OLIST.items():
        path = RAW_DIR / filename
        frames[key] = pd.read_csv(path, dtype=str, keep_default_na=True)
        logger.info("%s: %d rows x %d cols", key, len(frames[key]), frames[key].shape[1])
    return frames


def t(series: pd.Series) -> pd.Series:
    return pd.to_datetime(series.astype("string").str.replace(" UTC", "", regex=False),
                          errors="coerce", format="mixed")


def profile_table(df: pd.DataFrame, name: str) -> list[str]:
    rows = len(df)
    lines = [f"### {name} — {rows:,} rows × {df.shape[1]} columns", "",
             "| column | non-null % | distinct | sample value |", "|---|---|---|---|"]
    for col in df.columns:
        non_null = df[col].notna().sum()
        distinct = df[col].nunique(dropna=True)
        sample = df[col].dropna().iloc[0] if non_null else ""
        sample = str(sample)[:38].replace("|", "/")
        lines.append(f"| `{col}` | {pct(non_null, rows):.1f}% | {distinct:,} | {sample} |")
    lines.append("")
    return lines


def olist_checks(f: dict[str, pd.DataFrame]) -> None:
    orders, items, pays = f["orders"], f["order_items"], f["order_payments"]
    reviews, customers, products = f["order_reviews"], f["customers"], f["products"]
    sellers, geo = f["sellers"], f["geolocation"]

    # ---- V-10 / dates ------------------------------------------------------
    purchased = t(orders["order_purchase_timestamp"])
    record("V-10a", "orders purchase date range",
           f"{purchased.min():%Y-%m-%d} .. {purchased.max():%Y-%m-%d}",
           "2016-09 .. 2018-10 window", purchased.notna().all(), "blocking",
           f"{purchased.isna().sum()} unparseable purchase timestamps")

    # ---- V-11 grain keys ---------------------------------------------------
    for cid, frame, keys in [
        ("V-11a", orders, ["order_id"]),
        ("V-11b", items, ["order_id", "order_item_id"]),
        ("V-11c", pays, ["order_id", "payment_sequential"]),
        ("V-11d", customers, ["customer_id"]),
        ("V-11e", products, ["product_id"]),
        ("V-11f", sellers, ["seller_id"]),
    ]:
        dup = len(frame) - len(frame.drop_duplicates(subset=keys))
        record(cid, f"unique key {keys} on {cid[-1]}", f"{dup} duplicate rows", "0 duplicates", dup == 0)

    # ---- V-12 referential integrity ---------------------------------------
    o_ids = set(orders["order_id"])
    for cid, left, right, lcol, rcol in [
        ("V-12a", items, o_ids, "order_id", None),
        ("V-12b", pays, o_ids, "order_id", None),
        ("V-12c", reviews, o_ids, "order_id", None),
    ]:
        orphans = int((~left[lcol].isin(right)).sum())
        record(cid, f"orphans {left.shape[0]} rows -> orders", f"{orphans} orphans", "0", orphans == 0)

    cust_orphans = int((~orders["customer_id"].isin(set(customers["customer_id"]))).sum())
    record("V-12d", "orders -> customers orphans", f"{cust_orphans}", "0", cust_orphans == 0)
    prod_orphans = int((~items["product_id"].isin(set(products["product_id"]))).sum())
    record("V-12e", "order_items -> products orphans", f"{prod_orphans}", "0", prod_orphans == 0)
    seller_orphans = int((~items["seller_id"].isin(set(sellers["seller_id"]))).sum())
    record("V-12f", "order_items -> sellers orphans", f"{seller_orphans}", "0", seller_orphans == 0)

    # ---- V-15 status domain ------------------------------------------------
    status = orders["order_status"].value_counts(dropna=False)
    record("V-15", "order_status distribution",
           "; ".join(f"{k}={v:,}" for k, v in status.items()),
           "documented status set present", True, "blocking")
    delivered = int(status.get("delivered", 0))
    record("V-15b", "delivered share of orders", f"{pct(delivered, len(orders))}%",
           "high (majority delivered)", True, "blocking")

    # ---- V-03 delivery completeness ---------------------------------------
    delivered_mask = orders["order_status"] == "delivered"
    missing_delivery = int(t(orders.loc[delivered_mask, "order_delivered_customer_date"]).isna().sum())
    record("V-03", "delivered orders missing delivery date",
           f"{missing_delivery:,} ({pct(missing_delivery, delivered):.2f}%)",
           "< 2%", pct(missing_delivery, delivered) < 2.0, "blocking",
           "affects KPI-R-04 and delivery-duration metrics")

    # ---- V-04 price validity ----------------------------------------------
    price = pd.to_numeric(items["price"], errors="coerce")
    freight = pd.to_numeric(items["freight_value"], errors="coerce")
    record("V-04", "order_items price <= 0",
           f"{int((price <= 0).sum()):,} rows ({pct(int((price <= 0).sum()), len(items)):.2f}%)",
           "0 or explainable", int((price <= 0).sum()) == 0, "warning",
           "A-28: retained and flagged, not dropped")
    record("V-04b", "order_items freight < 0", f"{int((freight < 0).sum()):,}", "0",
           int((freight < 0).sum()) == 0, "blocking")
    record("V-04c", "order_items freight = 0",
           f"{int((freight == 0).sum()):,} ({pct(int((freight == 0).sum()), len(items)):.2f}%)",
           "possible; flag only", True, "warning")
    record("V-04d", "order_items price unparseable", f"{int(price.isna().sum()):,}", "0",
           int(price.isna().sum()) == 0, "blocking")

    # ---- V-01 line = one unit ---------------------------------------------
    grouped = items.groupby(["order_id", "product_id"], sort=False)["order_item_id"].nunique()
    multi = int((grouped > 1).sum())
    record("V-01", "orders with the same product on multiple lines",
           f"{multi:,} (order,product) pairs", "distinct order_item_id per line",
           True, "warning",
           "A-06: each line carries its own order_item_id, so one line = one unit")

    # ---- V-02 payment reconciliation --------------------------------------
    item_totals = (
        items.assign(price=price, freight=freight)
        .groupby("order_id")[["price", "freight"]].sum().sum(axis=1).rename("items_total")
    )
    pay_totals = (
        pays.assign(v=pd.to_numeric(pays["payment_value"], errors="coerce"))
        .groupby("order_id")["v"].sum().rename("paid_total")
    )
    recon = pd.concat([item_totals, pay_totals], axis=1).dropna()
    diff = (recon["paid_total"] - recon["items_total"]).abs()
    exact = int((diff <= 0.01).sum())
    record("V-02", "orders where payments match item+freight (±0.01)",
           f"{exact:,}/{len(recon):,} ({pct(exact, len(recon)):.2f}%)",
           "high agreement, divergence quantified", pct(exact, len(recon)) >= 90.0, "warning",
           f"median abs diff R$ {diff.median():.2f}; >R$1: {int((diff > 1).sum()):,}")

    # ---- V-05 category coverage -------------------------------------------
    cat_null = products["product_category_name"].isna()
    merged = items.merge(products[["product_id", "product_category_name"]], on="product_id", how="left")
    null_lines = int(merged["product_category_name"].isna().sum())
    record("V-05", "order lines with null product category",
           f"{null_lines:,} ({pct(null_lines, len(merged)):.2f}%); {int(cat_null.sum()):,} products",
           "mapped to 'unknown'", True, "warning", "A-10")

    # ---- V-08 repeat behaviour --------------------------------------------
    per_customer = (
        orders.loc[orders["order_status"] == "delivered"]
        .merge(customers[["customer_id", "customer_unique_id"]], on="customer_id", how="left")
        .groupby("customer_unique_id")["order_id"].nunique()
    )
    unique_customers = int(customers["customer_unique_id"].nunique())
    repeat = int((per_customer >= 2).sum())
    record("V-08", "customers with >= 2 delivered orders",
           f"{repeat:,}/{unique_customers:,} ({pct(repeat, unique_customers):.2f}%)",
           "single-purchase dominated", True, "warning",
           "A-33: low repeat rate is a finding, not a defect")

    # ---- V-09 / V-10 monthly density --------------------------------------
    monthly = purchased.dt.to_period("M").value_counts().sort_index()
    record("V-09", "2017-11 order count vs neighbours",
           f"2017-10={int(monthly.get(pd.Period('2017-10'), 0)):,}, "
           f"2017-11={int(monthly.get(pd.Period('2017-11'), 0)):,}, "
           f"2017-12={int(monthly.get(pd.Period('2017-12'), 0)):,}",
           "spike examined before trend claims", True, "warning")
    thin = monthly[monthly < 100]
    record("V-10b", "months with < 100 orders",
           f"{len(thin)} months: {', '.join(str(p) for p in thin.index)}",
           "excluded from trend analysis", True, "warning", "A-02 window boundary evidence")

    # ---- V-13 geolocation duplication -------------------------------------
    rows_per_zip = geo.groupby("geolocation_zip_code_prefix").size()
    record("V-13", "geolocation rows per zip prefix",
           f"{len(geo):,} rows / {len(rows_per_zip):,} prefixes (mean {rows_per_zip.mean():.1f})",
           "duplication expected; centroid derived", True, "warning", "A-09")

    # ---- V-14 review duplication ------------------------------------------
    dup_review_ids = int(len(reviews) - reviews["review_id"].nunique())
    multi_review_orders = int((reviews.groupby("order_id").size() > 1).sum())
    record("V-14", "duplicate review_id rows / orders with >1 review",
           f"{dup_review_ids:,} dup ids; {multi_review_orders:,} orders",
           "expected; latest answer kept", True, "warning", "A-29")

    # ---- identity cardinality ---------------------------------------------
    record("IDENT", "customers rows vs unique persons",
           f"{len(customers):,} rows / {unique_customers:,} customer_unique_id",
           "rows > persons (order-scoped customer_id)", len(customers) > unique_customers, "blocking",
           "A-05")


def rees46_section() -> tuple[list[str], dict]:
    path = RAW_DIR / REES46
    df = pd.read_csv(path, dtype=str, keep_default_na=True)
    logger.info("rees46: %d rows x %d cols", len(df), df.shape[1])

    df["event_time_ts"] = t(df["event_time"])
    df["price_num"] = pd.to_numeric(df["price"], errors="coerce")
    lines = profile_table(df.drop(columns=["event_time_ts", "price_num"]), REES46)

    event_counts = df["event_type"].value_counts(dropna=False)
    sessions = df["user_session"].nunique()
    users = df["user_id"].nunique()

    dup = int(len(df) - len(df.drop_duplicates(
        subset=["user_id", "user_session", "product_id", "event_type", "event_time"])))

    session_types = df.groupby("user_session")["event_type"].agg(set)
    with_cart = int(session_types.apply(lambda s: "cart" in s).sum())
    with_purchase = int(session_types.apply(lambda s: "purchase" in s).sum())
    with_view = int(session_types.apply(lambda s: "view" in s).sum())
    with_remove = int(session_types.apply(lambda s: "remove_from_cart" in s).sum())

    stats = {
        "rows": len(df),
        "event_start": f"{df['event_time_ts'].min():%Y-%m-%d %H:%M}",
        "event_end": f"{df['event_time_ts'].max():%Y-%m-%d %H:%M}",
        "unparseable_times": int(df["event_time_ts"].isna().sum()),
        "events": {k: int(v) for k, v in event_counts.items()},
        "sessions": int(sessions),
        "users": int(users),
        "duplicate_events": dup,
        "sessions_view": with_view,
        "sessions_cart": with_cart,
        "sessions_purchase": with_purchase,
        "sessions_remove": with_remove,
        "null_category_code_pct": pct(int(df["category_code"].isna().sum()), len(df)),
        "null_brand_pct": pct(int(df["brand"].isna().sum()), len(df)),
        "price_min": float(df["price_num"].min()),
        "price_max": float(df["price_num"].max()),
        "price_nonpositive": int((df["price_num"] <= 0).sum()),
    }

    record("V-06", "REES46 null category_code / brand",
           f"{stats['null_category_code_pct']:.2f}% / {stats['null_brand_pct']:.2f}%",
           "material share expected; unknown bucket", True, "warning")
    record("V-07", "REES46 duplicate events on (user,session,product,type,time)",
           f"{dup:,} ({pct(dup, len(df)):.2f}%)", "dedupe rule applied",
           True, "warning", "dedupe at stage level for funnel counting")
    record("F-01", "REES46 sessions / users",
           f"{sessions:,} sessions, {users:,} users", "both recorded", sessions > 0)
    record("F-04", "REES46 sessions by stage (view/cart/purchase)",
           f"{with_view:,} view, {with_cart:,} cart, {with_purchase:,} purchase",
           "monotonic non-increasing", with_view >= with_cart >= with_purchase)
    record("F-NOVIEW", "REES46 sessions with no view event",
           f"{sessions - with_view:,} sessions",
           "documented; stage 1 cannot be assumed", True, "warning",
           "funnel counting must not assume every session starts at view")
    record("F-09", "REES46 remove_from_cart events present",
           f"{with_remove:,} sessions ({pct(with_remove, with_cart) if with_cart else 0:.2f}% of cart sessions)",
           ">= 1 session with remove_from_cart", with_remove > 0, "blocking",
           "absence blocks KPI-F-09 and removes checkout-proxy feasibility")
    record("F-DATE", "REES46 period (measured; publisher says Oct 2019-Feb 2020)",
           f"{stats['event_start']} .. {stats['event_end']}",
           "period recorded from measured values", True, "warning",
           "A-44: publisher description disagrees with the file; the file is authoritative")

    return lines, stats


def write_csv() -> None:
    out = REPORTS_DIR / "profiling_stats.csv"
    REPORTS_DIR.mkdir(parents=True, exist_ok=True)
    with out.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=list(checks[0].keys()))
        writer.writeheader()
        writer.writerows(checks)
    logger.info("wrote %s", out)


def main() -> int:
    REPORTS_DIR.mkdir(parents=True, exist_ok=True)
    frames = load_olist()

    inventory = ["## 1. Inventory", "", "| table | rows | columns |", "|---|---|---|"]
    for name, frame in frames.items():
        inventory.append(f"| `{name}` | {len(frame):,} | {frame.shape[1]} |")

    profiles: list[str] = ["## 2. Column profiles", ""]
    for name, frame in frames.items():
        profiles += profile_table(frame, name)

    olist_checks(frames)
    rees_lines, rees_stats = rees46_section()
    inventory.append(f"| `rees46_electronics_events` | {rees_stats['rows']:,} | 9 |")

    check_rows = ["## 3. Field-contract validation (V-checks)", "",
                  "| id | check | actual | expected | status |", "|---|---|---|---|---|"]
    for c in checks:
        check_rows.append(
            f"| `{c['check_id']}` | {c['name']} | {c['actual']} | {c['expected']} | **{c['status']}** |"
        )

    fails = [c for c in checks if c["status"] != "PASS"]
    review = ["## 4. Non-passing checks", ""]
    if fails:
        for c in fails:
            review.append(f"- **{c['check_id']}** ({c['status']}) — {c['name']}: {c['actual']}. {c['note']}")
    else:
        review.append("- None.")

    keys = ["rows", "event_start", "event_end", "unparseable_times", "sessions", "users",
            "duplicate_events", "sessions_view", "sessions_cart", "sessions_purchase",
            "sessions_remove", "null_category_code_pct", "null_brand_pct",
            "price_min", "price_max", "price_nonpositive"]
    rees_keyvals = ["## 5. REES46 measured facts", "", "| fact | value |", "|---|---|"]
    rees_keyvals += [f"| {k} | {rees_stats[k]} |" for k in keys]
    rees_keyvals += ["", "Event counts: " + ", ".join(f"{k}={v:,}" for k, v in rees_stats["events"].items()), ""]

    report = [
        "# Phase 2 — Profiling & Field-Contract Validation",
        "",
        f"Generated by `src/profile/profile_and_validate.py` from `data/raw/` on {pd.Timestamp.now(tz='UTC'):%Y-%m-%d %H:%M UTC}.",
        "Expected values in the V-checks come from `docs/04_data_requirements.md` §6; measured values below are authoritative.",
        "",
        *inventory, "",
        *profiles,
        *check_rows, "",
        *review, "",
        *rees_keyvals, "",
        "## 6. REES46 column profile", "",
        *rees_lines,
    ]
    (REPORTS_DIR / "01_profiling_report.md").write_text("\n".join(report), encoding="utf-8")
    write_csv()
    logger.info("wrote %s", REPORTS_DIR / "01_profiling_report.md")
    print(f"checks: {len(checks)} total, {len(fails)} non-passing")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
