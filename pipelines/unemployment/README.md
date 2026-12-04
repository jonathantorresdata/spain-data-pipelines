# Registered unemployment by municipality

**Question:** where does registered unemployment fall fastest in Spain, and which sectors and
age groups drive it?

## In 30 seconds

- 756,372 municipality-months (8,135 municipalities, January 2019 to October 2026) loaded from
  SEPE open data, cleaned and modelled into a star schema with dbt on DuckDB.
- Registered unemployment fell from a peak of 4,008,789 (February 2021) to 2,423,002 (October 2026).
- The 12-month fall is led by Andalusian provinces: Jaén -13.1%, Córdoba -12.9%, Cádiz -12.8%.
- 63 dbt nodes (55 data tests), pytest and `terraform validate` run on every push.

## Findings

Comparing October 2026 with October 2025 (national totals use the midpoint of censored values).

| Finding | Number |
|---|---|
| National registered unemployment | 2,444,131 → 2,423,002 |
| Largest provincial falls | Jaén -13.1%, Córdoba -12.9%, Cádiz -12.8%, Huelva -11.9%, Málaga -10.1% |
| Services | -44,027 (-2.5%) |
| Construction | -9,087 (-5.4%) |
| Agriculture | -5,249 (-7.3%) |
| People with no previous job | +42,298 (+18.6%) |
| Women aged 45 and over, share of the unemployed, October 2021 → October 2026 | 31.4% → 34.7% |

Seasonality matters when reading any monthly change: in 2026 the total went from 2,292,407
in June to 2,423,002 in October (+130,595) with no change in trend, which is why every
comparison uses the same month of different years.

**Question:** where does registered unemployment fall fastest in Spain, and which sectors and
age groups drive it?

| | |
|---|---|
| Source | SEPE (Spanish Public Employment Service), *Paro registrado por municipios*, one CSV per year |
| License | Spanish public sector open data (reuse allowed with attribution) |
| Coverage | January 2019 → latest published month, 8,135 municipalities |
| Grain (staging, silver) | one municipality and month |
| Grain (municipality reference) | one municipality |
| Grain (gold facts) | municipality and month; municipality, month and segment |

## Architecture

```
SEPE yearly CSV ──► extract.py ──► bronze/year=YYYY/registered_unemployment.csv
                    past years once, current year every run (idempotent)
                         │
                         ▼
                    dbt staging: stg_registered_unemployment (renamed, source file kept)
                         ▼
                    dbt silver:  slv_unemployment_monthly (typed, flagged, deduplicated)
                                 slv_municipalities (one row per municipality)
                         ▼
                    dbt gold:    dim_date, dim_municipality, dim_segment
                                 fct_unemployment_monthly, fct_unemployment_segment
```

## Run

```bash
python pipelines/unemployment/run.py          # extract + dbt build
python pipelines/unemployment/extract.py --force   # download every year again
```

## Notes on the source

- Files are Latin-1 encoded, with a title line before the header.
- Since 2022 small values are published as `<5` for confidentiality (89,854 rows of total
  unemployment in the 2019-2026 extract); they are kept as text in staging and handled in silver.

## Data-quality decisions (silver)

Profiled on the full 2019-2026 extract (756,372 rows, 93 months, 8,135 municipalities).

| Finding | Decision |
|---|---|
| Since January 2022 any count below 5 is published as `<5`. It affects 89,854 rows of the total, and 364,429 rows (77.2% of rows since 2022) have at least one censored count among the 12 columns. | The value becomes `NULL` and a boolean `<column>_is_censored` records it. Rows are never dropped and never replaced by 0. The total also gets `total_unemployed_min` (1) and `total_unemployed_max` (4) for censored rows, so sums can be shown as a range. |
| In October 2026 the visible totals add up to 2,419,035; including the censored rows the national total lies between 2,420,622 and 2,425,383. | Censoring hides at most 6,348 people (0.26%) at national level, so national and provincial trends are safe. Municipality-level analysis must use the flags. |
| `<5` never appears before 2022. | Singular test `assert_censoring_only_since_2022` fails if it does, which would mean the parsing or the source changed. |
| No duplicate municipality and month pairs in the source. | The model still keeps one row per key (latest file wins) so a future duplicate cannot inflate counts; the `unique` test on `municipality_month_key` would catch a failure of that logic. |
| When no count in a row is censored, the six sex/age groups and the five sector groups each add up exactly to the total (391,943 rows checked, 0 differences). | Singular test `assert_parts_add_up_to_total` enforces it on every build. |
| 8 municipalities were renamed during the period (for example `Guadiana` and `Guadiana del Caudillo` share code 06903). | `slv_municipalities` keeps the name from the latest month and `was_renamed = true`. Code, not name, is the join key. |
| 71 of 93 months have fewer than 8,135 rows (municipalities that did not exist yet or had no data). | Not an error: no rows are invented. The relationship test guarantees every fact row has a municipality. |
| Municipality code prefix always equals the province code. | Singular test `assert_province_matches_municipality_prefix`. |

