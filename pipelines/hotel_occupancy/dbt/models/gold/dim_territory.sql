-- One row = one territory: Spain, an autonomous community (region) or a province.
-- `is_additive_level` is true for the rows that can be summed without double counting:
-- provinces only. Regions and the national total are already sums of provinces, and a
-- single-province region is published both as a region and as a province.
select
    territory_key,
    territory_level,
    territory_code,
    territory_name,
    region_code,
    region_name,
    is_single_province_region,
    territory_level = 'province' as is_additive_level
from {{ ref('slv_territories') }}
