# Registered unemployment by municipality

**Question:** where does registered unemployment fall fastest in Spain, and which sectors and
age groups drive it?

| | |
|---|---|
| Source | SEPE (Spanish Public Employment Service), *Paro registrado por municipios*, one CSV per year |
| License | Spanish public sector open data (reuse allowed with attribution) |
| Coverage | January 2019 → latest published month, 8,135 municipalities |
| Grain (staging, silver) | one municipality and month |
| Grain (municipality reference) | one municipality |

## Pipeline

```
SEPE yearly CSV ──► extract.py ──► bronze/year=YYYY/registered_unemployment.csv
                    past years once, current year every run (idempotent)
                         │
                         ▼
                    dbt staging: stg_registered_unemployment (renamed, source file kept)
                         ▼
                    dbt silver:  slv_unemployment_monthly (typed, flagged, deduplicated)
                                 slv_municipalities (one row per municipality)
```

Status: stage 2 of 5 (silver). Gold, cloud and findings follow.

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

## Tests

`dbt build` runs 25 data tests on the silver layer: `unique`, `not_null`, `accepted_values`,
`relationships` and four singular tests in `dbt/tests`. The same build runs in CI on the
committed fixture.
