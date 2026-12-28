-- Grain: one station and commuter network (one row for the whole typical day), 769 stations
-- and 778 station-network rows in the real data. Answers "when does this station fill up":
-- totals, the busiest band for boarding, and the share of boardings in the two peaks.
with by_band as (
    select
        f.station_sk,
        f.station_code,
        f.station_name_in_ridership,
        f.nucleo_key,
        f.in_station_list,
        t.band_start_minute,
        t.band_label,
        t.day_part,
        f.boarded,
        f.alighted
    from {{ ref('fct_ridership_band') }} f
    join {{ ref('dim_time_band') }} t on t.band_key = f.band_key
),

ranked as (
    select
        *,
        row_number() over (
            partition by station_code, nucleo_key
            order by boarded desc, band_start_minute
        ) as board_rank
    from by_band
)

select
    station_code || '|' || nucleo_key                                                as station_nucleo_key,
    station_code,
    nucleo_key,
    min(station_name_in_ridership)                                                    as station_name,
    any_value(station_sk)                                                            as station_sk,
    bool_and(in_station_list)                                                        as in_station_list,
    sum(boarded)                                                                     as boarded_total,
    sum(alighted)                                                                    as alighted_total,
    sum(boarded) filter (where day_part = 'morning_peak')                            as boarded_morning_peak,
    sum(alighted) filter (where day_part = 'morning_peak')                           as alighted_morning_peak,
    sum(boarded) filter (where day_part = 'evening_peak')                            as boarded_evening_peak,
    sum(alighted) filter (where day_part = 'evening_peak')                           as alighted_evening_peak,
    round(100.0 * sum(boarded) filter (where day_part in ('morning_peak', 'evening_peak'))
          / nullif(sum(boarded), 0), 1)                                              as peak_boarding_share_pct,
    max(band_label) filter (where board_rank = 1)                                    as busiest_boarding_band,
    max(boarded) filter (where board_rank = 1)                                       as busiest_boarding_band_passengers
from ranked
group by station_code, nucleo_key
