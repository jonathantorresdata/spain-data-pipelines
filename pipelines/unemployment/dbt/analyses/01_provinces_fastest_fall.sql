-- Q1. Which provinces cut registered unemployment the most in the last 12 months?
-- Compares the latest month with the same month a year earlier. Censored municipalities
-- contribute their midpoint (between 1 and 4); province totals are exact to within the bounds.
with latest as (
    select max(month_start) as m from {{ ref('dim_date') }}
),

by_province as (
    select
        mu.province_name,
        sum(f.total_unemployed_estimate) filter (where f.month_start = l.m)                           as unemployed_now,
        sum(f.total_unemployed_estimate) filter (where f.month_start = l.m - interval 12 month)       as unemployed_year_ago
    from {{ ref('fct_unemployment_monthly') }} f
    join {{ ref('dim_municipality') }} mu using (municipality_code)
    cross join latest l
    group by mu.province_name
)

select
    province_name,
    unemployed_year_ago::int as unemployed_year_ago,
    unemployed_now::int      as unemployed_now,
    round(100.0 * (unemployed_now - unemployed_year_ago) / unemployed_year_ago, 1) as change_pct
from by_province
where unemployed_year_ago >= 20000          -- ignore very small provinces: percentages are noisy
order by change_pct
limit 10
