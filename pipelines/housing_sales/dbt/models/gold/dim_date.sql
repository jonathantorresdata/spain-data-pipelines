-- One row = one calendar month, continuous from the first to the last month in the data.
with bounds as (
    select min(month_start) as first_month, max(month_start) as last_month
    from {{ ref('slv_housing_sales_monthly') }}
),

months as (
    select unnest(generate_series(first_month, last_month, interval 1 month))::date as month_start
    from bounds
)

select
    month_start,
    year(month_start)                             as year,
    month(month_start)                            as month_number,
    quarter(month_start)                          as quarter,
    strftime(month_start, '%Y-%m')                as year_month,
    month_start between date '2008-01-01' and date '2013-12-01' as is_housing_crisis_period,
    month_start between date '2020-03-01' and date '2020-12-01' as is_covid_period,
    month_start = (select last_month from bounds) as is_latest_month
from months
