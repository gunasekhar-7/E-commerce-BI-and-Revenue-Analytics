"""Configuration loaded from environment variables (never hard-coded secrets)."""
from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path

from dotenv import load_dotenv

from sqlalchemy.engine import URL

PROJECT_ROOT = Path(__file__).resolve().parents[2]

# .env is optional so a reviewer can run with real environment variables only.
load_dotenv(PROJECT_ROOT / ".env")


@dataclass(frozen=True)
class Settings:
    host: str
    port: int
    dbname: str
    user: str
    password: str

    @property
    def dsn(self) -> str:
        return URL.create(
            "postgresql+psycopg",
            username=self.user,
            password=self.password,
            host=self.host,
            port=self.port,
            database=self.dbname,
        ).render_as_string(hide_password=False)


def _required(name: str) -> str:
    """Read a setting that must be explicit — never silently defaulted."""
    value = os.getenv(name)
    if not value:
        raise RuntimeError(
            f"{name} is not set. Copy .env.example to .env and set it; "
            "the database password is not defaulted."
        )
    return value


def get_settings() -> Settings:
    return Settings(
        # 127.0.0.1, not localhost: the container binds to IPv4 loopback only, and
        # `localhost` resolves to ::1 first on Windows, where the connection stalls.
        host=os.getenv("POSTGRES_HOST", "127.0.0.1"),
        port=int(os.getenv("POSTGRES_PORT", "5433")),
        dbname=os.getenv("POSTGRES_DB", "ecommerce_bi"),
        user=os.getenv("POSTGRES_USER", "bi_user"),
        password=_required("POSTGRES_PASSWORD"),
    )


RAW_DIR = PROJECT_ROOT / "data" / "raw"
INTERIM_DIR = PROJECT_ROOT / "data" / "interim"
REPORTS_DIR = PROJECT_ROOT / "reports"
SQL_DIR = PROJECT_ROOT / "sql"
