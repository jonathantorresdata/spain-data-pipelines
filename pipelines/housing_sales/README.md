# Housing sales by territory

**Question:** where are home sales growing, new vs second-hand?

> Work in progress: stage 1 (extract and bronze) is done. The silver and gold layers, cloud
> deployment and findings follow in the next stages.

## Source

| | |
|---|---|
| Source | INE (Spanish National Statistics Institute), *Transmisiones de derechos de la propiedad*, table 6150: housing transactions |
| License | INE open data (reuse allowed citing the INE as the source) |
| Endpoint | `https://servicios.ine.es/wstempus/csv/ES/DATOS_TABLA/6150` (tab-separated, no key) |
| Coverage | January 2007 → September 2026 (237 months), national, 19 regions and 52 provinces |
| Bronze | one file per year, `data/housing_sales/bronze/year=YYYY/housing_sales.csv` (20 files, 85,320 rows) |
| Grain (staging) | one territory, housing type and month: 85,320 rows, 72 territories, 5 housing types |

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

## How to run

```bash
pip install -r requirements.txt
python pipelines/housing_sales/run.py     # extract to bronze + dbt build
pytest pipelines/housing_sales            # unit tests, no network
```
