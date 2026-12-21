-- Q2. How has the share of new housing in total sales changed in Spain? Complete years only.
select year, total_sales, new_sales, second_hand_sales, new_share_pct, total_yoy_pct
from {{ ref('fct_housing_sales_yearly') }}
where territory_key = 'national-00' and is_complete_year
order by year
