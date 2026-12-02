-- Q2. Which sectors explain the national change over the last 12 months?
-- Uses the segment fact joined to dim_segment (sector breakdown only). Censored cells are
-- NULL and excluded, so figures are slightly low; `censored_cells` shows how many were hidden.
with latest as (
    select max(month_start) as m from {{ ref('dim_date') }}
)

select
    s.sector,
    sum(f.unemployed) filter (where f.month_start = l.m - interval 12 month) as year_ago,
    sum(f.unemployed) filter (where f.month_start = l.m)                     as now,
    sum(f.unemployed) filter (where f.month_start = l.m)
      - sum(f.unemployed) filter (where f.month_start = l.m - interval 12 month) as change,
    round(100.0 * (sum(f.unemployed) filter (where f.month_start = l.m)
      / sum(f.unemployed) filter (where f.month_start = l.m - interval 12 month) - 1), 1) as change_pct,
    count(*) filter (where f.is_censored and f.month_start = l.m)            as censored_cells
from {{ ref('fct_unemployment_segment') }} f
join {{ ref('dim_segment') }} s using (segment_key)
cross join latest l
where s.segment_type = 'sector'
  and f.month_start in (l.m, l.m - interval 12 month)
group by s.sector
order by change
