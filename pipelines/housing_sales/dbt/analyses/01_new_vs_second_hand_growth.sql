-- Q1. Where are home sales growing, new vs second-hand? Spain and regions, 2019 (last complete
-- pre-COVID year) vs the latest complete year. Regions only: provinces would double count.
with latest as (select max(year) as y from {{ ref('fct_housing_sales_yearly') }} where is_complete_year and territory_key = 'national-00')
select
    t.territory_name,
    a.new_sales      as new_2019,
    b.new_sales      as new_latest,
    round(100.0 * (b.new_sales - a.new_sales) / a.new_sales, 1)                       as new_change_pct,
    a.second_hand_sales as second_hand_2019,
    b.second_hand_sales as second_hand_latest,
    round(100.0 * (b.second_hand_sales - a.second_hand_sales) / a.second_hand_sales, 1) as second_hand_change_pct,
    (select y from latest) as latest_year
from {{ ref('fct_housing_sales_yearly') }} a
join {{ ref('fct_housing_sales_yearly') }} b using (territory_key)
join {{ ref('dim_territory') }} t using (territory_key)
where t.territory_level in ('region', 'national')
  and a.year = 2019 and b.year = (select y from latest)
  and a.is_complete_year and b.is_complete_year
order by second_hand_change_pct desc
