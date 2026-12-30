# Commuter rail ridership

**Question:** when and where do commuter trains fill up?

## In 30 seconds

- 23,384 station-network-half-hour rows (769 stations, 18 Cercanías networks) from the Renfe
  open data portal, modelled into a star schema with dbt on DuckDB.
- The morning peak (06:00-09:29) holds 29.7% of boardings and the evening peak (16:00-19:59)
  24.9%. Madrid alone has 907,489 of 1,493,468 boardings (60.8%), Barcelona 369,477 (24.7%).
- Technique: a dbt snapshot (SCD type 2) of the station list, proven by a test that moves,
  renames, removes and adds stations in a second dated copy.
- 86 dbt nodes (75 data tests), pytest and `terraform validate` run on every push.

## Findings

| Finding | Number |
|---|---|
| Boardings = alightings across all networks | 1,493,468 each |
| Boardings by part of the day | midday 33.3%, morning peak 29.7%, evening peak 24.9%, evening 11.1%, night 1.0% |
| Networks by boardings | Madrid 907,489, Barcelona 369,477, Valencia 46,873 |
| Busiest station in the morning peak | Madrid-Atocha Cercanías, 47,102 boardings (173,414 over the whole day) |
| Strongest one-directional morning flow | Parla: 11,135 boarded against 1,227 alighted |
| Stations missing from the Renfe station list | 480 of 769, holding 743,639 boardings (49.8%) |
| Repeated source keys | 108, summed and flagged, totals unchanged |

Commuter demand is concentrated in two networks. In the morning peak the net flow (boarded
minus alighted, stations with at least 2,000 movements) is largest out of Parla (+9,908),
Móstoles (+6,018) and Fuenlabrada (+5,418), and largest into Madrid-Nuevos Ministerios
(-23,330), Madrid-Chamartín (-13,202) and Plaça de Catalunya (-10,970).

## Architecture

```
Renfe open data (CSV, no key)
  ridership: 18 networks        station list (changes over time)
        │                              │
        ▼ extract.py (3 retries, atomic writes, rewrite only if changed)
bronze/nucleo=<network>/ridership.csv      bronze/stations/snapshot_date=YYYY-MM-DD/stations.csv
        │                              │
        ▼ dbt staging (views)          ▼
stg_ridership                      stg_stations
        ▼ dbt silver                   ▼
silver_ridership                   silver_stations ──► silver_stations_latest
        │                              │
        │                              ▼ dbt snapshot (SCD type 2, check strategy)
        │                          snap_stations
        ▼ dbt gold (star schema)       ▼
fct_ridership_band, fct_station_profile ◄── dim_station (versions + unknown), dim_nucleo, dim_time_band
        ▼
analyses: morning peak, daily profile, origin vs destination stations
CI: pytest + dbt build on fixtures + terraform validate     Azure: Terraform module + Data Factory
```

## Source

| | |
|---|---|
| Publisher | Renfe open data portal (`data.renfe.com`) and the Renfe station file |
| License | Creative Commons Attribution 4.0 |
| Ridership | *Volumen de viajeros por franja horaria (estaciones de Cercanías)*: boarding and alighting passengers per station and half-hour band, 18 commuter networks, 23,492 rows. The file has no calendar date: it is a typical-day profile. |
| Stations | *Estaciones. Listado completo*: 1,034 stations with coordinates, province and flags. It changes over time. |
| Bronze | `nucleo=<network>/ridership.csv` (18 files) and `stations/snapshot_date=YYYY-MM-DD/stations.csv` (one dated copy per run) |

The original roadmap source for this slot (Renfe punctuality commitment) only publishes an
18-row table of compensation rules and no train observations, so it cannot answer a
punctuality question. See the roadmap for the decision.

## Silver layer

| Model | Grain | Rows |
|---|---|---|
| `silver_ridership` | station, network (nucleo) and half-hour band | 23,384 |
| `silver_stations` | station and dated copy of the station list | 1,034 per copy |

Data-quality decisions (nothing is dropped silently):

- **Repeated keys.** 108 station-network-band keys appear twice with different counts (for
  example Sevilla-Santa Justa, 06:30-07:00). They are not copies, so they are summed;
  `source_rows` and `has_repeated_key` record it, and a test proves the totals still match
  staging (1,493,468 boarded and 1,493,468 alighted).
- **Station codes.** Ridership codes have 4 or 5 digits; they are left-padded to 5 to match
  the station list.
- **Incomplete station list.** 480 of the 769 ridership stations are missing from the Renfe
  station list (743,639 of 1,493,468 boarded passengers, largest shares in Madrid, 406,060,
  and Barcelona, 257,415). They are kept and flagged with `in_station_list = false`, so a join to
  the stations never silently removes them.
- **Interchanges.** 9 stations belong to two networks, so the network is part of the key.
- **Foreign stations.** 13 stations in the list are outside Spain (France, Portugal) and are
  flagged with `is_in_spain`.
