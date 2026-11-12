"""Shared pytest fixtures."""
from __future__ import annotations

import pytest

from src.utils.db import get_engine


@pytest.fixture(scope="session")
def engine():
    """Lazily connect so static tests collect and run without DB credentials."""
    eng = get_engine()
    try:
        yield eng
    finally:
        eng.dispose()

