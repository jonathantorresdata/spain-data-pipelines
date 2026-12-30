# ADR 0003 — Keys, repeated rows and the unknown station member

- Status: accepted
- Date: 2026-12-30

## Context

Three properties of the source shape the silver and gold layers:

- 108 station-network-band keys appear twice in the ridership file with different counts.
- 480 of the 769 ridership stations are missing from the Renfe station list: 743,639 of
  1,493,468 boarded passengers.
- Station codes have 4 or 5 digits in the ridership file and 5 in the station list, and 9
  stations serve two networks.

## Decision

- **Repeated keys are summed and flagged** (`source_rows`, `has_repeated_key`). The rows carry
  different counts, so they are not copies, and dropping one would lose passengers. A test
  proves silver equals staging in totals (1,493,468 boarded and alighted).
- **Codes are left-padded to 5 digits** so the join to the station list matches.
- **The network is part of the key**: the grain is station, network and half-hour band.
- **Missing stations point to an `unknown` member of `dim_station`** instead of being removed
  by an inner join. `in_station_list` stays false in silver. The 14,867 fact rows stay in
  every total.
- **Joins must not inflate rows:** `assert_gold_joins_do_not_inflate_rows` joins the fact to
  every dimension and requires the same count (23,384). `assert_gold_totals_match_silver` and
  `assert_boarded_equals_alighted_per_network` protect the totals.

## Consequences

- Any report by province or coordinates covers only the stations in the list; the `unknown`
  member makes that visible instead of hiding it. Analyses by network cover everything.
- Summed repeated keys may hide an upstream publishing problem; the flag keeps it traceable.

## Alternatives considered

- **Keep the larger of the two repeated rows:** arbitrary, loses passengers.
- **Inner join to the station list:** silently drops half the stations. Rejected.
- **Fill missing stations from another source:** not available without a new dependency.
