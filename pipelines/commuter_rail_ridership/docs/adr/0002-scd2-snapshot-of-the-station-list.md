# ADR 0002 — SCD type 2 snapshot of the station list

- Status: accepted
- Date: 2026-12-30

## Context

Renfe publishes the station list as a single file with no history. Stations get renamed, move
(coordinates are corrected), or appear and disappear. The ridership facts must be able to say
which version of a station they were measured against, and the pipeline must not lose the
previous version when the file changes.

## Decision

- Each extract writes a dated copy of the list to `stations/snapshot_date=YYYY-MM-DD/` in
  bronze. A copy is never overwritten by a different day, so bronze keeps the full history.
- `silver_stations_latest` exposes the newest copy. The dbt snapshot `snap_stations` reads it
  with the `check` strategy over the station attributes (name, coordinates, address, province, country, flags)
  and takes the copy date as `dbt_valid_from`, not the run date, so a replay of an old copy
  gives the same history.
- `dim_station` exposes `valid_from`, `valid_to` and `is_current`, plus an `unknown` member
  for facts whose station is not in the list.
- `tests/test_snapshot.py` builds a second dated copy where one station moves, one is renamed,
  one disappears and one appears, and asserts exactly three new rows, closed old versions and
  no change on a further build. `assert_station_history_is_consistent` checks on every build
  that each station has one current version and no overlapping validity intervals.

## Consequences

- Rerunning on the same copy changes nothing, so scheduler retries are safe.
- On the real data there is one copy so far (1,034 stations, 1,034 snapshot rows), so no
  change history exists yet. The weekly trigger in `infra/main.tf` exists to create it.
- The snapshot table is state: it cannot be rebuilt from a single bronze copy, only from all
  dated copies in order.

## Alternatives considered

- **Overwrite the dimension on every run (SCD type 1):** simpler, but loses what a station
  looked like before. Rejected.
- **Hash and compare in custom SQL:** reimplements what the dbt snapshot already provides and
  tests.
- **Run date as `valid_from`:** makes history depend on when the job ran. Rejected.
