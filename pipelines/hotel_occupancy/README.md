# Hotel occupancy by region

**Question:** how seasonal is tourism in each region, and is the season getting longer?

## In 30 seconds

- 140,280 series-months (420 series, 70 territories, January 1999 to October 2026) from INE table 2074,
  cleaned and modelled into a star schema with dbt on DuckDB.
- Cantabria has the sharpest season: its busiest month holds 20.3% of the year's overnight stays
  (2012-2019 mean). Madrid is the flattest at 9.6%.
- The season is not getting longer: most regions move by less than one high-season month.
- 74 dbt nodes (66 data tests), pytest and `terraform validate` run on every push.

## Findings

| Finding | Number |
|---|---|
| Most seasonal regions (busiest month share of yearly stays, 2012-2019) | Cantabria 20.3%, Asturias 19.9%, Balears 19.1% |
| Flattest regions | Madrid 9.6%, Canarias 10.0%, Castilla-La Mancha 10.4% |
| Typical peak month | August in 18 of 19 regions; October in Madrid |
| Spain, peak month share of yearly stays | 13.72% (2019) → 13.15% (2025), peak in August in both years |
| Change in high-season months, 2012-2019 vs 2022-2025 | Ceuta +0.88, Melilla and Castilla-La Mancha +0.63, Balears 5.5 → 6.0, Castilla y León -0.63 |
| Share of overnight stays from abroad, 2025 | Balears 91.8%, Canarias 87.2%, Castilla-La Mancha 17.0% |
| Longest average stay, 2025 | Canarias 6.44 nights, Balears 5.09; shortest Castilla y León 1.67 |
| Spain, overnight stays January-October | 307,689,456 (2019) → 327,482,963 (2025) → 332,362,722 (2026): +8.0% on 2019, +1.5% on 2025 |

The monthly average hides the season: in a region with a sharp peak, one month carries about
a fifth of the year, so capacity and staffing planning depends on the peak, not on the mean.

| | |
|---|---|
| Source | INE (Spanish National Statistics Institute), *Encuesta de ocupación hotelera*, table 2074: hotel travellers and overnight stays |
| License | INE open data (reuse allowed citing the INE as the source) |
| Coverage | January 1999 → latest published month (October 2026), national, 19 regions and 50 provinces |
| Grain (staging) | one series (territory, measure, residence) and month: 140,280 rows, 420 series |
| Grain (silver) | `slv_hotel_occupancy_monthly`: one territory, measure, residence group and month (140,280 rows); `slv_territories`: one territory (70 rows: Spain, 19 regions, 50 provinces) |
| Grain (gold) | see the star schema below |

## Architecture

```
INE Tempus CSV (whole table, 13 MB) ──► extract.py ──► bronze/year=YYYY/hotel_occupancy.csv
                                        3 retries, a year is rewritten only if it changed
                                             │
                                             ▼
                                        dbt staging: stg_hotel_occupancy (renamed, text kept)
                                             ▼
                                        dbt silver:  slv_hotel_occupancy_monthly (typed, flagged)
                                                     slv_territories (one row per territory)
                                             ▼
                                        dbt gold:    dim_date, dim_territory, dim_residence
                                                     fct_hotel_monthly, fct_seasonality_yearly
                                             ▼
                                        analyses: seasonality, season length, foreign share
```

## Notes on the source

- The Tempus CSV endpoint ignores date filters and always returns the whole table (13 MB),
  so the extract downloads it once and writes one bronze file per year
  (`bronze/year=YYYY/hotel_occupancy.csv`, ~465 KB each). A year is rewritten only when its
  content changed, because the INE revises recent months.
- Tab-separated, UTF-8 with BOM. Numbers use dots as thousands separators (`11.277.841`),
  so they stay as text in staging.
- Missing values are written as `.` (75 rows in the full table); they are handled in silver.
- The extract fails with exit code 1 if the header or any row layout changes.

## Data-quality decisions (silver)

Profiled on the full table (140,280 rows, January 1999 → October 2026). Nothing is dropped:
every issue is flagged in a column and covered by a test.

| Finding | Decision |
|---|---|
| 85 missing values: 75 written as `.` and 10 as `""`. 42 in May 2020, 42 in June 2020 (COVID closures) and 1 in December 2022, across 8 territories | Value is `NULL`, `is_missing = true`, the source marker is kept in `missing_marker`. Never replaced by zero, because a closed hotel and an unreported month are not the same. |
| Numbers use dots as thousands separators (`11.277.841`) | Parsed to `bigint` in silver by removing the dots; a test fails if a value is `NULL` without being flagged missing. |
| Territory labels carry a code (`01 Andalucía`) and codes repeat across levels (region 01 is Andalucía, province 01 is Araba/Álava) | `territory_key` = level + code (`region-01`, `province-01`). `slv_territories` has 70 rows. |
| 14 territories appear at two levels: 7 single-province regions (Asturias, Balears, Cantabria, Madrid, Murcia, Navarra, La Rioja) are published as region and as province | Both rows are kept; `is_single_province_region` marks them so gold can avoid double counting. |
| Totals vs parts: residence total should equal residents in Spain + residents abroad. 10,708 total rows differ by 1-3 (rounding in the source) | Treated as rounding; `parts_gap` keeps the difference. |
| 24 total rows differ by far more (up to 641,196): Madrid travellers and Cantabria overnight stays in January of 1999-2011 (except 2007), where the province total does not match its own parts or the region | Flagged `has_inconsistent_total = true`, kept as published. A test fails if a new inconsistency appears from 2012. |
| Overnight stays below travellers once: Ceuta, residents abroad, January 2021 (109 travellers, 101 stays) | The rule "stays >= travellers" is tested from 1,000 travellers upward; below that, month-end stays make it unreliable. |
| Provinces should add up to their region | Tested for multi-province regions with a tolerance of 5, skipping months where a province is missing. |

