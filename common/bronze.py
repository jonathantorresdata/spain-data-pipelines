"""Bronze layer helpers: where raw files live and how they are written.

Bronze is an exact copy of what the source returned. Files are written atomically
(temporary file + rename), so a run that crashes halfway never leaves a half-written file,
and writing the same file twice gives the same result (idempotent).
"""

import os
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent


def data_dir(pipeline: str) -> Path:
    """Local data folder of a pipeline: data/<pipeline>/ (ignored by Git)."""
    return Path(os.environ.get("DATA_DIR", REPO_ROOT / "data")) / pipeline


def bronze_dir(pipeline: str) -> Path:
    return Path(os.environ.get("BRONZE_DIR", data_dir(pipeline) / "bronze"))


def write_atomic(path: Path, content: bytes) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_bytes(content)
    os.replace(tmp, path)
    return path
