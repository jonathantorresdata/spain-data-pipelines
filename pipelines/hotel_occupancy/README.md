# Hotel occupancy by region

**Question:** how seasonal is tourism in each region, and is the season getting longer?

| | |
|---|---|
| Source | INE (Spanish National Statistics Institute), *Encuesta de ocupación hotelera*, table 2074: hotel travellers and overnight stays |
| License | INE open data (reuse allowed citing the INE as the source) |
| Coverage | January 1999 → latest published month (October 2026), national, 19 regions and 50 provinces |
| Grain (staging) | one series (territory, measure, residence) and month: 140,280 rows, 420 series |

## Status

Stage 1 of 5: extract and bronze, staging model. Silver, gold, cloud and delivery follow.

## Notes on the source

- The Tempus CSV endpoint ignores date filters and always returns the whole table (13 MB),
  so the extract downloads it once and writes one bronze file per year
  (`bronze/year=YYYY/hotel_occupancy.csv`, ~465 KB each). A year is rewritten only when its
  content changed, because the INE revises recent months.
- Tab-separated, UTF-8 with BOM. Numbers use dots as thousands separators (`11.277.841`),
  so they stay as text in staging.
- Missing values are written as `.` (75 rows in the full table); they are handled in silver.
- The extract fails with exit code 1 if the header or any row layout changes.

## Run

```bash
pip install -r requirements.txt
python pipelines/hotel_occupancy/run.py        # extract + dbt build
python pipelines/hotel_occupancy/run.py --skip-extract
pytest pipelines/hotel_occupancy/tests
```
