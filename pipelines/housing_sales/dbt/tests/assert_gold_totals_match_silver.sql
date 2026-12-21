-- The sum of transactions per housing type must be identical in silver and in the gold fact.
with s as (
    select housing_type, sum(transactions) as t from {{ ref('slv_housing_sales_monthly') }} group by 1
),
g as (
    select housing_type, sum(transactions) as t from {{ ref('fct_housing_sales_monthly') }} group by 1
)
select s.housing_type, s.t as silver_total, g.t as gold_total
from s left join g using (housing_type)
where g.t is distinct from s.t
