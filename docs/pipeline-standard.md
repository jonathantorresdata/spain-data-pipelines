# Pipeline standard

Every pipeline in this repository is built the same way. A new data source changes the
extract code and the models, never the architecture. That makes each pipeline quick to
build, easy to review and easy to operate.

## Architecture

```
Public source (API / CSV, no keys)
      │  extract.py      download with retries, idempotent, atomic writes
      ▼
bronze/                  exact copy of the source, one file per period
      │  dbt staging     read bronze, rename and type columns (views)
      ▼
silver                   clean tables: nulls, duplicates, censored values handled and flagged
      │  dbt gold        star schema: facts + dimensions, declared grain
      ▼
gold                     business-ready tables + analysis queries
      │  dbt tests       unique / not_null / relationships / ranges / custom rules
      ▼
CI (GitHub Actions)      pytest + dbt build on fixtures + terraform validate
Azure (Terraform)        ADLS Gen2 + Databricks + Data Factory, shared module
```

Local runs use DuckDB. The same models are written in portable SQL so they can run on
Databricks; the Azure platform is defined in Terraform and validated in CI.

## Folder layout

```
pipelines/<name>/
├── README.md            problem, sources, grain, findings, how to run
├── extract.py           extract to bronze (uses common.http and common.bronze)
├── run.py               extract + dbt build in one command
├── dbt/
│   ├── dbt_project.yml  staging (view) / silver (table) / gold (table)
│   ├── profiles.yml     DuckDB, path from DUCKDB_PATH
│   ├── models/{staging,silver,gold}/ + schema.yml
│   └── analyses/        business questions answered on gold
├── tests/
│   ├── test_extract.py  unit tests with no network
│   └── fixtures/bronze/ small real sample, used by CI to run dbt build
├── infra/main.tf        calls infra/modules/azure-data-platform
└── docs/adr/            architecture decision records
```

## Five stages

| Stage | Output | Done when |
|---|---|---|
| 1. Extract + bronze | `extract.py`, `run.py`, unit tests, fixture sample | data lands in bronze; rerun changes nothing |
| 2. Silver | staging + silver models, schema tests | `dbt build` passes; data issues documented |
| 3. Gold | star schema, analysis queries | grain declared; joins checked for row inflation |
| 4. Cloud | `infra/main.tf`, ADR on cloud design | `terraform validate` passes in CI |
| 5. Delivery | README with findings, ADRs, diagram | a reader understands it in 30 seconds |

## Rules

- **Idempotent:** running a stage twice gives the same result (overwrite, never append blindly).
- **Bronze is never edited:** fixes happen in silver, and every fix is flagged, never silently dropped.
- **Grain first:** every silver and gold model states what one row is.
- **Tested:** every model has tests; the pipeline fails with exit code 1 if a test fails.
- **No secrets in code:** credentials come from environment variables (`.env`, ignored by Git).
- **Cost control:** one resource group per pipeline, job clusters that stop after each run,
  `terraform destroy` removes everything.
- **Small commits** with imperative messages.
