# ADR 0001 — Cloud design for the unemployment pipeline

- Status: accepted
- Date: 2026-12-03

## Context

The pipeline runs locally with DuckDB and dbt. In the cloud it needs: storage for the
bronze/silver/gold layers, a compute engine for dbt, a scheduler, and a way to create and
remove all of it without manual clicks or leftover cost. The source (SEPE) publishes one new
month at a time, at the start of the following month.

## Decision

1. **Reuse the shared module** `infra/modules/azure-data-platform`: one resource group with an
   ADLS Gen2 lake (containers `bronze`, `silver`, `gold`), Azure Databricks and Data Factory.
   The pipeline's `infra/main.tf` only adds what is specific to it.
2. **No keys between services.** Databricks reaches the lake through an Access Connector
   (managed identity) with the *Storage Blob Data Contributor* role; Data Factory calls
   Databricks with its own managed identity. Terraform authenticates with a service principal
   through `ARM_*` environment variables, never values in the code.
3. **Job cluster per run.** The Data Factory linked service starts a small cluster for each
   run and stops it afterwards, so there is no idle compute.
4. **Monthly schedule, day 6 at 06:00 UTC.** The data changes once a month; a daily schedule
   would spend compute for nothing. Two retries 10 minutes apart cover a late publication.
   The extract is idempotent, so a rerun or a manual backfill is harmless.
5. **Sweden Central.** It accepts new free-trial subscriptions and offers every service used.
   All resources share the region, so there is no cross-region transfer cost.

## Consequences

- `terraform apply` builds the whole platform; `terraform destroy` removes it in one step
  (everything is in one resource group).
- CI runs `terraform fmt -check` and `terraform validate` on every push, with no cloud
  credentials. The configuration is checked continuously but only deployed on purpose.
- Adding the next pipeline means a new `infra/main.tf` that calls the same module.

## Alternatives considered

- **Always-on interactive cluster:** simpler, but it costs money while idle. Rejected.
- **Storage account keys in Databricks:** works, but a leaked key gives full access.
  Rejected in favour of managed identities and RBAC.
- **Daily trigger:** matches other pipelines, but the source is monthly. Rejected.
