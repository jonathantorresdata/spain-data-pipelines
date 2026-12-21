"""Proves the incremental gold fact: idempotent re-runs and late-arriving revisions.

Runs dbt on a temporary copy of the committed fixture (no network):
1. build, then run the incremental model again -> identical table (idempotent);
2. revise a value inside the lookback window in bronze -> the fact picks it up, row count
   unchanged;
3. revise a value older than the lookback window -> the fact keeps the old value (it is only
   corrected by a full refresh).
"""

import os
import shutil
import subprocess
from pathlib import Path

import duckdb

HERE = Path(__file__).resolve().parent
DBT_DIR = HERE.parent / "dbt"
FIXTURE = HERE / "fixtures" / "bronze"
TOTAL_KEY = "national-00|total|"


def _dbt(args, bronze, db):
    env = {**os.environ, "BRONZE_DIR": str(bronze), "DUCKDB_PATH": str(db)}
    result = subprocess.run(
        ["dbt", *args, "--project-dir", str(DBT_DIR), "--profiles-dir", str(DBT_DIR),
         "--target-path", str(db.parent / "target")],
        env=env, capture_output=True, text=True,
    )
    assert result.returncode == 0, result.stdout + result.stderr


def _snapshot(db):
    con = duckdb.connect(str(db), read_only=True)
    try:
        return con.execute(
            "select observation_key, transactions from gold.fct_housing_sales_monthly order by 1"
        ).fetchall()
    finally:
        con.close()


def _revise(bronze, period, delta):
    """Add `delta` to the national total of `period` (e.g. 2026M09) in the bronze file."""
    path = bronze / f"year={period[:4]}" / "housing_sales.csv"
    lines = path.read_bytes().decode("utf-8").split("\r\n")
    for i, line in enumerate(lines):
        cols = line.split("\t")
        if cols[0] == "Total Nacional" and cols[3] == "Viviendas: Total" and cols[4] == period:
            cols[5] = f"{int(cols[5].replace('.', '')) + delta:,}".replace(",", ".")
            lines[i] = "\t".join(cols)
            break
    else:
        raise AssertionError(f"{period} not found in fixture")
    path.write_bytes("\r\n".join(lines).encode("utf-8"))


def test_incremental_is_idempotent_and_merges_late_revisions(tmp_path):
    bronze = tmp_path / "bronze"
    shutil.copytree(FIXTURE, bronze)
    db = tmp_path / "t.duckdb"
    model = ["--select", "+fct_housing_sales_monthly"]

    _dbt(["run", *model], bronze, db)
    first = _snapshot(db)
    assert first

    # 1. same bronze, second run: identical table
    _dbt(["run", *model], bronze, db)
    assert _snapshot(db) == first

    months = sorted({k.rsplit("|", 1)[1] for k, _ in first})
    latest, oldest = months[-1], months[0]
    before = dict(first)

    # 2. late revision of the latest month: merged, no new rows
    _revise(bronze, latest.replace("-", "M"), 100)
    _dbt(["run", *model], bronze, db)
    after = dict(_snapshot(db))
    assert len(after) == len(before)
    assert after[TOTAL_KEY + latest] == before[TOTAL_KEY + latest] + 100

    # 3. revision outside the lookback window: untouched until a full refresh
    _revise(bronze, oldest.replace("-", "M"), 100)
    _dbt(["run", *model], bronze, db)
    assert dict(_snapshot(db))[TOTAL_KEY + oldest] == before[TOTAL_KEY + oldest]
    _dbt(["run", *model, "--full-refresh"], bronze, db)
    assert dict(_snapshot(db))[TOTAL_KEY + oldest] == before[TOTAL_KEY + oldest] + 100
