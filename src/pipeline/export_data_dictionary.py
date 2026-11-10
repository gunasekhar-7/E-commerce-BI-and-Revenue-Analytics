"""Export `docs/10_data_dictionary.md` from the live database catalogue.

Usage:
    python -m src.pipeline.export_data_dictionary

The dictionary is derived, not handwritten: columns, types and nullability come from
`information_schema`, and the grain/provenance/blurb come from `meta.table_catalogue`,
which the pipeline populates. A hand-maintained dictionary drifts; this one cannot.
"""
from __future__ import annotations

import sys
from datetime import datetime, timezone

from sqlalchemy import text

from src.utils.config import PROJECT_ROOT
from src.utils.db import get_engine
from src.utils.logging_config import get_logger

logger = get_logger(__name__)

OUTPUT = PROJECT_ROOT / "docs" / "10_data_dictionary.md"

LAYER_ORDER = ["raw", "stg", "warehouse", "funnel", "ext", "mart", "qa", "meta"]

LAYER_BLURB = {
    "raw": "Immutable landing tables, all columns TEXT. Types are parsed in `stg` so a bad cast is visible rather than silently truncated.",
    "stg": "Typed, deduplicated, conformed. Every analysis reads from here or above, never from `raw`.",
    "warehouse": "Star schema A — Olist transactional. Facts at declared grain; conformed dimensions including a shared calendar.",
    "funnel": "Star schema B — REES46 behavioural. Separate retailer, separate period, separate date dimension. Never joined to `warehouse`.",
    "ext": "Synthetic extension, badged. Every row carries `is_synthetic = true`; nothing here is an observation.",
    "mart": "The only contract BI sees: revenue, profitability, discount, cohorts, retention, RFM, funnel, reconciliation.",
    "qa": "Assertion results. Every gate in the stack writes here, so a regression has a timestamp.",
    "meta": "Governance: pipeline runs, table catalogue, analysis parameters.",
}


def main() -> int:
    engine = get_engine()

    with engine.connect() as conn:
        catalogue = conn.execute(text("""
            SELECT schema_name, table_name, data_layer, provenance_tag,
                   grain_description, note
            FROM meta.table_catalogue
        """)).all()
        columns = conn.execute(text("""
            SELECT table_schema, table_name, ordinal_position, column_name,
                   data_type, is_nullable
            FROM information_schema.columns
            WHERE table_schema = ANY(:schemas)
            ORDER BY table_schema, table_name, ordinal_position
        """), {"schemas": LAYER_ORDER}).all()
        # Exact counts: planner estimates read 0 for tables that were never ANALYZEd,
        # and a dictionary that reports "0 rows" for a populated table is worse than
        # no column at all.
        counts = [
            (schema, table, int(conn.execute(
                text(f'SELECT count(*) FROM "{schema}"."{table}"')
            ).scalar() or 0))
            for schema, table in conn.execute(text("""
                SELECT DISTINCT table_schema, table_name
                FROM information_schema.columns
                WHERE table_schema = ANY(:schemas)
                ORDER BY 1, 2
            """), {"schemas": LAYER_ORDER}).all()
        ]

    cat = {(r[0], r[1]): r for r in catalogue}
    row_counts = {(r[0], r[1]): int(r[2] or 0) for r in counts}

    by_table: dict[tuple[str, str], list] = {}
    for col in columns:
        by_table.setdefault((col[0], col[1]), []).append(col)

    lines: list[str] = []
    lines.append("# Data dictionary")
    lines.append("")
    lines.append("> **Generated** by `python -m src.pipeline.export_data_dictionary` from")
    lines.append("> `information_schema` and `meta.table_catalogue`. Do not edit by hand:")
    lines.append("> a hand-maintained dictionary drifts from the schema, this one cannot.")
    lines.append(f"> Generated {datetime.now(timezone.utc).strftime('%Y-%m-%d %H:%M UTC')}.")
    lines.append("")
    lines.append(f"{len(by_table)} tables across {len({k[0] for k in by_table})} schemas. "
                 "Row counts are planner estimates (`pg_stat_user_tables.n_live_tup`), "
                 "not exact counts — exact reconciliation lives in `reports/`.")
    lines.append("")

    for schema in LAYER_ORDER:
        tables = sorted(k for k in by_table if k[0] == schema)
        if not tables:
            continue
        lines.append("---")
        lines.append("")
        lines.append(f"## `{schema}`")
        lines.append("")
        lines.append(LAYER_BLURB.get(schema, ""))
        lines.append("")
        lines.append("| Table | Grain | Provenance | Rows (est.) |")
        lines.append("|---|---|---|---:|")
        for key in tables:
            meta = cat.get(key)
            grain = (meta[4] if meta else "—") or "—"
            prov = (meta[3] if meta else "—") or "—"
            rows = row_counts.get(key, 0)
            lines.append(f"| `{key[1]}` | {grain} | {prov} | {rows:,} |")
        lines.append("")

        for key in tables:
            meta = cat.get(key)
            lines.append(f"### `{schema}.{key[1]}`")
            lines.append("")
            if meta and meta[5]:
                lines.append(f"*{meta[5]}*")
                lines.append("")
            lines.append("| # | Column | Type | Null |")
            lines.append("|---:|---|---|---|")
            for col in by_table[key]:
                null = "yes" if col[5] == "YES" else "no"
                lines.append(f"| {col[2]} | `{col[3]}` | {col[4]} | {null} |")
            lines.append("")

    uncatalogued = sorted(set(by_table) - set(cat))
    if uncatalogued:
        lines.append("---")
        lines.append("")
        lines.append("## Tables not registered in `meta.table_catalogue`")
        lines.append("")
        lines.append("These exist in the database but carry no grain/provenance declaration. "
                     "They are listed here deliberately rather than hidden:")
        lines.append("")
        for schema, table in uncatalogued:
            lines.append(f"- `{schema}.{table}`")
        lines.append("")

    OUTPUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    logger.info("wrote %s (%d tables, %d columns)", OUTPUT, len(by_table), len(columns))
    print(f"wrote {OUTPUT} ({len(by_table)} tables, {len(columns)} columns)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
