-- Q1. Where do commuter trains fill up in the morning? Top 15 stations by passengers boarding
-- between 06:00 and 09:29 on the typical day, with their share of the day's boardings.
select
    f.station_code,
    f.station_name,
    n.nucleo_name,
    f.boarded_morning_peak,
    f.boarded_total,
    round(100.0 * f.boarded_morning_peak / f.boarded_total, 1) as morning_peak_share_pct,
    f.busiest_boarding_band
from {{ ref('fct_station_profile') }} f
join {{ ref('dim_nucleo') }} n on n.nucleo_key = f.nucleo_key
order by f.boarded_morning_peak desc
limit 15
