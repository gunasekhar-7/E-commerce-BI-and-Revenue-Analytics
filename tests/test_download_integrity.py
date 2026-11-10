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
