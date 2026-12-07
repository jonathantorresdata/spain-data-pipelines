import importlib.util
from pathlib import Path

import pytest

spec = importlib.util.spec_from_file_location("hotel_occupancy_extract", Path(__file__).parents[1] / "extract.py")
extract = importlib.util.module_from_spec(spec)
spec.loader.exec_module(extract)

HEADER = extract.EXPECTED_HEADER + "\r\n"
ROW_2026 = "Total Nacional\t\t\tViajero\tTotal\t\t2026M10\t11.277.841\r\n"
ROW_2025 = "Total Nacional\t\t\tViajero\tTotal\t\t2025M12\t10.000.000\r\n"
ROW_2025B = "Total Nacional\t\t\tPernoctaciones\tTotal\t\t2025M01\t20.000.000\r\n"


def source(*rows: str) -> bytes:
    return ("﻿" + HEADER + "".join(rows)).encode("utf-8")


def test_rows_are_grouped_by_year_and_keep_the_source_header():
    files = extract.split_by_year(source(ROW_2026, ROW_2025, ROW_2025B))
    assert sorted(files) == [2025, 2026]
    assert files[2025].decode("utf-8") == HEADER + ROW_2025 + ROW_2025B
    assert files[2026].decode("utf-8") == HEADER + ROW_2026


def test_rejects_changed_header():
    with pytest.raises(ValueError, match="unexpected file layout"):
        extract.split_by_year(b"title\tother\r\n" + ROW_2026.encode())


def test_rejects_rows_with_a_bad_period():
    bad = "Total Nacional\t\t\tViajero\tTotal\t\t2026-10\t1\r\n"
    with pytest.raises(ValueError, match="unexpected row"):
        extract.split_by_year(source(bad))


def test_rejects_rows_with_missing_columns():
    with pytest.raises(ValueError, match="unexpected row"):
        extract.split_by_year(source("Total Nacional\t2026M10\t1\r\n"))


def test_rejects_a_file_without_data():
    with pytest.raises(ValueError, match="no data rows"):
        extract.split_by_year(source())


def test_extract_writes_one_file_per_year_and_is_idempotent(tmp_path, monkeypatch):
    monkeypatch.setenv("BRONZE_DIR", str(tmp_path))
    monkeypatch.setattr(extract, "fetch_bytes", lambda url: source(ROW_2026, ROW_2025))
    first = extract.extract()
    second = extract.extract()
    assert sorted(p.parent.name for p in first) == ["year=2025", "year=2026"]
    assert second == []
    assert len(list(tmp_path.rglob("*.csv"))) == 2


def test_extract_rewrites_only_the_year_that_changed(tmp_path, monkeypatch):
    monkeypatch.setenv("BRONZE_DIR", str(tmp_path))
    monkeypatch.setattr(extract, "fetch_bytes", lambda url: source(ROW_2026, ROW_2025))
    extract.extract()
    revised = ROW_2026.replace("11.277.841", "11.300.000")
    monkeypatch.setattr(extract, "fetch_bytes", lambda url: source(revised, ROW_2025))
    updated = extract.extract()
    assert [p.parent.name for p in updated] == ["year=2026"]
