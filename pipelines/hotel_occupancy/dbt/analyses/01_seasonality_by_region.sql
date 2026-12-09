-- Q1. How seasonal is each region? Average over the complete non-COVID years 2012-2019 of
-- the busiest-month share of yearly overnight stays and of the number of high-season months
-- (months with at least 120% of the monthly average). Regions only: provinces would double
-- count and Spain is the sum of the regions.
select
    t.territory_name,
    round(avg(f.peak_to_average), 2)    as peak_to_average,
    round(avg(f.peak_share_pct), 1)     as peak_share_pct,
    round(avg(f.high_season_months), 1) as high_season_months,
    mode(f.peak_month_number)           as typical_peak_month
from {{ ref('fct_seasonality_yearly') }} f
join {{ ref('dim_territory') }} t using (territory_key)
where t.territory_level = 'region'
  and f.is_complete_year
  and f.year between 2012 and 2019
group by t.territory_name
order by peak_to_average desc
