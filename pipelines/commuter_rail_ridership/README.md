# Commuter rail ridership

**Question:** when and where do commuter trains fill up?

> Stage 1 of 5 (extract + bronze). Findings, grain tables and the full architecture are added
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

## Technique

A dbt snapshot (SCD type 2) of the station list: every extract keeps a dated copy of the
station file, and the snapshot records when a station's attributes change. Built in stages 2-3.

## How to run

```bash
pip install -r requirements.txt
python pipelines/commuter_rail_ridership/run.py     # extract to bronze + dbt build
pytest pipelines/commuter_rail_ridership            # unit tests, no network
```
