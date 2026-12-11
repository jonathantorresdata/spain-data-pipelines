# ADR 0003 — Territory keys and additive levels

- Status: accepted
- Date: 2026-12-11

## Context

The source publishes Spain, 19 regions and 50 provinces in one table, with labels like
`01 Andalucía`. Codes repeat across levels (region 01 is Andalucía, province 01 is Araba/Álava).
Seven single-province regions (Asturias, Balears, Cantabria, Madrid, Murcia, Navarra, La Rioja)
appear at both levels. Silver has one row per measure; the analyses need travellers and
overnight stays side by side.

## Decision

- `territory_key` = level + code (`region-01`, `province-01`, `national-00`). `dim_territory` has
  70 rows, one per key, and `is_additive_level` is true only for provinces.
- Gold facts have one row per territory, residence group and month (70,140 rows, half of the
  140,280 silver rows because the two measures become columns).
- `assert_gold_joins_do_not_inflate_rows` joins the fact to every dimension and checks the row
  count and the 2:1 relation with silver. `assert_gold_totals_match_silver` checks that the sums
  of both measures match.
- Analyses filter on one level (regions) so nothing is counted twice.
- `dim_date` is a continuous calendar of 334 months, so a missing month is visible as a gap.

## Consequences

- Adding provinces and regions together double counts the 7 single-province regions; the
  `is_additive_level` flag and the level column make the safe choice explicit.
- Joins use the key, never the label.

## Alternatives considered

- **Code only as key:** collides across levels. Rejected.
- **Keep one row per measure in gold:** every analysis would pivot first.
- **Drop the region rows of single-province regions:** loses the regional view and breaks the
  parts-add-to-region test.
