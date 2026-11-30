"""Extract registered unemployment by municipality (SEPE) into bronze.

The SEPE publishes one CSV per year with one row per municipality and month.
Bronze keeps each yearly file exactly as published:
    data/unemployment/bronze/year=YYYY/registered_unemployment.csv

Past years are immutable, so they are downloaded once. The current year gains a new month
every month, so it is downloaded again on every run. Rerunning never duplicates anything.
"""

import argparse
import logging
import sys
from datetime import date
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from common.bronze import bronze_dir, write_atomic  # noqa: E402
from common.http import FetchError, fetch_bytes  # noqa: E402

PIPELINE = "unemployment"
FIRST_YEAR = 2019
SOURCE_URL = (
    "https://sede.sepe.gob.es/es/portaltrabaja/resources/sede/datos_abiertos/datos/"
    "Paro_por_municipios_{year}_csv.csv"
)
FILE_NAME = "registered_unemployment.csv"
EXPECTED_HEADER = "Código mes"

logger = logging.getLogger(PIPELINE)


def target_path(root: Path, year: int) -> Path:
    return root / f"year={year}" / FILE_NAME


def years_to_fetch(root: Path, first: int, today: date, force: bool = False) -> list[int]:
    """Missing past years plus the current year, which always changes."""
    years = []
    for year in range(first, today.year + 1):
        if force or year == today.year or not target_path(root, year).exists():
            years.append(year)
    return years


def validate(content: bytes, year: int) -> None:
    """Fail loudly if the source changes shape instead of loading something wrong."""
    lines = content.decode("latin-1").splitlines()
    if len(lines) < 3 or not lines[1].startswith(EXPECTED_HEADER):
        raise ValueError(f"{year}: unexpected file layout (header line: {lines[1][:40] if len(lines) > 1 else ''!r})")
    if not lines[2].startswith(str(year)):
        raise ValueError(f"{year}: first data row belongs to another year: {lines[2][:10]!r}")


def extract(first: int = FIRST_YEAR, today: date | None = None, force: bool = False) -> list[Path]:
    root = bronze_dir(PIPELINE)
    written = []
    for year in years_to_fetch(root, first, today or date.today(), force):
        content = fetch_bytes(SOURCE_URL.format(year=year))
        validate(content, year)
        written.append(write_atomic(target_path(root, year), content))
        logger.info("year=%s: %.1f MB written to bronze", year, len(content) / 1e6)
    return written


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--first-year", type=int, default=FIRST_YEAR)
    parser.add_argument("--force", action="store_true", help="download past years again")
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    try:
        files = extract(args.first_year, force=args.force)
    except (FetchError, ValueError) as error:
        logger.error("Extract failed: %s", error)
        return 1
    logger.info("Extract finished: %s file(s) updated", len(files))
    return 0


if __name__ == "__main__":
    sys.exit(main())
