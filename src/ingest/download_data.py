"""Acquire source data into data/raw/ with SHA-256 checksums and a manifest.

Idempotent: a file is skipped only when it exists, matches the manifest size, and
re-hashes to the recorded digest. Truncated or changed files are re-downloaded.

Usage:
    python -m src.ingest.download_data [--force]
"""
from __future__ import annotations

import argparse
import gzip
import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path

import requests

from src.utils.config import RAW_DIR
from src.utils.logging_config import get_logger

logger = get_logger(__name__)

MANIFEST = RAW_DIR / "_manifest.json"

# Olist: official source is Kaggle (CC BY-NC-SA 4.0), which requires credentials.
# This mirror hosts the same 9 files and is accepted only because Phase 2 verifies
# every file against the documented row counts and date range. See data/README.md.
OLIST_BASE = (
    "https://huggingface.co/datasets/"
    "miminmoons/olist-ecommerce-for-delivery-and-review-prediction/resolve/main/data"
)
OLIST_FILES = [
    "olist_orders_dataset.csv",
    "olist_order_items_dataset.csv",
    "olist_order_payments_dataset.csv",
    "olist_order_reviews_dataset.csv",
    "olist_customers_dataset.csv",
    "olist_products_dataset.csv",
    "olist_sellers_dataset.csv",
    "olist_geolocation_dataset.csv",
    "product_category_name_translation.csv",
]

SOURCES = [
    {
        "name": f,
        "url": f"{OLIST_BASE}/{f}",
        "source": "olist (Kaggle via HF mirror)",
        "kind": "olist",
    }
    for f in OLIST_FILES
] + [
    {
        "name": "rees46_electronics_events.csv.gz",
        "url": "https://data.rees46.com/datasets/electronics-events/electronics-events.csv.gz",
        "source": "rees46 (data.rees46.com, CC BY 4.0)",
        "kind": "rees46",
    }
]


class DigestMismatch(RuntimeError):
    """Downloaded bytes do not match the digest recorded in the committed manifest."""


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def guard_digest(path: Path, known_sha256: str | None,
                 accept_changed: bool = False) -> str:
    """Hash a downloaded file and refuse to accept content that changed upstream.

    The manifest is a pin, not a log. Without this check a compromised mirror's bytes
    were hashed and written straight back over the recorded digest, so the next run
    would treat them as verified. On mismatch the bytes are deleted rather than left on
    disk to be picked up by a later run.
    """
    digest = sha256_file(path)
    if known_sha256 and digest != known_sha256 and not accept_changed:
        path.unlink(missing_ok=True)
        raise DigestMismatch(
            f"digest mismatch for {path.name}: manifest {known_sha256[:16]}… != "
            f"downloaded {digest[:16]}…. Removed the file; refusing to accept changed "
            f"content. Pass --accept-changed-digest to re-pin deliberately."
        )
    return digest


def load_manifest() -> dict:
    if MANIFEST.exists():
        return json.loads(MANIFEST.read_text(encoding="utf-8"))
    return {"generated_at": None, "files": {}}


def save_manifest(manifest: dict) -> None:
    manifest["generated_at"] = datetime.now(timezone.utc).isoformat(timespec="seconds")
    MANIFEST.write_text(json.dumps(manifest, indent=2), encoding="utf-8")


def remote_size(url: str) -> int | None:
    """Content-Length of the remote object, following redirects. None if unknown."""
    try:
        response = requests.head(url, allow_redirects=True, timeout=30)
        if response.ok and response.headers.get("Content-Length"):
            return int(response.headers["Content-Length"])
    except Exception as exc:
        logger.warning("HEAD failed for %s: %s", url, exc)
    return None


