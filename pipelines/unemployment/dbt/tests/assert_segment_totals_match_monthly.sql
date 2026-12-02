-- For uncensored rows, summing the segments of one type must return the monthly total.
select m.municipality_month_key, s.segment_type, sum(f.unemployed) as segment_sum, m.total_unemployed
from {{ ref('fct_unemployment_segment') }} f
join {{ ref('dim_segment') }} s using (segment_key)
join {{ ref('fct_unemployment_monthly') }} m
  on m.municipality_code = f.municipality_code and m.month_start = f.month_start
where not m.has_censored_value
group by m.municipality_month_key, s.segment_type, m.total_unemployed
having sum(f.unemployed) != m.total_unemployed
