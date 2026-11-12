"""Integrity tests for the downloader's digest pin.

No network and no database: these exercise the guard that decides whether bytes from a
remote host are allowed to replace a recorded digest.
"""
from __future__ import annotations

import hashlib

import pytest

from src.ingest.download_data import DigestMismatch, guard_digest


def _write(tmp_path, payload: bytes):
    path = tmp_path / "sample.csv"
    path.write_bytes(payload)
    return path


def test_matching_digest_is_accepted_and_returns_the_hash(tmp_path):
    payload = b"order_id,price\n1,99.90\n"
    path = _write(tmp_path, payload)
    expected = hashlib.sha256(payload).hexdigest()

    assert guard_digest(path, expected) == expected
    assert path.exists()


def test_changed_upstream_bytes_are_refused_and_removed(tmp_path):
    path = _write(tmp_path, b"tampered,payload\n")
    pinned = hashlib.sha256(b"the bytes that were verified\n").hexdigest()

    with pytest.raises(DigestMismatch) as excinfo:
        guard_digest(path, pinned, accept_changed=False)

    assert "digest mismatch" in str(excinfo.value)
    assert not path.exists(), "rejected bytes must not be left on disk for a later run"


def test_deliberate_repin_is_allowed(tmp_path):
    payload = b"new upstream release\n"
    path = _write(tmp_path, payload)
    pinned = hashlib.sha256(b"old bytes\n").hexdigest()

    digest = guard_digest(path, pinned, accept_changed=True)

    assert digest == hashlib.sha256(payload).hexdigest()
    assert path.exists()


def test_first_fetch_with_no_pin_is_allowed(tmp_path):
    path = _write(tmp_path, b"first download\n")
    assert guard_digest(path, None) == hashlib.sha256(b"first download\n").hexdigest()


def test_download_retries_when_content_length_missing(tmp_path, monkeypatch):
    from src.ingest import download_data

    dest = tmp_path / "no_len.csv"
    monkeypatch.setattr(download_data, "remote_size", lambda url: None)

    calls = 0

    class FakeResp:
        status_code = 200
        def __enter__(self): return self
        def __exit__(self, *a): return False
        def raise_for_status(self): pass
        def iter_content(self, chunk_size=0):
            nonlocal calls
            calls += 1
            if calls == 1:
                raise ConnectionError("transient reset")
            yield b"ok,payload\n"

    monkeypatch.setattr(download_data.requests, "get", lambda *a, **kw: FakeResp())
    written = download_data.download("https://example.test/no_len.csv", dest, attempts=3)
    assert calls == 2
    assert written == len(b"ok,payload\n")
    assert dest.read_bytes() == b"ok,payload\n"


def test_corrupt_gzip_removes_file_and_raises(tmp_path, monkeypatch):
    import json
    from src.ingest import download_data

    raw = tmp_path / "raw"
    raw.mkdir()
    manifest = raw / "_manifest.json"
    bad_bytes = b"not a valid gzip stream"
    manifest.write_text(json.dumps({
        "files": {
            "rees46_electronics_events.csv.gz": {
                "bytes": len(bad_bytes),
                "sha256": hashlib.sha256(bad_bytes).hexdigest(),
            }
        }
    }), encoding="utf-8")

    monkeypatch.setattr(download_data, "RAW_DIR", raw)
    monkeypatch.setattr(download_data, "MANIFEST", manifest)
    monkeypatch.setattr(download_data, "download", lambda url, dest: (dest.write_bytes(bad_bytes) or len(bad_bytes)))

    with pytest.raises(RuntimeError, match="failed gzip integrity"):
        download_data.main(only="rees46_electronics_events.csv.gz")
    assert not (raw / "rees46_electronics_events.csv.gz").exists()
