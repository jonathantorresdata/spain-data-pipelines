-- Monthly transactions are non-negative and below 150,000 (the national peak is 83,713).
-- A value outside this range means the number parsing or the source layout changed.
select *
from {{ ref('slv_housing_sales_monthly') }}
where transactions < 0 or transactions > 150000
