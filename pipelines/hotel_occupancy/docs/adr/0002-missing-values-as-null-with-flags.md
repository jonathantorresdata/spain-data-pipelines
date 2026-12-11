# ADR 0002 — Missing values become NULL with flags

- Status: accepted
- Date: 2026-12-11

## Context

INE writes a missing value as `.` or as an empty string. The full table has 85 of them: 75
written as `.` and 10 as `""`. 42 fall in May 2020, 42 in June 2020 (COVID closures) and 1 in
December 2022, across 8 territories. A closed hotel and an unreported month are different
facts, and both are different from zero.

## Decision

- Keep the source text in staging. In silver the value becomes `NULL`, `is_missing = true`, and
  the original marker is kept in `missing_marker`.
- Gold carries `travellers_is_missing` and `overnight_stays_is_missing`, so a reader can tell a
  missing month from a real one.
- Rows are never dropped and missing values are never replaced by 0.
- A singular test (`assert_missing_flag_matches_value`) fails the build if a value is `NULL`
  without the flag, or has the flag with a value.
- Year-level seasonality only compares complete years (12 months reported), so a missing month
  cannot move a peak or a share.

## Consequences

- Sums ignore missing months; they never include an invented zero.
- 1,883 of 1,960 territory-years are complete; the rest are excluded from seasonality metrics
  and still visible in the fact.
- Consumers must read the flags.

## Alternatives considered

- **Replace by 0:** lowers totals and invents closures. Rejected.
- **Interpolate between neighbouring months:** invents data in a layer that should only clean.
- **Drop the rows:** the month would disappear from the calendar and hide the gap.
