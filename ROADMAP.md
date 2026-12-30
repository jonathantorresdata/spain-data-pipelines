# Roadmap

One pipeline per week, five stages each (see [docs/pipeline-standard.md](docs/pipeline-standard.md)).
Sources are public Spanish open data that need no API key.

| # | Pipeline | Source | Question | Status |
|---|---|---|---|---|
| 1 | `unemployment` | SEPE — registered unemployment by municipality, monthly CSV | Where does unemployment fall fastest, and which sectors drive it? | done |
| 2 | `hotel_occupancy` | INE table 2074 — hotel travellers and overnight stays | How seasonal is tourism in each region, and is the season getting longer? | done |
| 3 | `housing_sales` | INE table 6150 — housing transactions | Where are home sales growing, new vs second-hand? | done. Technique: incremental dbt model with late-arriving data (merge with a lookback window) |
| 4 | `commuter_rail_ridership` | Renfe open data — commuter passengers by station and half-hour band, plus the station list | When and where do commuter trains fill up? Technique: dbt snapshot (SCD type 2) of the station list | done |
| 5 | `climate_capitals` | Open-Meteo archive — daily weather for provincial capitals | Which capitals warm fastest since 2000? | stage 0/5 |

Source notes:

- `rail_punctuality` was dropped on 2026-12-24: the Renfe punctuality dataset only holds the compensation-rules table (18 rows, no train observations), so it cannot answer a punctuality question. Its slot now runs `commuter_rail_ridership`.
- `climate_capitals` is kept for later; the Open-Meteo archive refused requests on 2026-12-24 (daily limit exceeded).

## Progress log

| Date | Pipeline | Stage | Summary |
|---|---|---|---|
| 2026-11-30 | unemployment | 1 | Yearly SEPE files to bronze (2019-2026, 756,372 rows, 8,135 municipalities); idempotent extract, staging model, CI fixture |
| 2026-12-01 | unemployment | 2 | Silver layer: 756,372 municipality-months typed and flagged, 89,854 censored totals kept as NULL with bounds, 8 renamed municipalities resolved; 25 dbt tests |
| 2026-12-02 | unemployment | 3 | Gold star schema: 3 dimensions and 2 facts (756,372 monthly rows, 8,320,092 segment rows), join-inflation test, 3 analyses (Andalusian provinces lead the 12-month fall, Jaén -13.1%); 63 dbt nodes pass |
| 2026-12-03 | unemployment | 4 | Azure deployment with Terraform: shared module + Data Factory pipeline on a job cluster, monthly trigger with retries; ADR 0001 on cloud design; `terraform validate` in CI |
| 2026-12-04 | unemployment | 5 | Delivery: full README with findings (national total 2,444,131 → 2,423,002; Jaén -13.1%), ADRs 0002 (censored values) and 0003 (star schema), root README updated; pipeline closed |
| 2026-12-07 | hotel_occupancy | 1 | INE table 2074 split into one bronze file per year (1999-2026, 140,280 rows, 420 series); idempotent extract, staging model, CI fixture |
| 2026-12-08 | hotel_occupancy | 2 | Silver layer: 140,280 series-months typed, 85 missing values flagged as NULL (COVID closures in 2020), 70 territories keyed by level and code, 24 inconsistent source totals flagged; 35 dbt nodes pass |
| 2026-12-09 | hotel_occupancy | 3 | Gold star schema: 3 dimensions and 2 facts (70,140 monthly rows, 1,960 territory-years), join-inflation and silver reconciliation tests, 3 analyses (Cantabria most seasonal at 20.3% of stays in the peak month, Balears 91.8% of stays from abroad); 74 dbt nodes pass |
| 2026-12-10 | hotel_occupancy | 4 | Azure deployment with Terraform: shared module + Data Factory pipeline on a job cluster, monthly trigger (day 28) with 3 retries for an endpoint that returned 503 during the build; ADR 0001 on cloud design and cost controls; `terraform validate` passes in CI |
| 2026-12-11 | hotel_occupancy | 5 | Delivery: full README with findings (Cantabria peak month 20.3% of yearly stays, Spain Jan-Oct stays 332,362,722 in 2026, +8.0% on 2019), ADRs 0002 (missing values) and 0003 (territory keys), root README updated; pipeline closed |
| 2026-12-14 | housing_sales | 1 | INE table 6150 split into one bronze file per year (2007-2026, 85,320 rows, 72 territories, 5 housing types); idempotent extract, staging model, CI fixture |
| 2026-12-18 | housing_sales | 2 | Silver layer: 85,680 territory-month-type rows typed (no missing values in the source), 117 real zeros flagged, splits by age and by regime proven to add up to the total, provinces reconcile to regions and Spain; 32 dbt tests pass |
| 2026-12-21 | housing_sales | 3 | Gold star schema: 3 dimensions and 2 facts (85,680 monthly rows with incremental merge and 6-month lookback, 1,440 territory-years), idempotency and late-revision test, 3 analyses (Spain new housing +66.0% vs second-hand +35.1% from 2019 to 2025); 71 dbt nodes pass |
| 2026-12-22 | housing_sales | 4 | Azure deployment with Terraform: shared module + Data Factory pipeline on a job cluster, monthly trigger (day 28) with 3 retries, safe because extract and incremental merge are idempotent; ADR 0001 on cloud design and cost controls; `terraform validate` passes in CI |
| 2026-12-23 | housing_sales | 5 | Delivery: full README with findings (Spain new housing +66.0% vs second-hand +35.1% from 2019 to 2025; January-October 2026 sales -5.7% on 2025), ADRs 0002 (incremental merge with lookback) and 0003 (territory keys and splits), root README updated; pipeline closed |
| 2026-12-24 | commuter_rail_ridership | 1 | Renfe commuter ridership split into one bronze file per network (18 networks, 23,492 rows, 769 stations) plus a dated copy of the station list (1,034 stations); idempotent extract, staging models, CI fixture; replaces rail_punctuality, whose source has no punctuality data |
| 2026-12-25 | commuter_rail_ridership | 2 | Silver layer: 23,492 source rows typed into 23,384 station-network-band rows (108 repeated keys summed and flagged, totals unchanged at 1,493,468), 480 of 769 stations missing from the station list flagged, 1,034 stations typed with a Spain flag; 42 dbt tests pass |
| 2026-12-28 | commuter_rail_ridership | 3 | Gold star schema: 3 dimensions and 2 facts (23,384 band rows, 778 station profiles), SCD type 2 snapshot of the station list proven by a history test, join-inflation and total-reconciliation tests, 3 analyses (morning peak holds 29.7% of boardings, Madrid-Atocha 47,102); 86 dbt nodes pass |
| 2026-12-29 | commuter_rail_ridership | 4 | Azure deployment with Terraform: shared module + Data Factory pipeline on a job cluster, weekly trigger (Monday) with 3 retries so dated station-list copies keep feeding the SCD type 2 history; ADR 0001 on cloud design and cost controls; `terraform validate` passes |
| 2026-12-30 | commuter_rail_ridership | 5 | Delivery: full README with findings (morning peak 29.7% of boardings, Madrid 60.8% of 1,493,468, 480 of 769 stations missing from the station list), ADRs 0002 (SCD type 2 snapshot) and 0003 (repeated keys and unknown station), root README updated; pipeline closed |
