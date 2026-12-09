-- Grain: one territory and calendar year, for the residence group "total".
-- Seasonality is measured on overnight stays:
--   peak_to_average     = busiest month / average month (1.0 = no seasonality)
--   peak_share_pct      = share of the year's stays that fall in the busiest month
--   high_season_months  = months with at least 120% of the year's monthly average
-- Only years with 12 reported months are comparable (`is_complete_year`); 2026 is still
-- open. 2020 and 2021 are COVID years: exclude them when comparing trends.
with monthly as (
    select territory_key, year(month_start) as year, month_start, overnight_stays
    from {{ ref('fct_hotel_monthly') }}
    where residence = 'total'
),

yearly as (
    select
        territory_key,
        year,
        count(overnight_stays)                          as months_reported,
        sum(overnight_stays)                            as overnight_stays_total,
        max(overnight_stays)                            as peak_month_stays,
        avg(overnight_stays)                            as avg_month_stays
    from monthly
    group by territory_key, year
),

flagged as (
    select
        y.*,
        count(*) filter (where m.overnight_stays >= 1.2 * y.avg_month_stays) as high_season_months,
        arg_max(month(m.month_start), m.overnight_stays)                     as peak_month_number
    from yearly y
    join monthly m using (territory_key, year)
    group by all
)

select
    territory_key || '|' || year                                   as territory_year_key,
    territory_key,
    year,
    months_reported,
    months_reported = 12                                           as is_complete_year,
    overnight_stays_total,
    peak_month_number,
    round(peak_month_stays / avg_month_stays, 2)                   as peak_to_average,
    round(100.0 * peak_month_stays / overnight_stays_total, 2)     as peak_share_pct,
    high_season_months
from flagged
