-- is_zero is true exactly when the published count is 0.
select *
from {{ ref('slv_housing_sales_monthly') }}
where is_zero <> (transactions = 0)
