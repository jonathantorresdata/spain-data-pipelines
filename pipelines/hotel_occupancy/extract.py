"""Extract hotel travellers and overnight stays (INE table 2074) into bronze.

The INE serves the whole table in one tab-separated file with one row per series and month
(national, region and province level; travellers and overnight stays; by residence). The
endpoint ignores date filters, so the file is downloaded once and split by year:
    data/hotel_occupancy/bronze/year=YYYY/hotel_occupancy.csv

Each yearly file keeps the source header and rows exactly as published. A file is only
rewritten when its content changed (the INE revises recent months), so rerunning never
duplicates anything and leaves untouched years alone.
"""

import argparse
import logging
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from common.bronze import bronze_dir, write_atomic  # noqa: E402
from common.http import FetchError, fetch_bytes  # noqa: E402

PIPELINE = "hotel_occupancy"
SOURCE_URL = "https://servicios.ine.es/wstempus/csv/ES/DATOS_TABLA/2074"
FILE_NAME = "hotel_occupancy.csv"
EXPECTED_HEADER = (
    "Totales Territoriales\tComunidades y Ciudades Autónomas\tProvincias\t"
    "Viajeros y pernoctaciones\tResidencia: Nivel 1\tResidencia: Nivel 2\tPeriodo\tTotal"
)
PERIOD_COLUMN = 6
PERIOD_PATTERN = re.compile(r"^(\d{4})M(0[1-9]|1[0-2])$")

logger = logging.getLogger(PIPELINE)


def target_path(root: Path, year: int) -> Path:
    return root / f"year={year}" / FILE_NAME


def split_by_year(content: bytes) -> dict[int, bytes]:
    """Validate the layout and group the rows of the source file by year."""
    lines = content.decode("utf-8-sig").splitlines(keepends=True)
    if not lines or lines[0].strip() != EXPECTED_HEADER:
        raise ValueError(f"unexpected file layout (header line: {lines[0][:60] if lines else ''!r})")
    header = lines[0]
    rows_by_year: dict[int, list[str]] = defaultdict(list)
    for number, line in enumerate(lines[1:], start=2):
        if not line.strip():
            continue
        fields = line.rstrip("\r\n").split("\t")
        match = PERIOD_PATTERN.match(fields[PERIOD_COLUMN]) if len(fields) == 8 else None
        if not match:
            raise ValueError(f"line {number}: unexpected row {line[:60]!r}")
        rows_by_year[int(match.group(1))].append(line)
    if not rows_by_year:
        raise ValueError("the file has no data rows")
    return {year: (header + "".join(rows)).encode("utf-8") for year, rows in sorted(rows_by_year.items())}


def extract() -> list[Path]:
    root = bronze_dir(PIPELINE)
    written = []
    content = fetch_bytes(SOURCE_URL)
    for year, data in split_by_year(content).items():
        path = target_path(root, year)
        if path.exists() and path.read_bytes() == data:
            continue
        written.append(write_atomic(path, data))
        logger.info("year=%s: %.1f KB written to bronze", year, len(data) / 1e3)
    return written


def main() -> int:
    argparse.ArgumentParser(description=__doc__.splitlines()[0]).parse_args()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    try:
        files = extract()
    except (FetchError, ValueError) as error:
        logger.error("Extract failed: %s", error)
        return 1
    logger.info("Extract finished: %s file(s) updated", len(files))
    return 0


if __name__ == "__main__":
    sys.exit(main())
