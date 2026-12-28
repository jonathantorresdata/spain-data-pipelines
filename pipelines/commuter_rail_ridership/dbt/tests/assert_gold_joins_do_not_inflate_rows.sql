-- Joining the fact to every dimension must keep its row count, and the fact must hold exactly
-- the rows of silver. Returns a row (failure) if a join adds or loses rows. The station join
-- is the risky one: dim_station has several versions per station, so it must only match the
-- current one.
with counts as (
    select
        (select count(*) from {{ ref('fct_ridership_band') }}) as fact_rows,
        (select count(*)
         from {{ ref('fct_ridership_band') }} f
         join {{ ref('dim_station') }} s using (station_sk)
         join {{ ref('dim_nucleo') }} n using (nucleo_key)
         join {{ ref('dim_time_band') }} t using (band_key)) as joined_rows,
        (select count(*) from {{ ref('silver_ridership') }}) as silver_rows,
        (select count(*) from {{ ref('fct_station_profile') }}) as profile_rows,
        (select count(*) from (select distinct station_code, nucleo from {{ ref('silver_ridership') }})) as silver_station_nucleos
)
select 'fact_vs_joined' as check_name, fact_rows as a, joined_rows as b from counts where fact_rows != joined_rows
union all
select 'fact_vs_silver', fact_rows, silver_rows from counts where fact_rows != silver_rows
union all
select 'profile_vs_silver', profile_rows, silver_station_nucleos from counts where profile_rows != silver_station_nucleos
