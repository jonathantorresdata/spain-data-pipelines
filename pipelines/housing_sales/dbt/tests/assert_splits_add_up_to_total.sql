-- Each split of the total must add up exactly: new + second_hand = total and free + protected
-- = total, for every territory and month. Verified on the full table (0 differences).
with pivoted as (
    select
        territory_key,
        month_start,
        max(case when housing_type = 'total' then transactions end)        as total,
        max(case when housing_type = 'new' then transactions end)          as new,
        max(case when housing_type = 'second_hand' then transactions end)  as second_hand,
        max(case when housing_type = 'free' then transactions end)         as free,
        max(case when housing_type = 'protected' then transactions end)    as protected
    from {{ ref('slv_housing_sales_monthly') }}
    group by territory_key, month_start
)
select *
from pivoted
where total <> new + second_hand or total <> free + protected
