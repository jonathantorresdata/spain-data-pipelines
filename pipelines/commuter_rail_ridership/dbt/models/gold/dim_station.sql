-- One row = one version of one station (SCD type 2, station_code + valid_from), built from the
-- dbt snapshot of the Renfe station list, plus one 'unknown station' member.
-- The ridership profile has no calendar date, so facts point to the CURRENT version
-- (is_current). The unknown member (station_sk = 'unknown') receives the ridership stations
-- that the Renfe list does not contain: they stay in the facts instead of disappearing.
select
    station_code || '|' || dbt_valid_from::varchar     as station_sk,
    station_code,
    station_name,
    latitude,
    longitude,
    address,
    postal_code,
    town,
    province,
    country,
    is_in_spain,
    is_commuter_station,
    is_metre_gauge,
    dbt_valid_from                                     as valid_from,
    dbt_valid_to                                       as valid_to,
    dbt_valid_to is null                               as is_current
from {{ ref('snap_stations') }}

union all

select
    'unknown', null, 'Station not in the Renfe list', null, null, null, null, null, null, null,
    null, null, null, date '1900-01-01', null, true
