# Housing sales by territory

**Question:** where are home sales growing, new vs second-hand?

## In 30 seconds

- 85,680 territory-month-type rows (72 territories, 5 housing types, January 2007 to October 2026)
  from INE table 6150, modelled into a star schema with dbt on DuckDB.
- Spain, 2019 to 2025: new housing sales grew 66.0% (92,946 to 154,332), second-hand 35.1%
  (412,521 to 557,211).
- Technique: an incremental dbt model with a 6-month lookback window that absorbs late INE
  revisions, proven idempotent by a test.
- 71 dbt nodes (63 data tests), pytest and `terraform validate` run on every push.

## Findings

| Finding | Number |
|---|---|
| Spain, total sales | 505,467 (2019) → 711,543 (2025), 2020: -16.9%, 2021: +34.8% |
| Spain, new vs second-hand, 2019 → 2025 | new +66.0%, second-hand +35.1% |
| Regions where new housing grew most, 2019 → 2025 | Melilla +169.1%, Murcia +133.9%, Andalucía +105.5% |
| Regions where second-hand grew most | Asturias +94.9%, Castilla y León +75.0%, Castilla-La Mancha +72.5% (Ceuta +68.9% on small counts) |
| Weakest regions | Balears: new +17.1%, second-hand +2.7%; Madrid: new +5.0%, second-hand +16.7% |
| Share of new housing in Spain | 50.4% (2008) → 18.4% (2019) → 21.7% (2025) |
| Spain, January-October | 431,713 (2019) → 599,334 (2025) → 564,920 (2026): +30.9% on 2019, -5.7% on 2025 |
| Seasonality | December is the weakest month (7.1% of the yearly total, average of 2015-2019 and 2022-2025) |

New housing fell from half of all sales in 2008 to about a fifth since 2015, so national growth
is driven mostly by the second-hand market in absolute terms, while new housing grows faster in
percentage terms from a small base.

## Source

| | |
|---|---|
| Source | INE (Spanish National Statistics Institute), *Transmisiones de derechos de la propiedad*, table 6150: housing transactions |
| License | INE open data (reuse allowed citing the INE as the source) |
| Endpoint | `https://servicios.ine.es/wstempus/csv/ES/DATOS_TABLA/6150` (tab-separated, no key) |
| Coverage | January 2007 → October 2026 (238 months), national, 19 regions and 52 provinces |
| Bronze | one file per year, `data/housing_sales/bronze/year=YYYY/housing_sales.csv` (20 files, 85,680 rows) |
| Grain (staging) | one territory, housing type and month: 85,680 rows, 72 territories, 5 housing types |
| Grain (silver) | `slv_housing_sales_monthly`: one territory, housing type and month (85,680 rows); `slv_territories`: one territory (72 rows: Spain, 19 regions, 52 provinces) |

## Architecture

```
INE Tempus CSV (whole table, ~6 MB) ──► extract.py ──► bronze/year=YYYY/housing_sales.csv
                                        3 retries, a year is rewritten only if it changed
                                             │
                                             ▼
                                        dbt staging: stg_housing_sales (renamed, text kept)
                                             ▼
                                        dbt silver:  slv_housing_sales_monthly (typed, flagged)
                                                     slv_territories (one row per territory)
                                             ▼
                                        dbt gold:    dim_date, dim_territory, dim_housing_type
                                                     fct_housing_sales_monthly (incremental merge)
                                                     fct_housing_sales_yearly
                                             ▼
                                        analyses: new vs second-hand, share of new, seasonality
```

## Notes on the source

- The endpoint ignores date filters and always returns the whole table (about 6 MB), so the
  extract downloads it once and splits it by year. A year file is only rewritten when its
  content changed, because the INE revises the latest months.
- Housing types in the file: total, new, second-hand (`usada`), free-market (`libre`) and
  protected (`protegida`). Total can be split by age (new / second-hand) or by regime
  (free / protected), so the types are not additive across both splits.
- Values are written with dots as thousands separators (`54.548`) and kept as text in bronze
  and staging.
- The extract validates the header, the number of columns and the period format of every row,
  and exits with code 1 if the layout changes.

## Data-quality decisions (silver)

Profiled on the full table (85,680 rows, January 2007 → October 2026). Nothing is dropped:
every issue is flagged in a column and covered by a test.

