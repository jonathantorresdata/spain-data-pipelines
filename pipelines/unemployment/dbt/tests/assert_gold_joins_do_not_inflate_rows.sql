-- Joining the facts to every dimension must keep the row count of the fact.
-- Returns a row (failure) if any join adds or loses rows.
with monthly as (
    select
        (select count(*) from {{ ref('fct_unemployment_monthly') }}) as fact_rows,
        (select count(*)
         from {{ ref('fct_unemployment_monthly') }} f
         join {{ ref('dim_municipality') }} m using (municipality_code)
         join {{ ref('dim_date') }} d using (month_start)) as joined_rows
),

segment as (
    select
        (select count(*) from {{ ref('fct_unemployment_segment') }}) as fact_rows,
        (select count(*)
         from {{ ref('fct_unemployment_segment') }} f
         join {{ ref('dim_municipality') }} m using (municipality_code)
         join {{ ref('dim_date') }} d using (month_start)
         join {{ ref('dim_segment') }} s using (segment_key)) as joined_rows
),

silver as (
    select count(*) as silver_rows from {{ ref('slv_unemployment_monthly') }}
)

select 'monthly' as fact, fact_rows, joined_rows from monthly where fact_rows != joined_rows
union all
select 'segment', fact_rows, joined_rows from segment where fact_rows != joined_rows
union all
select 'monthly_vs_silver', fact_rows, silver_rows
from monthly, silver where fact_rows != silver_rows
union all
select 'segment_vs_silver', fact_rows, silver_rows * 11
from segment, silver where fact_rows != silver_rows * 11