## Gold: star schema

| Model | Grain (one row is...) | Rows |
|---|---|---|
| `dim_date` | a calendar month | 94 |
| `dim_municipality` | a municipality | 8,135 |
| `dim_segment` | a population segment (6 sex/age groups, 5 sectors) | 11 |
| `fct_unemployment_monthly` | a municipality and month | 756,372 |
| `fct_unemployment_segment` | a municipality, month and segment | 8,320,092 |

Design decisions:

- Two facts at two grains: the monthly total is the common case; the segment fact is the
  unpivoted version so any segment can be sliced with one join. `segment_type` separates the
  sex/age breakdown from the sector breakdown: both add up to the same total, so adding them
  together would double count.
- Censoring is preserved: the monthly fact exposes `total_unemployed_min`, `_max` and a
  midpoint `total_unemployed_estimate`; the segment fact keeps `unemployed = NULL` plus `is_censored`.
- `assert_gold_joins_do_not_inflate_rows` joins each fact to all of its dimensions and checks the
  row count equals the fact and matches silver (and 11 x silver for the segment fact).
- `assert_segment_totals_match_monthly` checks that the segments of each type add up to the
  monthly total on uncensored rows.

### Business questions (`dbt/analyses`)

Run on the 2019-2026 extract, comparing October 2026 with October 2025.

1. **Provinces with the largest fall** (`01_provinces_fastest_fall.sql`): Jaén (-13.1%),
   Córdoba (-12.9%), Cádiz (-12.8%), Huelva (-11.9%) and Málaga (-10.1%), all in Andalusia.
   National total (midpoint estimate): 2,444,131 → 2,423,002.
2. **Sectors** (`02_sectors_drive_the_change.sql`): services fell by 44,027 (-2.5%), construction
   by 9,087 (-5.4%), industry by 5,628 and agriculture by 5,249 (-7.3%), while people with no previous job
   rose by 42,298 (+18.6%). Censored cells (about 1,900-2,600 per sector in the latest month)
   are excluded from these sums, so they are indicative.
3. **Sex and age** (`03_sex_and_age_trend.sql`): women aged 45 and over went from 31.4% to 34.7%
   of the unemployed in five years; women 25-44 fell from 23.9% to 21.5%.

## Cloud (Azure, Terraform)

[`infra/main.tf`](infra/main.tf) calls the shared module
[`infra/modules/azure-data-platform`](../../infra/modules/azure-data-platform) and adds a Data Factory
pipeline that runs the pipeline notebook on a job cluster, triggered monthly (day 6, 06:00 UTC).

```
Data Factory (monthly trigger, 2 retries)
   └─> Databricks job cluster ──> extract.py ──> ADLS bronze
                                  dbt build  ──> silver ──> gold
          (managed identity + RBAC, no keys)
```

Design and alternatives: [ADR 0001](docs/adr/0001-cloud-design.md). CI validates the configuration on every
push; it is deployed only on purpose (`terraform apply`) and removed with `terraform destroy`.

## Tests

`dbt build` runs 55 data tests on silver and gold (63 nodes in total): `unique`, `not_null`,
`accepted_values`, `relationships` and six singular tests in `dbt/tests`. A failing test stops
the run with exit code 1, so bad data never reaches gold. pytest covers the extract with no
network access, and `terraform validate` checks the infrastructure. The same
`scripts/check_all.sh` runs locally and in GitHub Actions, on a small committed fixture.

## Decisions

- [ADR 0001](docs/adr/0001-cloud-design.md): cloud design and cost controls.
- [ADR 0002](docs/adr/0002-censored-values-as-null-with-flags.md): censored values become NULL with flags.
- [ADR 0003](docs/adr/0003-star-schema-two-grains.md): star schema with two fact tables.

## Limits

- Municipality-level figures are affected by censoring (values below 5 since 2022); use the flags.
- Registered unemployment is an administrative count, not the survey-based unemployment rate.
