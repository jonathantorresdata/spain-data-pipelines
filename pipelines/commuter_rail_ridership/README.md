# Commuter rail ridership

**Question:** when and where do commuter trains fill up?

> Stage 2 of 5 (silver). Findings, grain tables and the full architecture are added
> as the stages are delivered.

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

## Technique

A dbt snapshot (SCD type 2) of the station list: every extract keeps a dated copy of the
station file, and the snapshot records when a station's attributes change. Built in stages 2-3.

## How to run

```bash
pip install -r requirements.txt
python pipelines/commuter_rail_ridership/run.py     # extract to bronze + dbt build
pytest pipelines/commuter_rail_ridership            # unit tests, no network
```
