-- Grain: one station, commuter network and half-hour band of the typical-day profile (23,384
-- rows in the real data, the same as silver_ridership). Measures: boarded, alighted (additive
-- across stations and bands, because they are passenger counts of the same typical day).
-- Keys: station_sk -> dim_station (current version, or 'unknown'), nucleo_key -> dim_nucleo,
-- band_key -> dim_time_band. There is no date dimension: the source has no calendar date.
select
    r.ridership_key,
    coalesce(s.station_sk, 'unknown')                   as station_sk,
    r.station_code,
    r.station_name                                      as station_name_in_ridership,
    r.nucleo                                            as nucleo_key,
    r.band_start_minute                                 as band_key,
    r.boarded,
    r.alighted,
    r.has_repeated_key,
    r.in_station_list
from {{ ref('silver_ridership') }} r
left join {{ ref('dim_station') }} s
    on s.station_code = r.station_code and s.is_current
