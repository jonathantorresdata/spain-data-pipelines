-- Joining the facts to every dimension must keep the row count of the fact, and the fact must
-- hold exactly one row per territory, residence and month (silver has one per measure too,
-- so silver rows = 2 x fact rows). Returns a row (failure) if any join adds or loses rows.
with monthly as (
    select
        (select count(*) from {{ ref('fct_hotel_monthly') }}) as fact_rows,
        (select count(*)
         from {{ ref('fct_hotel_monthly') }} f
         join {{ ref('dim_territory') }} t using (territory_key)
         join {{ ref('dim_residence') }} r using (residence)
         join {{ ref('dim_date') }} d using (month_start)) as joined_rows
),

yearly as (
    select
        (select count(*) from {{ ref('fct_seasonality_yearly') }}) as fact_rows,
        (select count(*)
         from {{ ref('fct_seasonality_yearly') }} f
         join {{ ref('dim_territory') }} t using (territory_key)) as joined_rows
),

silver as (
    select count(*) as silver_rows from {{ ref('slv_hotel_occupancy_monthly') }}
)

select 'monthly' as fact, fact_rows, joined_rows from monthly where fact_rows != joined_rows
union all
select 'yearly', fact_rows, joined_rows from yearly where fact_rows != joined_rows
union all
select 'monthly_vs_silver', fact_rows, silver_rows / 2
from monthly, silver where fact_rows * 2 != silver_rows
