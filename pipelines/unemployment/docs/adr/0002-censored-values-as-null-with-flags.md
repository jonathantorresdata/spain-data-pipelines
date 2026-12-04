# ADR 0002 — Censored values become NULL with flags

- Status: accepted
- Date: 2026-12-04

## Context

Since January 2022 SEPE publishes any count below 5 as the text `<5`. In the 2019-2026
extract this affects 89,854 rows of the total, and 364,429 rows (77.2% of rows since 2022)
have at least one censored count among the 12 count columns. The true value is between 1 and 4.

## Decision

- Keep the original text in staging. In silver, the value becomes `NULL` and a boolean
  `<column>_is_censored` records it.
- The total also gets `total_unemployed_min` (1) and `total_unemployed_max` (4) on censored
  rows. Gold adds a midpoint `total_unemployed_estimate` for convenience.
- Rows are never dropped and censored values are never replaced by 0.
- A singular test fails the build if `<5` appears before 2022, which would mean the parser or
  the source changed.

## Consequences

- Sums over several municipalities can be shown as a range. In October 2026 the visible total
  is 2,419,035 and the range is 2,420,622 to 2,425,383: censoring hides at most 0.26%.
- Segment-level analyses exclude censored cells (1,872 to 2,573 per sector in October 2026),
  so they are indicative. Every analysis states this.
- Consumers must read the flags; a plain `sum()` on the column ignores censored rows.

## Alternatives considered

- **Replace `<5` by 0:** biases every total downwards and hides the problem. Rejected.
- **Replace it by a fixed estimate (for example 2.5) in silver:** invents data in a layer that
  should only clean. The estimate lives in gold, labelled as an estimate.
- **Drop censored rows:** removes 77.2% of the rows since 2022 for at least one column. Rejected.
