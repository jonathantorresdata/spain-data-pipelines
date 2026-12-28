-- One row = one half-hour band of the day (41 bands appear in the source, key = minutes after midnight at the start).
-- day_part is a declared business rule on the start of the band:
--   night        00:00-05:59      morning_peak 06:00-09:29     midday   09:30-15:59
--   evening_peak 16:00-19:59      evening      20:00-23:59
select
    band_start_minute                                   as band_key,
    time_band                                           as band_label,
    band_start_minute,
    band_end_minute,
    band_start_minute // 60                             as start_hour,
    case
        when band_start_minute < 360 then 'night'
        when band_start_minute < 570 then 'morning_peak'
        when band_start_minute < 960 then 'midday'
        when band_start_minute < 1200 then 'evening_peak'
        else 'evening'
    end                                                 as day_part
from (
    select distinct time_band, band_start_minute, band_end_minute
    from {{ ref('silver_ridership') }}
)
