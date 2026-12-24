import datetime as dt
import importlib.util
from pathlib import Path

import pytest

spec = importlib.util.spec_from_file_location("ridership_extract", Path(__file__).parents[1] / "extract.py")
extract = importlib.util.module_from_spec(spec)
spec.loader.exec_module(extract)

HEADER = extract.RIDERSHIP_HEADER + "\r\n"
ROW_SEVILLA = "10000;SEVILLA-SANTA JUSTA;SEVILLA;06:00 - 06:30;56;50\r\n"
ROW_SEVILLA_2 = "10000;SEVILLA-SANTA JUSTA;SEVILLA;06:30 - 07:00;80;61\r\n"
ROW_SAN_SEBASTIAN = "11000;DONOSTIA;SAN SEBASTIÁN;07:00 - 07:30;3;10\r\n"
STATIONS = (extract.STATIONS_HEADER + '\r\n"01003";"ARAHAL";"37.26";"-5.54";"";"41600";"ARAHAL";"SEVILLA";"ESPAÑA";"NO";"NO";""\r\n')
DAY = dt.date(2026, 12, 24)


def ridership(*rows: str) -> bytes:
    return (HEADER + "".join(rows)).encode("utf-8")


def fake_fetch(ridership_bytes: bytes, stations_bytes: bytes = STATIONS.encode("cp1252")):
    return lambda url: ridership_bytes if url == extract.RIDERSHIP_URL else stations_bytes


def test_slugify_removes_accents_and_spaces():
    assert extract.slugify("SAN SEBASTIÁN") == "san_sebastian"
    assert extract.slugify("ASTURIAS AM") == "asturias_am"


def test_rows_are_grouped_by_network_and_keep_the_source_header():
    files = extract.split_by_nucleo(ridership(ROW_SEVILLA, ROW_SAN_SEBASTIAN, ROW_SEVILLA_2))
    assert sorted(files) == ["SAN SEBASTIÁN", "SEVILLA"]
    assert files["SEVILLA"].decode() == HEADER + ROW_SEVILLA + ROW_SEVILLA_2


def test_rejects_changed_header():
    with pytest.raises(ValueError, match="unexpected ridership layout"):
        extract.split_by_nucleo(b"a;b;c\r\n" + ROW_SEVILLA.encode())


def test_rejects_rows_with_a_bad_time_band():
    with pytest.raises(ValueError, match="unexpected row"):
        extract.split_by_nucleo(ridership("10000;X;SEVILLA;morning;1;2\r\n"))


def test_rejects_rows_with_missing_columns():
    with pytest.raises(ValueError, match="unexpected row"):
        extract.split_by_nucleo(ridership("10000;X;SEVILLA\r\n"))


def test_rejects_a_file_without_data():
    with pytest.raises(ValueError, match="no data rows"):
        extract.split_by_nucleo(ridership())


def test_rejects_changed_stations_header():
    with pytest.raises(ValueError, match="unexpected stations layout"):
        extract.validate_stations(b'"CODE";"NAME"\r\n"1";"X"\r\n')


def test_extract_writes_one_file_per_network_and_a_dated_station_copy(tmp_path, monkeypatch):
    monkeypatch.setenv("BRONZE_DIR", str(tmp_path))
    monkeypatch.setattr(extract, "fetch_bytes", fake_fetch(ridership(ROW_SEVILLA, ROW_SAN_SEBASTIAN)))
    written = extract.extract(DAY)
    names = sorted(str(p.relative_to(tmp_path)) for p in written)
    assert names == [
        "nucleo=san_sebastian/ridership.csv",
        "nucleo=sevilla/ridership.csv",
        "stations/snapshot_date=2026-12-24/stations.csv",
    ]


def test_extract_is_idempotent_on_the_same_day(tmp_path, monkeypatch):
    monkeypatch.setenv("BRONZE_DIR", str(tmp_path))
    monkeypatch.setattr(extract, "fetch_bytes", fake_fetch(ridership(ROW_SEVILLA)))
    extract.extract(DAY)
    assert extract.extract(DAY) == []
    assert len(list(tmp_path.rglob("*.csv"))) == 2


def test_a_new_day_adds_a_station_copy_without_touching_ridership(tmp_path, monkeypatch):
    monkeypatch.setenv("BRONZE_DIR", str(tmp_path))
    monkeypatch.setattr(extract, "fetch_bytes", fake_fetch(ridership(ROW_SEVILLA)))
    extract.extract(DAY)
    written = extract.extract(DAY + dt.timedelta(days=1))
    assert [p.parent.name for p in written] == ["snapshot_date=2026-12-25"]
    assert len(list(tmp_path.glob("stations/*/stations.csv"))) == 2
