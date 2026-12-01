-- One row = one municipality (INE-style 5-digit code).
-- Names and territory come from the latest month in which the municipality appears, because
-- a few municipalities were renamed during the period (8 codes have more than one name).
with ranked as (
    select
        *,
        row_number() over (partition by municipality_code order by month_start desc) as _row_rank
    from {{ ref('stg_registered_unemployment') }}
),

span as (
    select
        municipality_code,
        min(month_start) as first_month,
        max(month_start) as last_month,
        count(distinct municipality_name) as name_variants
    from {{ ref('stg_registered_unemployment') }}
    group by municipality_code
)

select
    r.municipality_code,
    r.municipality_name,
    r.province_code,
    r.province_name,
    r.region_code,
    r.region_name,
    s.first_month,
    s.last_month,
    s.name_variants > 1 as was_renamed
from ranked r
join span s using (municipality_code)
where r._row_rank = 1
