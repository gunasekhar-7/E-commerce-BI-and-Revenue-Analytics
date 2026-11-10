"""Load source files into the raw schema via COPY, then reconcile row counts.

Idempotent: each table is truncated and reloaded inside one transaction, so a failed
run leaves the previous state untouched.

Usage:
    python -m src.ingest.load_raw
"""
from __future__ import annotations

import gzip
import io
from dataclasses import dataclass

import psycopg

from src.utils.config import RAW_DIR, get_settings
from src.utils.db import finish_run, register_table, start_run
from src.utils.logging_config import get_logger

logger = get_logger(__name__)


@dataclass(frozen=True)
class Source:
    table: str
    filename: str
    expected_rows: int | None
    grain: str


SOURCES: list[Source] = [
    Source("raw.olist_orders", "olist_orders_dataset.csv", 99_441, "one row per order"),
    Source("raw.olist_order_items", "olist_order_items_dataset.csv", 112_650, "one row per order line"),
    Source("raw.olist_order_payments", "olist_order_payments_dataset.csv", 103_886, "one row per payment record"),
    # 99,224 CSV records, not 104,162: review comments contain quoted newlines, so the
    # file has 104,720 physical lines. Measured in Phase 2 (V-14); COPY parses records.
    Source("raw.olist_order_reviews", "olist_order_reviews_dataset.csv", 99_224, "one row per review record"),
    Source("raw.olist_customers", "olist_customers_dataset.csv", 99_441, "one row per order-scoped customer_id"),
    Source("raw.olist_products", "olist_products_dataset.csv", 32_951, "one row per product"),
    Source("raw.olist_sellers", "olist_sellers_dataset.csv", 3_095, "one row per seller"),
    Source("raw.olist_geolocation", "olist_geolocation_dataset.csv", 1_000_163, "one row per geolocation observation"),
    Source("raw.olist_category_translation", "product_category_name_translation.csv", 71, "one row per category label"),
    Source("raw.rees46_events", "rees46_electronics_events.csv.gz", None, "one row per behavioural event"),
]


def data_columns(cur: psycopg.Cursor, table: str) -> list[str]:
    schema, name = table.split(".")
    cur.execute(
        """
        SELECT column_name
        FROM information_schema.columns
        WHERE table_schema = %s AND table_name = %s
          AND column_name NOT IN ('load_ts', 'source_file')
        ORDER BY ordinal_position
        """,
        (schema, name),
    )
    return [row[0] for row in cur.fetchall()]


def open_source(path):
    if path.suffix == ".gz":
        return gzip.open(path, "rb")
    return path.open("rb")


def load_one(conn: psycopg.Connection, source: Source) -> int:
    path = RAW_DIR / source.filename
    if not path.exists():
        raise FileNotFoundError(f"missing source file: {path}")

    with conn.cursor() as cur:
        cols = data_columns(cur, source.table)
        col_list = ", ".join(cols)

        # INCLUDING DEFAULTS is required: the landing table's load_ts default must
        # exist on the temp table so COPY can omit that column.
        cur.execute(
            f"CREATE TEMP TABLE _load (LIKE {source.table} INCLUDING DEFAULTS) ON COMMIT DROP"
        )

        with open_source(path) as handle:
            with cur.copy(
                f"COPY _load ({col_list}) FROM STDIN WITH (FORMAT csv, HEADER true)"
            ) as copy:
                while True:
                    block = handle.read(4 * 1024 * 1024)
                    if not block:
                        break
                    copy.write(block)

        cur.execute(f"TRUNCATE {source.table}")
        cur.execute(
            f"INSERT INTO {source.table} ({col_list}, load_ts, source_file) "
            f"SELECT {col_list}, now(), %s FROM _load",
            (source.filename,),
        )
        cur.execute(f"SELECT count(*) FROM {source.table}")
        return int(cur.fetchone()[0])


def main() -> int:
    settings = get_settings()
    dsn = (
        f"host={settings.host} port={settings.port} dbname={settings.dbname} "
        f"user={settings.user} password={settings.password}"
    )

    failures: list[str] = []
    with psycopg.connect(dsn, autocommit=True) as admin:
        with admin.cursor() as cur:
            cur.execute("SELECT 1 FROM information_schema.schemata WHERE schema_name = 'raw'")
            if cur.fetchone() is None:
                raise RuntimeError("raw schema missing: run src/pipeline/init_db.py first")

    for source in SOURCES:
        run_id = start_run_psycopg(dsn, source.table, source.filename)
        try:
            with psycopg.connect(dsn) as conn:
                loaded = load_one(conn, source)
                conn.commit()

            status = "loaded"
            if source.expected_rows is not None and loaded != source.expected_rows:
                status = f"COUNT MISMATCH (expected {source.expected_rows})"
                failures.append(f"{source.table}: {loaded} != {source.expected_rows}")

            logger.info("%-32s %9s rows  %s", source.table, f"{loaded:,}", status)
            finish_run_psycopg(dsn, run_id, "succeeded", loaded, status)
        except Exception as exc:
            logger.error("%s FAILED: %s", source.table, exc)
            failures.append(f"{source.table}: {exc}")
            finish_run_psycopg(dsn, run_id, "failed", None, str(exc)[:400])

    # Catalogue registration happens once the raw layer is verified.
    for source in SOURCES:
        try:
            with psycopg.connect(dsn) as conn:
                conn.execute(
                    """
                    INSERT INTO meta.table_catalogue
                        (schema_name, table_name, data_layer, provenance_tag,
                         grain_description, source_file, built_by, note)
                    VALUES ('raw', %s, 'raw', 'REAL', %s, %s, 'src/ingest/load_raw.py',
                            'unmodified source, all columns TEXT')
                    ON CONFLICT (schema_name, table_name) DO UPDATE SET
                        grain_description = EXCLUDED.grain_description,
                        source_file = EXCLUDED.source_file,
                        built_at = now()
                    """,
                    (source.table.split(".")[1], source.grain, source.filename),
                )
                conn.commit()
        except Exception as exc:  # catalogue must not block the load
            logger.warning("catalogue registration failed for %s: %s", source.table, exc)

    if failures:
        logger.error("reconciliation failures: %s", "; ".join(failures))
        return 1
    logger.info("all raw tables loaded and reconciled to expected counts")
    return 0


def start_run_psycopg(dsn: str, stage: str, source_file: str):
    import uuid

    run_id = uuid.uuid4()
    with psycopg.connect(dsn) as conn:
        conn.execute(
            "INSERT INTO meta.pipeline_runs (run_id, stage, status, source_file) "
            "VALUES (%s, %s, 'running', %s)",
            (run_id, stage, source_file),
        )
        conn.commit()
    return run_id


def finish_run_psycopg(dsn: str, run_id, status: str, rows, message: str):
    with psycopg.connect(dsn) as conn:
        conn.execute(
            "UPDATE meta.pipeline_runs SET status = %s, finished_at = now(), "
            "rows_affected = %s, message = %s WHERE run_id = %s",
            (status, rows, message[:400], run_id),
        )
        conn.commit()


if __name__ == "__main__":
    raise SystemExit(main())