| Finding | Decision |
|---|---|
| No missing or censored values: every row has a number | Parsed to `bigint` by removing the dots (`54.548` → 54548). `is_unparseable` would flag a failure and a test requires it to be false, so a layout change fails the build instead of dropping rows. |
| 117 genuine zeros (70 protected, 41 new, 2 each of total, second-hand and free), in 10 territories | Kept as 0 and flagged `is_zero`. A zero is a real count, not a missing value. |
| Two splits of the total: new + second-hand and free + protected | `housing_split` says which split a type belongs to (`age`, `regime`, `all`). A test proves both splits add up exactly to the total in every territory and month (0 differences). |
| Territory labels carry a code (`01 Andalucía`) and codes repeat across levels (region 01 is Andalucía, province 01 is Araba/Álava) | `territory_key` = level + code (`region-01`, `province-01`). `slv_territories` has 72 rows. |
| Nine single-province regions (Asturias, Balears, Cantabria, Madrid, Murcia, Navarra, La Rioja, Ceuta, Melilla) are published as region and as province | Both rows are kept; `is_single_province_region` marks them so gold can avoid double counting. |
| Provinces should add up to their region and to Spain | Tested for every housing type and month: 0 differences across 238 months. |
| Plausible range | A test fails if a monthly count is negative or above 150,000 (the national maximum is 83,713, January 2007). |

## Gold layer (star schema)

| Model | Grain | Rows |
|---|---|---|
| `dim_date` | one calendar month | 238 |
| `dim_territory` | one territory (Spain, region or province); `is_additive_level` true for provinces only | 72 |
| `dim_housing_type` | one housing type and its split (all, age, regime) | 5 |
| `fct_housing_sales_monthly` | one territory, housing type and month (incremental) | 85,680 |
| `fct_housing_sales_yearly` | one territory and calendar year, new vs second-hand and year-on-year growth | 1,440 |

### Technique: incremental merge with a lookback window

The INE revises recent months, so `fct_housing_sales_monthly` is incremental with
`unique_key = observation_key`. Each run reprocesses every month from 6 months
(`lookback_months`) before the newest loaded month and merges by key (existing rows are
replaced, new months added); older months are not touched, and `--full-refresh` rebuilds all.
`tests/test_incremental.py` proves it on the fixture: a second run gives an identical table,
a revised value inside the window is merged without adding rows, and a revision outside the
window is only picked up by a full refresh.

### Gold tests

Relationships from both facts to every dimension, a join-inflation check (facts keep the rows
of silver and of their dimensions), reconciliation of gold totals with silver, and yearly
totals equal to the sum of the monthly rows.

### Analyses (`dbt/analyses`)

Run on the full data (to October 2026), regions only, complete years only:

1. New vs second-hand change by region, 2019 → 2025. Spain: new +66.0%, second-hand +35.1%.
2. Share of new housing in Spain: 50.4% in 2008, 18.4% in 2019, 21.7% in 2025.
3. Seasonality: December is the weakest month (7.1% of the yearly total on average).

## Cloud (Terraform on Azure)

`infra/main.tf` calls the shared module `infra/modules/azure-data-platform` (resource group,
ADLS Gen2 with bronze/silver/gold, Databricks, Data Factory) and adds a Data Factory pipeline
that runs the notebook on a job cluster, with a monthly trigger (day 28, 06:00 UTC) and 3
retries 15 minutes apart. Retries are safe because the extract and the incremental merge are
idempotent. It is validated in CI (`terraform fmt` and `validate`) and never applied from CI.
Design and cost controls: [ADR 0001](docs/adr/0001-cloud-design.md).

## How to run

```bash
pip install -r requirements.txt
python pipelines/housing_sales/run.py     # extract to bronze + dbt build
pytest pipelines/housing_sales            # unit tests, no network
```

## Tests

`dbt build` runs 63 data tests on staging, silver and gold (71 nodes in total): `unique`,
`not_null`, `accepted_values`, `relationships` and seven singular tests in `dbt/tests`,
including the join-inflation check, the split and hierarchy reconciliations and the
reconciliation of gold against silver. A failing test stops the run with exit code 1, so bad
data never reaches gold. pytest covers the extract with no network access and the incremental
behaviour on the fixture, and `terraform validate` checks the infrastructure. The same
`scripts/check_all.sh` runs locally and in GitHub Actions.

## Known limitations

- The incremental window is 6 months: a revision older than that needs `--full-refresh`.
- Counts are transactions registered by INE, not prices: the pipeline says nothing about
  affordability.
- Small territories (Ceuta, Melilla) have counts in the tens or hundreds, so percentage changes
  there are volatile.
- Terraform is validated in CI but never applied: no cloud resources have been deployed.
- 2020 and 2021 are distorted by COVID, so trend comparisons use 2019 and 2025.

## Decisions

- [ADR 0001](docs/adr/0001-cloud-design.md): cloud design and cost controls.
- [ADR 0002](docs/adr/0002-incremental-merge-with-lookback.md): incremental fact with a lookback window.
- [ADR 0003](docs/adr/0003-territory-keys-and-split-types.md): territory keys and the two housing-type splits.
