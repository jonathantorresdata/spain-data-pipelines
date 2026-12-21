-- Yearly totals must equal the sum of the monthly total rows (Spain, all years).
with m as (
    select year(month_start) as year, sum(transactions) as t
    from {{ ref('fct_housing_sales_monthly') }}
    where territory_key = 'national-00' and housing_type = 'total'
    group by 1
)
select y.year, y.total_sales, m.t
from {{ ref('fct_housing_sales_yearly') }} y
join m using (year)
where y.territory_key = 'national-00' and y.total_sales != m.t