## Gold layer (star schema)

| Model | Grain | Rows (full data) |
|---|---|---|
| `dim_date` | one calendar month, continuous 1999-01 → 2026-10 | 334 |
| `dim_territory` | one territory (Spain, region or province); `is_additive_level` marks provinces | 70 |
| `dim_residence` | one residence group (total, residents in Spain, residents abroad) | 3 |
| `fct_hotel_monthly` | one territory, residence group and month: travellers and overnight stays as columns, per-measure missing flags, average stay | 70,140 |
| `fct_seasonality_yearly` | one territory and year (residence total): peak-to-average ratio, peak-month share, high-season months | 1,960 (1,883 complete years) |

Decisions:

- Silver has one row per measure, gold has one row per territory, residence and month, so the
  fact has exactly half the silver rows (70,140 vs 140,280). A singular test proves that joining
  the facts to every dimension keeps the fact row count and that this 2:1 relation holds.
- A second test reconciles gold with silver: the sums of travellers and overnight stays match.
- Only provinces are additive. Regions and Spain are sums of provinces, and 7 single-province
  regions exist at both levels, so analyses filter on one level (regions here).
- Seasonality is computed on overnight stays. A high-season month is a month with at least 120%
  of the year's monthly average. Only years with 12 reported months are compared, and COVID
  years (2020-2021) are left out of trend comparisons.

## Business questions (`dbt/analyses`)

Run on the full data (1999 → October 2026), regions only:

1. **How seasonal is each region?** Mean of 2012-2019: Cantabria has the sharpest season
   (busiest month = 20.3% of the year's overnight stays, 2.44x the average month), then Asturias
   (19.9%) and Balears (19.1%). Madrid is the flattest (9.6%, 1.15x), then Canarias (10.0%) and
   Castilla-La Mancha (10.4%). August is the typical peak month in 18 of 19 regions; Madrid peaks in October.
2. **Is the season getting longer?** Comparing high-season months in 2012-2019 and 2022-2025,
   most regions move by less than one month: Ceuta +0.88, Melilla and Castilla-La Mancha +0.63,
   Balears 5.5 → 6.0. Castilla y León falls by 0.63 and Extremadura by 0.38. There is no
   broad lengthening of the season in this measure.
3. **Who depends on visitors from abroad?** In 2025, residents abroad generate 91.8% of the
   overnight stays in Balears and 87.2% in Canarias, against 17.0% in Castilla-La Mancha.
   Average stay is longest in Canarias (6.44 nights) and Balears (5.09) and shortest in
   Castilla y León (1.67).

## Cloud (Azure, Terraform)

[`infra/main.tf`](infra/main.tf) calls the shared module
[`infra/modules/azure-data-platform`](../../infra/modules/azure-data-platform) and adds a Data Factory
pipeline that runs the pipeline notebook on a job cluster, triggered monthly (day 28) with 3 retries.

```
Data Factory (monthly trigger, 3 retries)
   └─> Databricks job cluster ──> extract.py ──> ADLS bronze
                                  dbt build  ──> silver ──> gold
          (managed identity + RBAC, no keys)
```

Design and cost controls: [ADR 0001](docs/adr/0001-cloud-design.md). CI validates the configuration on
every push; it is deployed only on purpose (`terraform apply`) and removed with `terraform destroy`.

## Tests

`dbt build` runs 66 data tests on silver and gold (74 nodes in total): `unique`, `not_null`,
`accepted_values`, `relationships` and eight singular tests in `dbt/tests`, including the
join-inflation check and the reconciliation of gold against silver. A failing test stops the
run with exit code 1, so bad data never reaches gold. pytest covers the extract with no network
access, and `terraform validate` checks the infrastructure. The same `scripts/check_all.sh` runs
locally and in GitHub Actions, on a small committed fixture.

## Decisions

- [ADR 0001](docs/adr/0001-cloud-design.md): cloud design and cost controls.
- [ADR 0002](docs/adr/0002-missing-values-as-null-with-flags.md): missing values become NULL with flags.
- [ADR 0003](docs/adr/0003-territory-keys-and-additive-levels.md): territory keys and additive levels.

## Limits

- The survey covers hotels only (not apartments, campsites or rural lodging).
- Overnight stays and travellers are counted at the establishment; they are not a measure of
  tourism spending.
- INE revises recent months, so the extract rewrites a year whenever its content changes.

## Run

```bash
pip install -r requirements.txt
python pipelines/hotel_occupancy/run.py        # extract + dbt build
python pipelines/hotel_occupancy/run.py --skip-extract
pytest pipelines/hotel_occupancy/tests
```
