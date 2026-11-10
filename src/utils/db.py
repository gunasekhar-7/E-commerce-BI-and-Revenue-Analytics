"""Database helpers: engine factory, SQL file runner, run telemetry."""
from __future__ import annotations

import uuid
from pathlib import Path

from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine

from src.utils.config import get_settings
from src.utils.logging_config import get_logger

logger = get_logger(__name__)


def get_engine(echo: bool = False) -> Engine:
    return create_engine(get_settings().dsn, echo=echo, future=True)


def run_sql_file(engine: Engine, path: str | Path, run_id: uuid.UUID | None = None) -> None:
    """Execute a .sql file in a single transaction. Fails loudly on error.

    When ``run_id`` is given it is exposed to the script as the transaction-local
    setting ``app.run_id``, so SQL can attribute rejected rows and check results
    without string interpolation.
    """
    sql = Path(path).read_text(encoding="utf-8")
    logger.info("executing %s (%d chars)", Path(path).name, len(sql))
    with engine.begin() as conn:
        if run_id is not None:
            conn.execute(
                text("SELECT set_config('app.run_id', :rid, true)"),
                {"rid": str(run_id)},
            )
        conn.execute(text(sql))


def start_run(engine: Engine, stage: str, source_file: str | None = None) -> uuid.UUID:
    run_id = uuid.uuid4()
    with engine.begin() as conn:
        conn.execute(
            text(
                "INSERT INTO meta.pipeline_runs (run_id, stage, status, source_file) "
                "VALUES (:run_id, :stage, 'running', :source_file)"
            ),
            {"run_id": run_id, "stage": stage, "source_file": source_file},
        )
    return run_id


def finish_run(
    engine: Engine,
    run_id: uuid.UUID,
    status: str,
    rows_affected: int | None = None,
    message: str | None = None,
) -> None:
    with engine.begin() as conn:
        conn.execute(
            text(
                "UPDATE meta.pipeline_runs SET status = :status, finished_at = now(), "
                "rows_affected = :rows, message = :message WHERE run_id = :run_id"
            ),
            {
                "status": status,
                "rows": rows_affected,
                "message": message,
                "run_id": run_id,
            },
        )


def register_table(
    engine: Engine,
    schema: str,
    table: str,
    data_layer: str,
    provenance_tag: str,
    grain: str,
    source_file: str | None,
    built_by: str,
    note: str | None = None,
) -> None:
    with engine.begin() as conn:
        conn.execute(
            text(
                """
                INSERT INTO meta.table_catalogue
                    (schema_name, table_name, data_layer, provenance_tag,
                     grain_description, source_file, built_by, note)
                VALUES (:schema, :table, :layer, :prov, :grain, :src, :by, :note)
                ON CONFLICT (schema_name, table_name) DO UPDATE SET
                    data_layer = EXCLUDED.data_layer,
                    provenance_tag = EXCLUDED.provenance_tag,
                    grain_description = EXCLUDED.grain_description,
                    source_file = EXCLUDED.source_file,
                    built_by = EXCLUDED.built_by,
                    built_at = now(),
                    note = EXCLUDED.note
                """
            ),
            {
                "schema": schema,
                "table": table,
                "layer": data_layer,
                "prov": provenance_tag,
                "grain": grain,
                "src": source_file,
                "by": built_by,
                "note": note,
            },
        )
