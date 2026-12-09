-- Q3. Which regions depend most on visitors from abroad, and how long do they stay?
-- Share of overnight stays by residents abroad and average stay per traveller in 2025
-- (complete year), regions only.
with y as (
    select
        territory_key,
        sum(overnight_stays) filter (where residence = 'resident_abroad') as stays_abroad,
        sum(overnight_stays) filter (where residence = 'total')           as stays_total,
        sum(travellers)      filter (where residence = 'total')           as travellers_total
    from {{ ref('fct_hotel_monthly') }}
    where year(month_start) = 2025
    group by territory_key
)

select
    t.territory_name,
    stays_total,
    round(100.0 * stays_abroad / stays_total, 1) as pct_stays_abroad,
    round(1.0 * stays_total / travellers_total, 2) as avg_stay_nights
from y
join {{ ref('dim_territory') }} t using (territory_key)
where t.territory_level = 'region'
order by pct_stays_abroad desc
