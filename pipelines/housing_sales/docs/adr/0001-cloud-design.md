# ADR 0001 — Cloud design for the housing_sales pipeline

- Status: accepted
- Date: 2026-12-22

## Context

The pipeline runs locally with DuckDB and dbt. In the cloud it needs storage for the bronze,
silver and gold layers, a compute engine for dbt, a scheduler, and a way to create and remove
all of it without manual clicks or leftover cost.

The source and the technique shape the design:

- INE publishes housing transactions monthly and revises the most recent months. The endpoint
  ignores date filters and always returns the whole table (about 6 MB), so every run downloads
  it once and rewrites only the yearly bronze files whose content changed.
- `fct_housing_sales_monthly` is an incremental model: each run reprocesses the last 6 months
  (`lookback_months`) and merges them by `observation_key`. The scheduler must therefore be safe
  to re-run, and a late revision inside the window must never create duplicate rows.
- The endpoint is not always available, so a single failed attempt must not fail the run.

## Decision

1. **Reuse the shared module** `infra/modules/azure-data-platform`: one resource group with an
   ADLS Gen2 lake (containers `bronze`, `silver`, `gold`), Azure Databricks and Data Factory.
   `infra/main.tf` only adds the Data Factory pipeline and its trigger. The storage account name
   is derived from the pipeline name (`sthousingsalesjt`).
2. **No keys between services.** Databricks reaches the lake through an Access Connector
   (managed identity) with the *Storage Blob Data Contributor* role; Data Factory calls
   Databricks with its own managed identity. Terraform authenticates with a service principal
   through `ARM_*` environment variables, never values in the code.
3. **Job cluster per run.** The linked service starts a small cluster for each run and stops it
   afterwards, so there is no idle compute. The activity has a two-hour timeout as a hard cap.
4. **Monthly schedule, day 28 at 06:00 UTC, three retries 15 minutes apart.** The data changes
   once a month, so a daily trigger would pay for compute that finds nothing new. Retries are
   safe because both the extract (rewrite only on change) and the incremental merge (replace by
   key inside the lookback window) are idempotent.
5. **Sweden Central.** It accepts new free-trial subscriptions and offers every service used.
   All resources share the region, so there is no cross-region transfer cost.

## Cost controls

- One resource group per pipeline: `terraform destroy` removes everything in one step.
- No always-on compute; the only recurring cost is lake storage for a few MB of bronze files.
- One run per month with a timeout, so a stuck run cannot bill for hours.
- Every resource carries the tags `project` and `owner` for cost tracking.
- Nothing is applied from CI: it runs `terraform fmt -check` and `terraform validate` without
  cloud credentials. The configuration is checked continuously and deployed only on purpose.

## Consequences

- The pipeline notebook (`/Shared/housing_sales/run_pipeline`) must be imported into the
  workspace after the first apply; Terraform owns the infrastructure, not the notebook code.
- Revisions older than 6 months are only picked up by a full refresh of the fact; this is a
  deliberate trade-off between run time and completeness, documented in the pipeline README.

## Alternatives considered

- **Always-on interactive cluster:** simpler, but it costs money while idle. Rejected.
- **Daily trigger:** the source is monthly. Rejected; retries cover the outage case.
- **Full rebuild of the fact every run:** simpler, but it throws away the incremental design and
  grows linearly with history. Rejected.
