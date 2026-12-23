# ADR 0002 — Incremental monthly fact with a lookback window

- Status: accepted
- Date: 2026-12-23

## Context

`fct_housing_sales_monthly` has 85,680 rows (238 months, 72 territories, 5 housing types).
The INE revises the most recent months after first publication, and the endpoint returns the
whole table on every call. A full rebuild is cheap at this size, but the pattern has to scale
to larger sources, and a late revision must never create duplicate rows or be missed.

## Decision

- The model is `incremental` with `unique_key = observation_key` (territory, housing type and
  month), so a merge replaces existing rows and adds new ones.
- Each run reprocesses every month from 6 months (`lookback_months`) before the newest loaded
  month. Older months are not touched.
- `--full-refresh` rebuilds the table and is the documented way to correct a revision older
  than the window.
- `tests/test_incremental.py` runs dbt on a copy of the fixture and checks three things: a
  second run gives an identical table, a revised value inside the window is merged with the
  same row count, and a revision outside the window is only picked up by a full refresh.

## Consequences

- Re-running the scheduler after a failure is safe: it cannot duplicate rows.
- A revision older than 6 months is invisible until a full refresh. The limit is explicit and
  tested, not accidental.
- The window is a variable, so it can be widened without changing the model.

## Alternatives considered

- **Full rebuild on every run:** simplest and correct at 85,680 rows, but it does not
  demonstrate or prepare the pattern for larger sources.
- **Append only new months:** misses revisions, which is the main risk of this source.
- **Delete and insert by month range:** equivalent result, but the merge by key states the
  grain of the fact directly and is checked by a `unique` test.
