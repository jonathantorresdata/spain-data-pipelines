# ADR 0003 — Territory keys and the two splits of housing type

- Status: accepted
- Date: 2026-12-23

## Context

The table mixes Spain, 19 regions and 52 provinces, labelled like `01 Andalucía`. Codes repeat
across levels (region 01 is Andalucía, province 01 is Araba/Álava), and nine single-province
regions (Asturias, Balears, Cantabria, Madrid, Murcia, Navarra, La Rioja, Ceuta, Melilla)
appear as region and as province. Housing types have two overlapping splits of the total:
new + second-hand (age) and free + protected (regime).

## Decision

- `territory_key` = level + code (`region-01`, `province-01`, `national-00`). `dim_territory`
  has 72 rows and `is_additive_level` is true only for provinces.
- `dim_housing_type` has 5 rows and a `housing_split` column (`all`, `age`, `regime`). Analyses
  pick one split, never both.
- Singular tests prove that each split adds up to the total, and that provinces add up to
  their region and to Spain, in every month (0 differences).
- `assert_gold_joins_do_not_inflate_rows` joins the fact to every dimension and checks that
  the row count does not change.

## Consequences

- Summing regions and provinces together would double count nine territories. The level and
  the additive flag make the safe choice explicit.
- Joins use the key, never the label.

## Alternatives considered

- **Code only as key:** collides across levels. Rejected.
- **Drop the region rows of single-province regions:** loses the regional view and breaks the
  reconciliation tests.
- **One column per housing type in the fact:** the two splits overlap, so a single type column
  with a split attribute is easier to test.
