"""Bootstrap the database: schemas, governance tables, raw landing tables.

Usage:
    python -m src.pipeline.init_db
"""
from __future__ import annotations

from sqlalchemy import text

from src.utils.config import SQL_DIR
from src.utils.db import get_engine, run_sql_file
from src.utils.logging_config import get_logger

logger = get_logger(__name__)

DDL_FILES = [
    SQL_DIR / "00_ddl" / "01_create_schemas.sql",
    SQL_DIR / "00_ddl" / "02_create_meta_tables.sql",
    SQL_DIR / "01_raw" / "01_create_raw_tables.sql",
    SQL_DIR / "00_ddl" / "03_create_staging_tables.sql",
    SQL_DIR / "00_ddl" / "04_create_warehouse_tables.sql",
    SQL_DIR / "00_ddl" / "05_create_mart_tables.sql",
]


def main() -> int:
    engine = get_engine()
    try:
        with engine.connect() as conn:
            version = conn.execute(text("SHOW server_version")).scalar_one()
        logger.info("connected to PostgreSQL %s", version)

        for path in DDL_FILES:
            run_sql_file(engine, path)

        with engine.connect() as conn:
            schemas = conn.execute(
                text(
                    "SELECT schema_name FROM information_schema.schemata "
                    "WHERE schema_name IN ('raw','stg','warehouse','funnel','ext','mart','qa','meta') "
                    "ORDER BY schema_name"
                )
            ).scalars().all()
            tables = conn.execute(
                text(
                    "SELECT table_schema || '.' || table_name FROM information_schema.tables "
                    "WHERE table_schema IN ('raw','qa','meta') ORDER BY 1"
                )
            ).scalars().all()

        logger.info("schemas: %s", ", ".join(schemas))
        logger.info("tables: %d in raw/qa/meta", len(tables))
        for table in tables:
            logger.info("  %s", table)
        return 0
    finally:
        engine.dispose()


if __name__ == "__main__":
    raise SystemExit(main())
