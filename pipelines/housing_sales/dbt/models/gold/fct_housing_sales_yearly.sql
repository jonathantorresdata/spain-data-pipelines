-- Grain: one territory and calendar year, with the age split (new vs second-hand).
-- Only years with 12 reported months are comparable (`is_complete_year`); the current year
-- is still open. `new_share_pct` = new / (new + second_hand). Year-on-year growth is NULL
-- when the previous year is missing, incomplete or zero.
with yearly as (
    select
        territory_key,
        year(month_start)                                              as year,
        count(distinct month_start)                                    as months_reported,
        sum(transactions) filter (where housing_type = 'total')        as total_sales,
        sum(transactions) filter (where housing_type = 'new')          as new_sales,
        sum(transactions) filter (where housing_type = 'second_hand')  as second_hand_sales
    from {{ ref('fct_housing_sales_monthly') }}
    group by territory_key, year(month_start)
),

with_prev as (
    select
        *,
        lag(total_sales) over (partition by territory_key order by year)        as prev_total_sales,
        lag(new_sales) over (partition by territory_key order by year)          as prev_new_sales,
        lag(second_hand_sales) over (partition by territory_key order by year)  as prev_second_hand_sales,
        lag(months_reported) over (partition by territory_key order by year)    as prev_months_reported
    from yearly
)

select
    territory_key || '|' || year                                       as territory_year_key,
    territory_key,
    year,
    months_reported,
    months_reported = 12                                               as is_complete_year,
    total_sales,
    new_sales,
    second_hand_sales,
    round(100.0 * new_sales / nullif(new_sales + second_hand_sales, 0), 2) as new_share_pct,
    case when months_reported = 12 and prev_months_reported = 12 and prev_total_sales > 0
        then round(100.0 * (total_sales - prev_total_sales) / prev_total_sales, 2) end as total_yoy_pct,
    case when months_reported = 12 and prev_months_reported = 12 and prev_new_sales > 0
        then round(100.0 * (new_sales - prev_new_sales) / prev_new_sales, 2) end as new_yoy_pct,
    case when months_reported = 12 and prev_months_reported = 12 and prev_second_hand_sales > 0
        then round(100.0 * (second_hand_sales - prev_second_hand_sales) / prev_second_hand_sales, 2) end as second_hand_yoy_pct
from with_prev
