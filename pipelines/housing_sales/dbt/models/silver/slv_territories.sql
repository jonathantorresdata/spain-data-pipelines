-- One row = one territory: Spain as a whole, an autonomous community (region) or a province.
-- The INE labels carry a two-digit code ("01 Andalucía"). Codes repeat across levels
-- (region 01 is Andalucía, province 01 is Araba/Álava), so the key combines level and code.
-- Province rows carry the label of their region too, which gives `region_code` for every
-- province. Single-province regions (Madrid, Balears, ...) appear twice, as region and as
-- province, because the INE publishes both levels; `is_single_province_region` marks them.
with labels as (
    select distinct region_label, province_label
    from {{ ref('stg_housing_sales') }}
),

parsed as (
    select
        case
            when province_label is not null then 'province'
            when region_label is not null then 'region'
            else 'national'
        end                                                        as territory_level,
        regexp_extract(region_label, '^(\d{2}) ', 1)               as region_code,
        regexp_extract(region_label, '^\d{2} (.*)$', 1)            as region_name,
        regexp_extract(province_label, '^(\d{2}) ', 1)             as province_code,
        regexp_extract(province_label, '^\d{2} (.*)$', 1)          as province_name
    from labels
),

provinces_per_region as (
    select region_code, count(*) as province_count
    from parsed
    where territory_level = 'province'
    group by region_code
)

select
    case territory_level
        when 'national' then 'national-00'
        when 'region' then 'region-' || p.region_code
        else 'province-' || p.province_code
    end                                                            as territory_key,
    territory_level,
    case territory_level
        when 'national' then '00'
        when 'region' then p.region_code
        else p.province_code
    end                                                            as territory_code,
    case territory_level
        when 'national' then 'España'
        when 'region' then p.region_name
        else p.province_name
    end                                                            as territory_name,
    nullif(p.region_code, '')                                      as region_code,
    nullif(p.region_name, '')                                      as region_name,
    coalesce(ppr.province_count = 1, false)                        as is_single_province_region
from parsed p
left join provinces_per_region ppr using (region_code)
