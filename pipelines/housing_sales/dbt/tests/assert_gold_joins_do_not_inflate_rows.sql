-- Joining the facts to every dimension must keep the row count of the fact, and the monthly
-- fact must hold exactly the rows of silver. Returns a row (failure) if any join adds or
-- loses rows.
with monthly as (
    select
        (select count(*) from {{ ref('fct_housing_sales_monthly') }}) as fact_rows,
        (select count(*)
         from {{ ref('fct_housing_sales_monthly') }} f
         join {{ ref('dim_territory') }} t using (territory_key)
         join {{ ref('dim_housing_type') }} h using (housing_type)
         join {{ ref('dim_date') }} d using (month_start)) as joined_rows,
        (select count(*) from {{ ref('slv_housing_sales_monthly') }}) as silver_rows
),

yearly as (
    select
        (select count(*) from {{ ref('fct_housing_sales_yearly') }}) as fact_rows,
        (select count(*)
         from {{ ref('fct_housing_sales_yearly') }} f
         join {{ ref('dim_territory') }} t using (territory_key)) as joined_rows
)

select 'monthly' as fact, fact_rows, joined_rows from monthly where fact_rows != joined_rows
union all
select 'monthly_vs_silver', fact_rows, silver_rows from monthly where fact_rows != silver_rows
union all
select 'yearly', fact_rows, joined_rows from yearly where fact_rows != joined_rows
