"""Extract Renfe commuter rail data into bronze.

Two Renfe open-data files (Creative Commons Attribution 4.0, no key):

* Passengers by half-hour time band and station (one file for every commuter network).
  It has no date: it is a typical-day profile. The extract splits it by network (nucleo):
      data/commuter_rail_ridership/bronze/nucleo=<slug>/ridership.csv
* The station list with coordinates and attributes. It changes over time, so each run keeps
  a dated copy that the dbt snapshot (SCD type 2) turns into history:
      data/commuter_rail_ridership/bronze/stations/snapshot_date=YYYY-MM-DD/stations.csv

Files are written exactly as published. A file is only rewritten when its content changed,
so rerunning on the same day never duplicates anything.
"""

import argparse
import datetime as dt
import logging
import re
import sys
import unicodedata
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from common.bronze import bronze_dir, write_atomic  # noqa: E402
from common.http import FetchError, fetch_bytes  # noqa: E402

PIPELINE = "commuter_rail_ridership"
RIDERSHIP_URL = (
    "https://data.renfe.com/dataset/bad45d4d-b809-40bd-8abb-d7f2c8bc9214/resource/"
    "566dcfa2-4c02-48bf-99c9-a7606a097073/download/viajeros_por_franja_csv.csv"
)
STATIONS_URL = "https://ssl.renfe.com/ftransit/Fichero_estaciones/estaciones.csv"
RIDERSHIP_HEADER = "CODIGO_ESTACION;NOMBRE_ESTACION;NUCLEO_CERCANIAS;TRAMO_HORARIO;VIAJEROS_SUBIDOS;VIAJEROS_BAJADOS"
RIDERSHIP_COLUMNS = 6
NUCLEO_COLUMN = 2
BAND_PATTERN = re.compile(r"^\d{2}:\d{2} - \d{2}:\d{2}$")
STATIONS_HEADER = (
    '"CODIGO";"DESCRIPCION";"LATITUD";"LONGITUD";"DIRECION";"CP";"POBLACION";'
    '"PROVINCIA";"PAIS";"CERCANIAS";"ANCHO MÉTRICO";"COMUN"'
)
STATIONS_ENCODING = "cp1252"

logger = logging.getLogger(PIPELINE)


def slugify(label: str) -> str:
    """'SAN SEBASTIÁN' -> 'san_sebastian' (stable folder name for a network)."""
    ascii_label = unicodedata.normalize("NFKD", label).encode("ascii", "ignore").decode()
    return re.sub(r"[^a-z0-9]+", "_", ascii_label.lower()).strip("_")


def ridership_path(root: Path, nucleo: str) -> Path:
    return root / f"nucleo={slugify(nucleo)}" / "ridership.csv"


def stations_path(root: Path, snapshot_date: dt.date) -> Path:
    return root / "stations" / f"snapshot_date={snapshot_date.isoformat()}" / "stations.csv"


def split_by_nucleo(content: bytes) -> dict[str, bytes]:
    """Validate the layout and group the rows of the ridership file by commuter network."""
    lines = content.decode("utf-8-sig").splitlines(keepends=True)
    if not lines or lines[0].strip() != RIDERSHIP_HEADER:
        raise ValueError(f"unexpected ridership layout (header line: {lines[0][:60] if lines else ''!r})")
    header = lines[0]
    rows_by_nucleo: dict[str, list[str]] = defaultdict(list)
    for number, line in enumerate(lines[1:], start=2):
        if not line.strip():
            continue
        fields = line.rstrip("\r\n").split(";")
        valid = (
            len(fields) == RIDERSHIP_COLUMNS
            and fields[NUCLEO_COLUMN].strip() != ""
            and BAND_PATTERN.match(fields[3]) is not None
        )
        if not valid:
            raise ValueError(f"line {number}: unexpected row {line[:60]!r}")
        rows_by_nucleo[fields[NUCLEO_COLUMN]].append(line)
    if not rows_by_nucleo:
        raise ValueError("the ridership file has no data rows")
    return {n: (header + "".join(rows)).encode("utf-8") for n, rows in sorted(rows_by_nucleo.items())}


def validate_stations(content: bytes) -> None:
    lines = content.decode(STATIONS_ENCODING).splitlines()
    if not lines or lines[0].strip() != STATIONS_HEADER:
        raise ValueError(f"unexpected stations layout (header line: {lines[0][:60] if lines else ''!r})")
    if len(lines) < 2:
        raise ValueError("the stations file has no data rows")


def write_if_changed(path: Path, data: bytes) -> Path | None:
    if path.exists() and path.read_bytes() == data:
        return None
    logger.info("%s: %.1f KB written to bronze", path.parent.name, len(data) / 1e3)
    return write_atomic(path, data)


def extract(snapshot_date: dt.date | None = None) -> list[Path]:
    root = bronze_dir(PIPELINE)
    snapshot_date = snapshot_date or dt.datetime.now(dt.timezone.utc).date()
    written = []
    for nucleo, data in split_by_nucleo(fetch_bytes(RIDERSHIP_URL)).items():
        written.append(write_if_changed(ridership_path(root, nucleo), data))
    stations = fetch_bytes(STATIONS_URL)
    validate_stations(stations)
    written.append(write_if_changed(stations_path(root, snapshot_date), stations))
    return [p for p in written if p]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--snapshot-date", type=dt.date.fromisoformat, help="date of the station list (default: today, UTC)")
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    try:
        files = extract(args.snapshot_date)
    except (FetchError, ValueError) as error:
        logger.error("Extract failed: %s", error)
        return 1
    logger.info("Extract finished: %s file(s) updated", len(files))
    return 0


if __name__ == "__main__":
    sys.exit(main())
