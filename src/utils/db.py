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


def table_counts(engine: Engine, tables: list[str], schema: str | None = None) -> dict[str, int]:
    """Return exact row counts for ``tables`` (optionally qualified with ``schema``)."""
    with engine.connect() as conn:
        return {
            t: conn.execute(
                text(f"SELECT count(*) FROM {f'{schema}.{t}' if schema else t}")
            ).scalar_one()
            for t in tables
        }


def load_checks(engine: Engine, run_id: uuid.UUID) -> list[dict]:
    with engine.connect() as conn:
        rows = conn.execute(
            text(
                "SELECT check_id, table_name, rule_type, severity, expected, actual, status "
                "FROM qa.check_results WHERE run_id = :run_id ORDER BY check_id"
            ),
            {"run_id": run_id},
        ).mappings().all()
    return [dict(r) for r in rows]


def register_catalogue_entries(engine: Engine, entries: list[tuple], built_by: str) -> None:
    for schema, table, layer, prov, grain, note in entries:
        register_table(
            engine, schema, table, layer, prov, grain,
            source_file=None, built_by=built_by, note=note,
        )


def format_qa_sections(checks: list[dict], failed_heading: str = "Failed assertions",
                       all_heading: str = "All assertions") -> list[str]:
    """Format the failed- and all-assertions markdown sections shared across reports."""
    failed = [c for c in checks if c["status"] == "FAIL"]
    out: list[str] = [f"## {failed_heading}\n"]
    if failed:
        out.append("| Check | Table | Rule | Severity | Expected | Actual |")
        out.append("|---|---|---|---|---|---|")
        for c in failed:
            out.append(
                f"| `{c['check_id']}` | `{c['table_name']}` | {c['rule_type']} | "
                f"**{c['severity']}** | {c['expected']} | {c['actual']} |"
            )
        out.append("")
    else:
        out.append("None.\n")

    out.append(f"## {all_heading}\n")
    out.append("| Check | Table | Rule | Severity | Expected | Actual | Status |")
    out.append("|---|---|---|---|---|---|---|")
    for c in checks:
        out.append(
            f"| `{c['check_id']}` | `{c['table_name']}` | {c['rule_type']} | "
            f"{c['severity']} | {c['expected']} | {c['actual']} | {c['status']} |"
        )
    out.append("")
    return out
