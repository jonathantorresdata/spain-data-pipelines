-- Q3. Who is unemployed? Share by sex and age group in the latest month versus five years
-- earlier (same calendar month, avoiding seasonality). Uncensored cells only.
with latest as (
    select max(month_start) as m from {{ ref('dim_date') }}
),

cells as (
    select
        case when f.month_start = l.m then 'now' else 'five_years_ago' end as period,
        s.sex,
        s.age_group,
        sum(f.unemployed) as unemployed
    from {{ ref('fct_unemployment_segment') }} f
    join {{ ref('dim_segment') }} s using (segment_key)
    cross join latest l
    where s.segment_type = 'sex_age'
      and f.month_start in (l.m, l.m - interval 60 month)
    group by 1, 2, 3
),

shares as (
    select
        period, sex, age_group,
        100.0 * unemployed / sum(unemployed) over (partition by period) as share_pct
    from cells
)

select
    sex,
    age_group,
    round(max(share_pct) filter (where period = 'five_years_ago'), 1) as share_5y_ago_pct,
    round(max(share_pct) filter (where period = 'now'), 1)            as share_now_pct
from shares
group by sex, age_group
order by sex, age_group
