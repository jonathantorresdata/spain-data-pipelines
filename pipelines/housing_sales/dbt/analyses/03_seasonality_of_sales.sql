-- Q3. Which months concentrate the most sales in Spain? Average share of the yearly total by
-- calendar month, complete years 2015-2019 and 2022 onwards (2020-2021 are COVID-distorted).
with m as (
    select d.year, d.month_number, f.transactions,
           sum(f.transactions) over (partition by d.year) as year_total
    from {{ ref('fct_housing_sales_monthly') }} f
    join {{ ref('dim_date') }} d using (month_start)
    where f.territory_key = 'national-00' and f.housing_type = 'total'
)
select month_number, round(avg(100.0 * transactions / year_total), 2) as avg_share_pct
from m
where year in (2015, 2016, 2017, 2018, 2019, 2022, 2023, 2024, 2025)
group by month_number
order by month_number
