"""Proves the SCD type 2 snapshot of the station list on a temporary copy of the fixture.

1. First build: every station has one open version valid from the date of the copy.
2. A second dated copy where one station moved, one was renamed and one disappeared, and a
   new one appeared: the snapshot opens a new version only for the changed stations, closes
   the old versions on the new date, and leaves untouched stations alone.
3. Building again with no new copy changes nothing (idempotent).
"""

import os
import shutil
import subprocess
from pathlib import Path

import duckdb

HERE = Path(__file__).resolve().parent
DBT_DIR = HERE.parent / "dbt"
FIXTURE = HERE / "fixtures" / "bronze"
FIRST = "2026-12-24"
SECOND = "2027-01-24"
MOVED, RENAMED, REMOVED = "04040", "06002", "06003"


def _dbt(args, bronze, db):
    env = {**os.environ, "BRONZE_DIR": str(bronze), "DUCKDB_PATH": str(db)}
    result = subprocess.run(
        ["dbt", *args, "--project-dir", str(DBT_DIR), "--profiles-dir", str(DBT_DIR),
         "--target-path", str(db.parent / "target")],
        env=env, capture_output=True, text=True,
    )
    assert result.returncode == 0, result.stdout + result.stderr


def _history(db):
    con = duckdb.connect(str(db), read_only=True)
    try:
        return con.execute(
            "select station_code, station_name, latitude, dbt_valid_from::varchar, dbt_valid_to::varchar "
            "from snapshots.snap_stations order by station_code, dbt_valid_from"
        ).fetchall()
    finally:
        con.close()


def _second_copy(bronze):
    source = bronze / "stations" / f"snapshot_date={FIRST}" / "stations.csv"
    lines = source.read_bytes().decode("latin-1").split("\r\n")
    out, seen = [], set()
    for line in lines:
        cols = line.split(";")
        code = cols[0].strip('"')
        if code == REMOVED:
            continue
        if code == MOVED:
            cols[2] = '"41.7000000"'
        if code == RENAMED:
            cols[1] = '"ALHAMA DE MURCIA (NUEVA)"'
        out.append(";".join(cols))
        seen.add(code)
    out.append('"99999";"ESTACION NUEVA";"40.1";"-3.1";"";"28001";"MADRID";"MADRID";"ESPAÑA";"SI";"NO";""')
    target = bronze / "stations" / f"snapshot_date={SECOND}" / "stations.csv"
    target.parent.mkdir(parents=True)
    target.write_bytes("\r\n".join(out).encode("latin-1"))


def test_snapshot_keeps_history_and_is_idempotent(tmp_path):
    bronze = tmp_path / "bronze"
    shutil.copytree(FIXTURE, bronze)
    db = tmp_path / "t.duckdb"

    _dbt(["build"], bronze, db)
    first = _history(db)
    assert len(first) > 3
    assert all(valid_to is None and valid_from == FIRST for *_, valid_from, valid_to in first)

    _second_copy(bronze)
    _dbt(["build"], bronze, db)
    second = _history(db)

    by_code = {}
    for row in second:
        by_code.setdefault(row[0], []).append(row)
    # moved and renamed stations have two versions: the old one closed, the new one open
    for code in (MOVED, RENAMED):
        old, new = by_code[code]
        assert old[4] == SECOND and new[3] == SECOND and new[4] is None
    assert by_code[MOVED][1][2] == 41.7
    assert by_code[RENAMED][1][1] == "ALHAMA DE MURCIA (NUEVA)"
    # the station that left the list is closed, the new station opens
    assert len(by_code[REMOVED]) == 1 and by_code[REMOVED][0][4] is not None
    assert by_code["99999"][0][3] == SECOND and by_code["99999"][0][4] is None
    # every other station is untouched: still one open version from the first copy
    untouched = [rows for code, rows in by_code.items() if code not in (MOVED, RENAMED, REMOVED, "99999")]
    assert untouched and all(len(rows) == 1 and rows[0][3] == FIRST and rows[0][4] is None for rows in untouched)
    assert len(second) == len(first) + 3

    _dbt(["build"], bronze, db)
    assert _history(db) == second
