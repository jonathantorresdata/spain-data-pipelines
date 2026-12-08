-- For regions with several provinces, the sum of the provinces must equal the region total
-- (tolerance 5 for rounding), unless a province is missing in that month.
-- Madrid is a single-province region, so it is covered by assert_totals_match_parts_since_2012.
with region_totals as (
    select t.region_code, f.measure, f.month_start, f.value as region_value
    from {{ ref('slv_hotel_occupancy_monthly') }} f
    join {{ ref('slv_territories') }} t using (territory_key)
    where t.territory_level = 'region' and f.residence = 'total'
),

province_totals as (
    select
        t.region_code, f.measure, f.month_start,
        sum(f.value) as province_sum,
        bool_or(f.is_missing) as any_missing
    from {{ ref('slv_hotel_occupancy_monthly') }} f
    join {{ ref('slv_territories') }} t using (territory_key)
    where t.territory_level = 'province' and f.residence = 'total'
    group by t.region_code, f.measure, f.month_start
)

select *
from region_totals r
join province_totals p using (region_code, measure, month_start)
join {{ ref('slv_territories') }} reg
    on reg.territory_level = 'region' and reg.region_code = r.region_code
where not p.any_missing
  and not reg.is_single_province_region
  and abs(r.region_value - p.province_sum) > 5
