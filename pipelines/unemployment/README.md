# Registered unemployment by municipality

**Question:** where does registered unemployment fall fastest in Spain, and which sectors and
age groups drive it?

| | |
|---|---|
| Source | SEPE (Spanish Public Employment Service), *Paro registrado por municipios*, one CSV per year |
| License | Spanish public sector open data (reuse allowed with attribution) |
| Coverage | January 2019 → latest published month, 8,135 municipalities |
| Grain (staging) | one municipality and month |

## Pipeline

```
SEPE yearly CSV ──► extract.py ──► bronze/year=YYYY/registered_unemployment.csv
                    past years once, current year every run (idempotent)
                         │
                         ▼
                    dbt staging: stg_registered_unemployment (typed, renamed, source file kept)
```

Status: stage 1 of 5 (extract + bronze). Silver, gold, cloud and findings follow.

## Run

```bash
python pipelines/unemployment/run.py          # extract + dbt build
python pipelines/unemployment/extract.py --force   # download every year again
```

## Notes on the source

- Files are Latin-1 encoded, with a title line before the header.
- Since 2022 small values are published as `<5` for confidentiality (89,854 rows of total
  unemployment in the 2019-2026 extract); they are kept as text in staging and handled in silver.
