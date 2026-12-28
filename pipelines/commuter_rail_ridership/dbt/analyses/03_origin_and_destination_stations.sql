-- Q3. Which stations send commuters out in the morning and which receive them? Net morning
-- flow = boarded - alighted between 06:00 and 09:29. Positive: residential origin; negative:
-- work or study destination. Ten of each, stations with at least 2,000 morning movements.
with flows as (
    select
        f.station_code,
        f.station_name,
        f.nucleo_key,
        f.boarded_morning_peak,
        f.alighted_morning_peak,
        f.boarded_morning_peak - f.alighted_morning_peak as net_morning_flow
    from {{ ref('fct_station_profile') }} f
    where f.boarded_morning_peak + f.alighted_morning_peak >= 2000
),

ranked as (
    select *,
        row_number() over (order by net_morning_flow desc) as origin_rank,
        row_number() over (order by net_morning_flow) as destination_rank
    from flows
)

select
    case when origin_rank <= 10 then 'origin' else 'destination' end as role,
    r.station_code,
    r.station_name,
    r.nucleo_key,
    r.boarded_morning_peak,
    r.alighted_morning_peak,
    r.net_morning_flow
from ranked r
where origin_rank <= 10 or destination_rank <= 10
order by role desc, abs(net_morning_flow) desc
