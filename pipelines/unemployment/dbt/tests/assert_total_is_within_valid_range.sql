-- A count of people cannot be negative, and the bounds must bracket the value.
select *
from {{ ref('slv_unemployment_monthly') }}
where total_unemployed < 0
   or total_unemployed_min > total_unemployed_max
   or (not total_unemployed_is_censored and total_unemployed is null)
