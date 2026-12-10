# ADR 0001 — Cloud design for the hotel_occupancy pipeline

- Status: accepted
- Date: 2026-12-10

## Context

The pipeline runs locally with DuckDB and dbt. In the cloud it needs storage for the bronze,
silver and gold layers, a compute engine for dbt, a scheduler, and a way to create and remove
all of it without manual clicks or leftover cost.

The source has two traits that shape the design:

- INE publishes one new month at a time, but the table endpoint ignores date filters and always
  returns the whole table. Every run downloads the full table once.
- The endpoint is not always available: during this build it answered HTTP 503 for several
  minutes in a row, so a single failed attempt must not fail the whole run.

## Decision

1. **Reuse the shared module** `infra/modules/azure-data-platform`: one resource group with an
   ADLS Gen2 lake (containers `bronze`, `silver`, `gold`), Azure Databricks and Data Factory.
   `infra/main.tf` only adds the Data Factory pipeline and its trigger. The storage account name
   is derived from the pipeline name (`sthoteloccupancyjt`), so a new pipeline needs no manual
   naming.
2. **No keys between services.** Databricks reaches the lake through an Access Connector
   (managed identity) with the *Storage Blob Data Contributor* role; Data Factory calls
   Databricks with its own managed identity. Terraform authenticates with a service principal
   through `ARM_*` environment variables, never values in the code.
3. **Job cluster per run.** The linked service starts a small cluster for each run and stops it
   afterwards, so there is no idle compute. The activity has a two-hour timeout as a hard cap.
4. **Monthly schedule, day 28 at 06:00 UTC, three retries 15 minutes apart.** The data changes
   once a month, so a daily trigger would pay for compute that finds nothing new. Running late
   in the month leaves margin after the INE release, and the retries absorb temporary outages of
   the endpoint. The extract rewrites a year only when its content changed, so reruns are safe.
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

- Adding the next pipeline means a new `infra/main.tf` calling the same module.
- The pipeline notebook (`/Shared/hotel_occupancy/run_pipeline`) must be imported into the
  workspace after the first apply; Terraform owns the infrastructure, not the notebook code.

## Alternatives considered

- **Always-on interactive cluster:** simpler, but it costs money while idle. Rejected.
- **Daily trigger:** would hide an outage sooner, but the source is monthly. Rejected; retries
  cover the outage case.
- **Incremental download per year:** not possible, the endpoint ignores date filters.
