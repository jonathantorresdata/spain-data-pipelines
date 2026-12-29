# ADR 0001 — Cloud design for the commuter_rail_ridership pipeline

- Status: accepted
- Date: 2026-12-29

## Context

The pipeline runs locally with DuckDB and dbt. In the cloud it needs storage for the bronze,
silver and gold layers, a compute engine for dbt, a scheduler, and a way to create and remove
all of it without manual clicks or leftover cost.

The source and the technique shape the design:

- The ridership file is a typical-day profile with no calendar date. It is republished rarely,
  and the extract rewrites a network file only when its content changed.
- The station list changes over time. Each run stores a dated copy
  (`stations/snapshot_date=YYYY-MM-DD/`), and the dbt snapshot `snap_stations` (SCD type 2)
  opens a new version only when a station attribute changes. History therefore exists only
  if copies are taken regularly; a scheduler is part of the technique, not an extra.
- The snapshot is state: its table must survive between runs, so the gold schema cannot be
  rebuilt from bronze alone on a fresh cluster without the dated copies.

## Decision

1. **Reuse the shared module** `infra/modules/azure-data-platform`: one resource group with an
   ADLS Gen2 lake (containers `bronze`, `silver`, `gold`), Azure Databricks and Data Factory.
   `infra/main.tf` only adds the Data Factory pipeline and its trigger. The storage account
   name is derived from the pipeline name (`stcommuterrailridershipj`: the 24-character limit cuts the final `t`).
2. **No keys between services.** Databricks reaches the lake through an Access Connector
   (managed identity) with the *Storage Blob Data Contributor* role; Data Factory calls
   Databricks with its own managed identity. Terraform authenticates with a service principal
   through `ARM_*` environment variables, never values in the code.
3. **Job cluster per run.** The linked service starts a small cluster for each run and stops it
   afterwards, so there is no idle compute. The activity has a two-hour timeout as a hard cap.
4. **Weekly schedule, Monday 05:00 UTC, three retries 15 minutes apart.** A weekly copy of the
   station list gives a useful history resolution at the cost of one short run a week. Retries
   are safe because the extract only rewrites changed files, a second copy on the same date
   overwrites the first, and the snapshot adds a version only when an attribute changed.
5. **Keep the dated copies in the lake.** Bronze is the source of truth for the history: the
   dated station files are never deleted, so the snapshot can be rebuilt from them.
6. **Sweden Central.** It accepts new free-trial subscriptions and offers every service used.
   All resources share the region, so there is no cross-region transfer cost.

## Cost controls

- One resource group per pipeline: `terraform destroy` removes everything in one step.
- No always-on compute; the recurring cost is lake storage for a few MB of bronze files.
- One short run per week with a timeout, so a stuck run cannot bill for hours.
- Every resource carries the tags `project` and `owner` for cost tracking.
- Nothing is applied from CI: it runs `terraform fmt -check` and `terraform validate` without
  cloud credentials. The configuration is checked continuously and deployed only on purpose.

## Consequences

- The pipeline notebook (`/Shared/commuter_rail_ridership/run_pipeline`) must be imported into
  the workspace after the first apply; Terraform owns the infrastructure, not the notebook code.
- Terraform has only been validated, never applied: no cloud subscription is connected.
- Station history starts on the day of the first scheduled copy; changes before it are unknown.

## Alternatives considered

- **Monthly trigger:** cheaper, but changes between runs are merged into one version and dates
  lose precision. Rejected for a list that is the whole point of the snapshot.
- **Daily trigger:** the station list does not change that often. Rejected.
- **Always-on interactive cluster:** simpler, but it costs money while idle. Rejected.
