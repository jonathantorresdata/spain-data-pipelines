# ADR 0003 — Star schema with two fact tables

- Status: accepted
- Date: 2026-12-04

## Context

The source is wide: one row per municipality and month with 12 count columns (total, six
sex/age groups, five sectors). The questions need both the total and the breakdowns.

## Decision

- `fct_unemployment_monthly`: one row per municipality and month (756,372 rows).
- `fct_unemployment_segment`: the same data unpivoted, one row per municipality, month and
  segment (8,320,092 rows = 756,372 x 11).
- Dimensions: `dim_date` (94 months), `dim_municipality` (8,135), `dim_segment` (11).
- `segment_type` separates the sex/age breakdown from the sector breakdown. Both add up to the
  same total, so adding them together would count every person twice.
- Joins use the municipality code, never the name (8 municipalities were renamed).
- Two singular tests protect the model: `assert_gold_joins_do_not_inflate_rows` and
  `assert_segment_totals_match_monthly`.

## Consequences

- The common question (total by province and month) reads the small fact; breakdowns read the
  large one with a single join to `dim_segment`.
- Adding a new segment means a new row in `dim_segment`, not a new column in every query.
- The segment fact is about 11 times larger. On DuckDB and Databricks that is cheap, and it
  keeps the analysis SQL simple.

## Alternatives considered

- **Only the wide table:** every new breakdown means editing every query. Rejected.
- **Only the unpivoted fact:** the most frequent question would scan 11 times more rows than needed.
