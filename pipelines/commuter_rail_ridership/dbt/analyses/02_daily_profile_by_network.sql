-- Q2. When do the networks fill up? Share of each network's boardings by part of the day, and
-- the network's busiest half hour. Large networks (more than 5,000 boardings) only.
with by_part as (
    select
        f.nucleo_key,
        t.day_part,
        sum(f.boarded) as boarded
    from {{ ref('fct_ridership_band') }} f
    join {{ ref('dim_time_band') }} t on t.band_key = f.band_key
    group by f.nucleo_key, t.day_part
),

busiest as (
    select nucleo_key, band_label as busiest_band, boarded as busiest_band_passengers
    from (
        select f.nucleo_key, t.band_label, sum(f.boarded) as boarded,
               row_number() over (partition by f.nucleo_key order by sum(f.boarded) desc) as r
        from {{ ref('fct_ridership_band') }} f
        join {{ ref('dim_time_band') }} t on t.band_key = f.band_key
        group by f.nucleo_key, t.band_label
    ) where r = 1
)

select
    n.nucleo_name,
    sum(p.boarded) as boarded_total,
    round(100.0 * sum(p.boarded) filter (where p.day_part = 'morning_peak') / sum(p.boarded), 1) as morning_peak_pct,
    round(100.0 * sum(p.boarded) filter (where p.day_part = 'midday') / sum(p.boarded), 1) as midday_pct,
    round(100.0 * sum(p.boarded) filter (where p.day_part = 'evening_peak') / sum(p.boarded), 1) as evening_peak_pct,
    max(b.busiest_band) as busiest_band
from by_part p
join {{ ref('dim_nucleo') }} n on n.nucleo_key = p.nucleo_key
join busiest b on b.nucleo_key = p.nucleo_key
group by n.nucleo_name
having sum(p.boarded) > 5000
order by boarded_total desc
