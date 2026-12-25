-- One row = one station, commuter network (nucleo) and half-hour band of the typical-day profile.
-- `nucleo` is the network folder name in bronze (lower-case ASCII, for example asturias_am).
-- The key is the station code plus the network because 9 stations are served by two networks.
-- Typing: counts are integers; a value that is not a number would be NULL and flagged in
-- `is_unparseable` (a test fails if that ever happens, it does not today).
-- Repeated keys: the source repeats 108 station-network-band keys with different counts
-- (for example Sevilla-Santa Justa, 06:30-07:00 appears twice). The repeats are not exact
-- copies, so they are summed instead of dropped, and `source_rows` / `has_repeated_key`
-- record that it happened. Station codes are left-padded to 5 digits to match the station list.
-- `in_station_list` flags the stations that the Renfe station list does not contain.
with typed as (
    select
        lpad(station_code, 5, '0')                                  as station_code,
        station_name,
        nucleo,
        time_band,
        try_cast(boarded_raw as bigint)                             as boarded,
        try_cast(alighted_raw as bigint)                            as alighted
    from {{ ref('stg_ridership') }}
),

bands as (
    select
        *,
        substr(time_band, 1, 2)::int * 60 + substr(time_band, 4, 2)::int as band_start_minute,
        case
            when substr(time_band, 9, 5) = '00:00' then 1440
            else substr(time_band, 9, 2)::int * 60 + substr(time_band, 12, 2)::int
        end                                                          as band_end_minute
    from typed
),

grouped as (
    select
        station_code,
        nucleo,
        time_band,
        band_start_minute,
        band_end_minute,
        min(station_name)                                           as station_name,
        sum(boarded)                                                as boarded,
        sum(alighted)                                               as alighted,
        count(*)                                                    as source_rows,
        bool_or(boarded is null or alighted is null)               as is_unparseable
    from bands
    group by station_code, nucleo, time_band, band_start_minute, band_end_minute
)

select
    station_code || '|' || nucleo || '|' || lpad(band_start_minute::varchar, 4, '0') as ridership_key,
    g.station_code,
    g.station_name,
    g.nucleo,
    g.time_band,
    g.band_start_minute,
    g.band_end_minute,
    g.boarded,
    g.alighted,
    g.source_rows,
    g.source_rows > 1                                               as has_repeated_key,
    g.is_unparseable,
    g.station_code in (select station_code from {{ ref('silver_stations') }}) as in_station_list
from grouped g
