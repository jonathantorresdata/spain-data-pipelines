#!/usr/bin/env bash
# Runs every check in the repository: the same script runs locally and in CI.
#   1. Python unit tests
#   2. dbt build of each pipeline against its small committed fixture (real models, real tests)
#   3. terraform fmt + validate of each pipeline's infrastructure (no cloud credentials needed)
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== pytest"
python -m pytest -q

for dbt_dir in pipelines/*/dbt; do
  [ -d "$dbt_dir" ] || continue
  pipeline_dir="$(dirname "$dbt_dir")"
  echo "== dbt build: $pipeline_dir (fixture data)"
  tmp_db="$(mktemp -d)/ci.duckdb"
  BRONZE_DIR="$PWD/$pipeline_dir/tests/fixtures/bronze" DUCKDB_PATH="$tmp_db" \
    dbt build --project-dir "$dbt_dir" --profiles-dir "$dbt_dir" --quiet
done

if command -v terraform >/dev/null; then
  terraform fmt -check -recursive infra pipelines
  for infra_dir in pipelines/*/infra; do
    [ -d "$infra_dir" ] || continue
    echo "== terraform validate: $infra_dir"
    terraform -chdir="$infra_dir" init -backend=false -input=false >/dev/null
    terraform -chdir="$infra_dir" validate
  done
else
  echo "terraform not installed: skipping infrastructure checks"
fi

echo "All checks passed"
