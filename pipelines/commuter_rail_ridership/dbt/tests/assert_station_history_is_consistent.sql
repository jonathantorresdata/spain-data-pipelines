-- SCD type 2 rules on dim_station: every station has exactly one current version, and its
-- versions never overlap (each valid_to is not after the next valid_from).
with current_versions as (
    select station_code, count(*) as current_versions
    from {{ ref('dim_station') }}
    where is_current and station_code is not null
    group by station_code
    having count(*) != 1
),

ordered as (
    select
        station_code, valid_from, valid_to,
        lead(valid_from) over (partition by station_code order by valid_from) as next_valid_from
    from {{ ref('dim_station') }}
    where station_code is not null
),

overlapping as (
    select station_code from ordered
    where next_valid_from is not null and (valid_to is null or valid_to > next_valid_from)
)

select station_code, 'not exactly one current version' as problem from current_versions
union all
select station_code, 'overlapping versions' from overlapping
