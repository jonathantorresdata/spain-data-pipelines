import importlib.util
from datetime import date
from pathlib import Path

import pytest

spec = importlib.util.spec_from_file_location("unemployment_extract", Path(__file__).parents[1] / "extract.py")
extract = importlib.util.module_from_spec(spec)
spec.loader.exec_module(extract)

HEADER = ";;;;PARO REGISTRADO POR MUNICIPIOS;;\nCódigo mes ;mes;Código de CA\n"


def test_only_missing_years_and_current_year_are_fetched(tmp_path):
    existing = extract.target_path(tmp_path, 2020)
    existing.parent.mkdir(parents=True)
    existing.write_text("already downloaded")
    years = extract.years_to_fetch(tmp_path, 2019, date(2022, 5, 1))
    assert years == [2019, 2021, 2022]


def test_force_fetches_every_year(tmp_path):
    assert extract.years_to_fetch(tmp_path, 2020, date(2021, 1, 1), force=True) == [2020, 2021]


def test_validate_accepts_expected_layout():
    extract.validate((HEADER + "202501;Enero de 2025;1\n").encode("latin-1"), 2025)


def test_validate_rejects_changed_header():
    with pytest.raises(ValueError, match="unexpected file layout"):
        extract.validate("title\nsomething else\n202501;x\n".encode("latin-1"), 2025)


def test_validate_rejects_rows_from_another_year():
    with pytest.raises(ValueError, match="another year"):
        extract.validate((HEADER + "202401;Enero de 2024;1\n").encode("latin-1"), 2025)


def test_extract_writes_bronze_and_is_idempotent(tmp_path, monkeypatch):
    monkeypatch.setenv("BRONZE_DIR", str(tmp_path))
    monkeypatch.setattr(extract, "fetch_bytes", lambda url: (HEADER + f"{url[-12:-8]}01;x\n").encode("latin-1"))
    first = extract.extract(2024, today=date(2025, 3, 1))
    second = extract.extract(2024, today=date(2025, 3, 1))
    assert [p.parent.name for p in first] == ["year=2024", "year=2025"]
    assert [p.parent.name for p in second] == ["year=2025"]
    assert len(list(tmp_path.rglob("*.csv"))) == 2
