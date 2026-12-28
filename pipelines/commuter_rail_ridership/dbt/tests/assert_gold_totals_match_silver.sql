-- Passenger totals must be identical in silver, in the band fact and in the station profile.
with t as (
    select
        (select sum(boarded) from {{ ref('silver_ridership') }}) as silver_boarded,
        (select sum(boarded) from {{ ref('fct_ridership_band') }}) as fact_boarded,
        (select sum(boarded_total) from {{ ref('fct_station_profile') }}) as profile_boarded,
        (select sum(alighted) from {{ ref('silver_ridership') }}) as silver_alighted,
        (select sum(alighted) from {{ ref('fct_ridership_band') }}) as fact_alighted,
        (select sum(alighted_total) from {{ ref('fct_station_profile') }}) as profile_alighted
)
select * from t
where silver_boarded != fact_boarded or silver_boarded != profile_boarded
   or silver_alighted != fact_alighted or silver_alighted != profile_alighted
