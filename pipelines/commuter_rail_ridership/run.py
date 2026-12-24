"""Run the commuter_rail_ridership pipeline end to end: extract to bronze, then dbt build.

    python pipelines/commuter_rail_ridership/run.py              # extract + build
    python pipelines/commuter_rail_ridership/run.py --skip-extract
"""

import argparse
import logging
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))

from common.bronze import bronze_dir, data_dir  # noqa: E402

import extract  # noqa: E402


def main() -> int:
    parser = argparse.ArgumentParser(description="Extract + dbt build for the commuter_rail_ridership pipeline")
    parser.add_argument("--skip-extract", action="store_true")
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")

    if not args.skip_extract and extract.main() != 0:
        return 1

    env = {
        **os.environ,
        "BRONZE_DIR": str(bronze_dir(extract.PIPELINE)),
        "DUCKDB_PATH": str(data_dir(extract.PIPELINE) / "commuter_rail_ridership.duckdb"),
    }
    dbt_dir = HERE / "dbt"
    result = subprocess.run(
        ["dbt", "build", "--project-dir", str(dbt_dir), "--profiles-dir", str(dbt_dir)], env=env
    )
    return result.returncode


if __name__ == "__main__":
    sys.exit(main())
