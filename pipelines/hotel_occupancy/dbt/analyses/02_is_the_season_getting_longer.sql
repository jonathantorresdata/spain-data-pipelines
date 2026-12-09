-- Q2. Is the high season getting longer? Compares the average number of high-season months
-- (>= 120% of the monthly average) in 2012-2019 with 2022-2025, the complete years before and
-- after COVID. A positive change means more months above the average line.
with periods as (
    select
        territory_key,
        avg(high_season_months) filter (where year between 2012 and 2019) as months_2012_2019,
        avg(high_season_months) filter (where year between 2022 and 2025) as months_2022_2025
    from {{ ref('fct_seasonality_yearly') }}
    where is_complete_year
    group by territory_key
)

select
    t.territory_name,
    round(months_2012_2019, 2)                    as high_season_months_2012_2019,
    round(months_2022_2025, 2)                    as high_season_months_2022_2025,
    round(months_2022_2025 - months_2012_2019, 2) as change
from periods p
join {{ ref('dim_territory') }} t using (territory_key)
where t.territory_level = 'region'
order by change desc