def download(url: str, dest: Path, attempts: int = 3) -> int:
    """Stream a URL to disk, resuming from a .part file when the server allows it.

    The REES46 host drops the connection at ~12 MiB per request, so a single GET
    cannot finish the file. Each attempt appends from the current offset using a
    Range request; re-running the command continues where it stopped.
    """
    tmp = dest.with_suffix(dest.suffix + ".part")
    expected = remote_size(url)
    if expected:
        logger.info("remote size %s: %d bytes", dest.name, expected)

    last_error: Exception | None = None
    for attempt in range(1, attempts + 1):
        have = tmp.stat().st_size if tmp.exists() else 0
        if expected is not None and have >= expected:
            break
        headers = {"Range": f"bytes={have}-"} if have else {}
        completed = False
        try:
            with requests.get(url, stream=True, timeout=60, headers=headers) as response:
                if response.status_code == 416:  # nothing left to fetch
                    completed = True
                    break
                if response.status_code == 200 and have:
                    logger.info("server ignored Range; restarting %s from zero", dest.name)
                    have = 0
                    tmp.unlink(missing_ok=True)
                response.raise_for_status()
                with tmp.open("ab" if have else "wb") as handle:
                    for chunk in response.iter_content(chunk_size=1024 * 1024):
                        if chunk:
                            handle.write(chunk)
                completed = True
        except Exception as exc:  # truncated stream, network error, timeout
            last_error = exc
            logger.warning("attempt %d/%d incomplete for %s at %d bytes: %s",
                           attempt, attempts, dest.name,
                           tmp.stat().st_size if tmp.exists() else 0, exc)

        if expected is None and completed:
            break

    if not tmp.exists():
        raise RuntimeError(f"download produced no file: {url}") from last_error
    if expected is not None and tmp.stat().st_size < expected:
        raise RuntimeError(
            f"incomplete download for {dest.name}: {tmp.stat().st_size}/{expected} bytes "
            f"- re-run the command to resume"
        )
    tmp.replace(dest)
    return dest.stat().st_size


def verify_gzip(path: Path) -> bool:
    """True when the gzip stream reads cleanly to EOF."""
    try:
        with gzip.open(path, "rb") as handle:
            while handle.read(1024 * 1024):
                pass
        return True
    except Exception as exc:
        logger.warning("gzip verification failed for %s: %s", path.name, exc)
        return False


def main(force: bool = False, only: str | None = None,
         accept_changed: bool = False) -> int:
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    manifest = load_manifest()
    files = manifest.setdefault("files", {})

    selected = [s for s in SOURCES if only is None or s["name"] == only]
    if not selected:
        raise SystemExit(f"no source matches --only {only!r}")

    for spec in selected:
        name = spec["name"]
        dest = RAW_DIR / name
        entry = files.get(name)

        if not force and dest.exists() and entry:
            if dest.stat().st_size == entry.get("bytes"):
                digest = sha256_file(dest)
                if digest == entry.get("sha256"):
                    if name.endswith(".gz") and not verify_gzip(dest):
                        logger.warning("%s matches manifest but is not a valid gzip; downloading", name)
                    else:
                        logger.info("skip (verified): %s (%d bytes)", name, dest.stat().st_size)
                        continue

        if dest.exists():
            logger.info("removing stale/partial file: %s", name)
            dest.unlink()

        logger.info("downloading %s", name)
        written = download(spec["url"], dest)

        digest = guard_digest(dest, (entry or {}).get("sha256"), accept_changed)

        if name.endswith(".gz") and not verify_gzip(dest):
            dest.unlink(missing_ok=True)
            raise RuntimeError(f"{name} failed gzip integrity after download")

        files[name] = {
            "url": spec["url"],
            "source": spec["source"],
            "kind": spec["kind"],
            "bytes": written,
            "sha256": digest,
            "downloaded_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        }
        save_manifest(manifest)
        logger.info("saved %s (%d bytes)", name, written)

    save_manifest(manifest)
    logger.info("manifest written: %s (%d files)", MANIFEST, len(files))
    return 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Download source datasets with checksums")
    parser.add_argument("--force", action="store_true", help="re-download every file")
    parser.add_argument("--only", default=None, help="download a single file by name")
    parser.add_argument("--accept-changed-digest", action="store_true",
                        help="re-pin a file whose upstream digest has changed (deliberate)")
    args = parser.parse_args()
    raise SystemExit(main(force=args.force, only=args.only,
                          accept_changed=args.accept_changed_digest))
