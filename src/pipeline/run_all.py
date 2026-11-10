"""Rebuild every artefact in dependency order with one command.

Usage:
    python -m src.pipeline.run_all            # full rebuild
    python -m src.pipeline.run_all --from marts   # resume at a stage
    python -m src.pipeline.run_all --list     # show the stage order

Each stage is the same `main()` a reviewer can run alone; this runner only sequences
them, times them, and stops at the first non-zero exit so a failure is never masked
by a later stage that happens to succeed.
"""
from __future__ import annotations

import argparse
import importlib
import sys
import time
from datetime import datetime, timezone

from src.utils.logging_config import get_logger

logger = get_logger(__name__)

# (stage name, module). Order is the dependency order; do not reorder without checking
# that the later stage's inputs are still populated.
STAGES: list[tuple[str, str]] = [
    ("init_db", "src.pipeline.init_db"),
    ("load_raw", "src.ingest.load_raw"),
    ("staging", "src.pipeline.run_staging"),
    ("warehouse", "src.pipeline.run_warehouse"),
    ("marts", "src.pipeline.run_marts"),
    ("customers", "src.pipeline.run_customers"),
    ("funnel", "src.pipeline.run_funnel"),
    ("semantic", "src.pipeline.run_semantic"),
    ("insights", "src.pipeline.run_insights"),
]


def run_stage(name: str, module_name: str) -> int:
    started = time.perf_counter()
    logger.info("=" * 72)
    logger.info("STAGE %s (%s)", name, module_name)
    logger.info("=" * 72)
    module = importlib.import_module(module_name)
    try:
        code = module.main()
    except SystemExit as exc:  # a stage that calls sys.exit(1) on failure
        code = exc.code if isinstance(exc.code, int) else 1
    elapsed = time.perf_counter() - started
    logger.info("stage %s finished in %.1fs with exit code %s", name, elapsed, code)
    return int(code or 0)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Rebuild the whole warehouse and report set.")
    parser.add_argument("--from", dest="start", default=None,
                        help="resume at this stage name instead of the first")
    parser.add_argument("--list", action="store_true", help="print stage order and exit")
    args = parser.parse_args(argv)

    if args.list:
        for index, (name, module) in enumerate(STAGES, start=1):
            print(f"{index}. {name:<10} {module}")
        return 0

    stages = STAGES
    if args.start:
        names = [name for name, _ in STAGES]
        if args.start not in names:
            parser.error(f"unknown stage {args.start!r}; choose from {', '.join(names)}")
        stages = STAGES[names.index(args.start):]

    started_wall = datetime.now(timezone.utc)
    results: list[tuple[str, int, float]] = []
    overall_start = time.perf_counter()

    for name, module_name in stages:
        stage_start = time.perf_counter()
        code = run_stage(name, module_name)
        results.append((name, code, time.perf_counter() - stage_start))
        if code != 0:
            logger.error("stage %s failed; stopping so later stages cannot mask it", name)
            break

    total = time.perf_counter() - overall_start
    logger.info("=" * 72)
    logger.info("SUMMARY (started %s)", started_wall.strftime("%Y-%m-%d %H:%M:%SZ"))
    for name, code, elapsed in results:
        logger.info("  %-10s exit=%-2s %6.1fs", name, code, elapsed)
    failed = [r for r in results if r[1] != 0]
    logger.info("total %.1fs; %d stage(s) run, %d failed", total, len(results), len(failed))
    return 1 if failed or len(results) != len(stages) else 0


if __name__ == "__main__":
    sys.exit(main())
