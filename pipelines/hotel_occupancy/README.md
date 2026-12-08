# Hotel occupancy by region

**Question:** how seasonal is tourism in each region, and is the season getting longer?

| | |
|---|---|
| Source | INE (Spanish National Statistics Institute), *Encuesta de ocupación hotelera*, table 2074: hotel travellers and overnight stays |
| License | INE open data (reuse allowed citing the INE as the source) |
| Coverage | January 1999 → latest published month (October 2026), national, 19 regions and 50 provinces |
| Grain (staging) | one series (territory, measure, residence) and month: 140,280 rows, 420 series |
| Grain (silver) | `slv_hotel_occupancy_monthly`: one territory, measure, residence group and month (140,280 rows); `slv_territories`: one territory (70 rows: Spain, 19 regions, 50 provinces) |

## Status

Stage 2 of 5: extract and bronze, staging and silver models. Gold, cloud and delivery follow.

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

## Run

```bash
pip install -r requirements.txt
python pipelines/hotel_occupancy/run.py        # extract + dbt build
python pipelines/hotel_occupancy/run.py --skip-extract
pytest pipelines/hotel_occupancy/tests
```