- **Tests.** 42 dbt tests pass on the real data and on the committed fixture: unique keys,
  accepted values, a plausible range for counts, boarded equals alighted per network, and
  silver totals equal to staging.

## Gold layer

Star schema: three dimensions and two facts. The profile has no calendar date, so there is no
date dimension; the time axis is the half-hour band.

| Model | Grain | Rows |
|---|---|---|
| `dim_station` | one version of one station (SCD type 2, from the snapshot) plus an `unknown` member | 1,035 |
| `dim_nucleo` | one commuter network | 18 |
| `dim_time_band` | one half-hour band (with `day_part`) | 41 |
| `fct_ridership_band` | station, network and half-hour band | 23,384 |
| `fct_station_profile` | station and network, whole typical day | 778 |

- **Stations missing from the list.** The facts join to the current version of each station.
  The 14,867 fact rows of stations that Renfe's list does not contain (743,639 of 1,493,468
  boarded passengers) point to the `unknown` member, so they stay in every total.
- **Checks.** A singular test proves that joining the fact to all dimensions keeps its row
  count, that the facts equal silver, and that passenger totals match silver exactly. Another
  proves that every station has exactly one current version and no overlapping versions.
- **Analyses** (`dbt/analyses`): busiest stations in the morning peak, daily profile by
  network, and origin versus destination stations. In the real data the morning peak
  (06:00-09:29) holds 29.7% of boardings and the evening peak (16:00-19:59) 24.9%; Madrid-Atocha
  Cercanías has the most morning boardings (47,102) and Parla the most one-directional flow
  (11,135 boarded against 1,227 alighted).

## Technique

A dbt snapshot (SCD type 2) of the station list: every extract keeps a dated copy of the
station file, and the snapshot records when a station's attributes change. The snapshot `snap_stations` reads the newest copy (`silver_stations_latest`) and uses the
`check` strategy on the station attributes, with the copy date as `dbt_valid_from`, so a new
version opens only when something really changed and rerunning on the same copy changes
nothing. `dim_station` exposes the versions with `valid_from`, `valid_to` and `is_current`.

`tests/test_snapshot.py` proves it on a temporary copy of the fixture: a second dated copy
where one station moves, one is renamed, one disappears and one appears gives exactly three
new rows, closes the old versions on the new date, leaves every other station untouched, and
a further build changes nothing. On the real data there is one copy so far (1,034 stations),
so history will only appear as new copies are collected.

## Cloud

`infra/main.tf` reuses the shared module `infra/modules/azure-data-platform` (data lake with
bronze/silver/gold, Databricks, Data Factory) and adds a Data Factory pipeline with a weekly
trigger (Monday 05:00 UTC, 3 retries). Weekly runs matter here: the station history only grows
when a dated copy of the station list is taken. Reruns are safe because the extract rewrites
only changed files and the snapshot opens a version only when an attribute changed. The
configuration is validated in CI (`terraform fmt` and `terraform validate`), never applied.
Design and cost controls: [ADR 0001](docs/adr/0001-cloud-design.md).

## Tests

`dbt build` runs 75 data tests on staging, silver, gold and the snapshot (86 nodes in total):
`unique`, `not_null`, `accepted_values`, `relationships`, and seven singular tests in
`dbt/tests`: boarded equals alighted per network, silver totals equal staging, gold totals
equal silver, joins do not inflate rows, plausible ranges, station coordinates inside Europe
and a consistent station history. A failing test stops the run with exit code 1, so bad data
never reaches gold. pytest covers the extract with no network and the snapshot behaviour on
the fixture. The same `scripts/check_all.sh` runs locally and in GitHub Actions.

## Known limitations

- The ridership file has no calendar date: it is a typical-day profile, so there is no trend,
  seasonality or date dimension.
- The Renfe station list lacks 480 of 769 ridership stations, so analyses by province or
  coordinates cover only part of the passengers (50.2% of boardings). Network-level results
  are complete.
- Station history is empty for now: there is a single dated copy (1,034 stations), so the
  SCD type 2 only shows change once more copies are collected by the weekly trigger.
- Repeated source keys (108) are summed on the assumption that they are partial counts; the
  source does not document them.
- Terraform is validated in CI but never applied: no cloud resources have been deployed.

## Decisions

- [ADR 0001](docs/adr/0001-cloud-design.md): cloud design and cost controls.
- [ADR 0002](docs/adr/0002-scd2-snapshot-of-the-station-list.md): SCD type 2 snapshot of the station list.
- [ADR 0003](docs/adr/0003-keys-repeated-rows-and-unknown-station.md): keys, repeated rows and the unknown station member.

## How to run

```bash
pip install -r requirements.txt
python pipelines/commuter_rail_ridership/run.py     # extract to bronze + dbt build
pytest pipelines/commuter_rail_ridership            # unit tests, no network
```
