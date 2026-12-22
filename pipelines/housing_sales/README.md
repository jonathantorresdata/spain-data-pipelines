# Housing sales by territory

**Question:** where are home sales growing, new vs second-hand?

> Work in progress: stages 1 (extract and bronze), 2 (silver), 3 (gold) and 4 (cloud) are done. The
> final findings follow in the next stage.

**Technique:** incremental dbt model with late-arriving data (merge with a lookback window).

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
