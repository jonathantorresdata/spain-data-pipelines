import urllib.error

import pytest

from common import bronze, http


def test_write_atomic_is_idempotent(tmp_path):
    target = tmp_path / "bronze" / "file.json"
    bronze.write_atomic(target, b"first")
    bronze.write_atomic(target, b"second")
    assert target.read_bytes() == b"second"
    assert [p.name for p in target.parent.iterdir()] == ["file.json"]


def test_bronze_dir_can_be_overridden(monkeypatch, tmp_path):
    monkeypatch.setenv("BRONZE_DIR", str(tmp_path))
    assert bronze.bronze_dir("any") == tmp_path


def test_fetch_retries_then_fails(monkeypatch):
    calls = []

    def broken(*args, **kwargs):
        calls.append(1)
        raise urllib.error.URLError("down")

    monkeypatch.setattr(http.urllib.request, "urlopen", broken)
    monkeypatch.setattr(http.time, "sleep", lambda seconds: None)
    with pytest.raises(http.FetchError):
        http.fetch_bytes("https://example.invalid", retries=3)
    assert len(calls) == 3
