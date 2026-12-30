# Spain Data Pipelines

[![CI](https://github.com/jonathantorresdata/spain-data-pipelines/actions/workflows/ci.yml/badge.svg)](https://github.com/jonathantorresdata/spain-data-pipelines/actions/workflows/ci.yml)

Production-style data pipelines on Spanish public open data, all built on **one reusable
architecture**: Python extract → bronze → dbt (silver / gold star schema) → automated tests
→ CI, with the Azure platform defined in Terraform.

A new source changes the extract code and the models, never the architecture — the same
way a data team scales from one pipeline to many.

## Pipelines

| Pipeline | Source | Question | Status |
|---|---|---|---|
| [unemployment](pipelines/unemployment) | SEPE | Where does unemployment fall fastest, and which sectors drive it? | delivered |
| [hotel_occupancy](pipelines/hotel_occupancy) | INE table 2074 | How seasonal is tourism in each region, and is the season getting longer? | delivered |
| [housing_sales](pipelines/housing_sales) | INE table 6150 | Where are home sales growing, new vs second-hand? | delivered |
| [commuter_rail_ridership](pipelines/commuter_rail_ridership) | Renfe open data | When and where do commuter trains fill up? | delivered |

Planned pipelines and the progress log: [ROADMAP.md](ROADMAP.md).

## Architecture

```
Public source ──► extract.py ──► bronze ──► dbt staging ──► silver ──► gold (star schema)
 (API / CSV)      retries,        exact      typing,         clean,      facts + dims,
                  idempotent      copy       renaming        flagged     analyses
                                                                │
                              dbt tests + pytest + terraform validate ──► GitHub Actions CI
                              Azure: ADLS Gen2 + Databricks + Data Factory (Terraform module)
```

Full standard: [docs/pipeline-standard.md](docs/pipeline-standard.md).

## Stack

Python · SQL · DuckDB · dbt · pytest · GitHub Actions · Terraform · Azure (Data Lake Storage
Gen2, Databricks, Data Factory)

## Repository layout

```
common/                          shared code: HTTP with retries, atomic bronze writes
infra/modules/azure-data-platform reusable Terraform module (one resource group per pipeline)
pipelines/<name>/                one folder per pipeline, identical structure
scripts/check_all.sh             every check, same locally and in CI
```

## Run it

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
python pipelines/<name>/run.py      # extract + dbt build for one pipeline
bash scripts/check_all.sh           # tests, dbt build on fixtures, terraform validate
```

## Cloud and cost

The Azure platform (data lake, Databricks workspace, Data Factory) is a single Terraform
module reused by every pipeline. It is validated in CI on every push; deployment is a manual,
approved step (`terraform apply`), and `terraform destroy` removes the whole resource group.
Databricks runs on job clusters that start for a run and stop afterwards.
