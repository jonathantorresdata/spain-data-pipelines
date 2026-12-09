-- Grain: one territory, residence group and month. Travellers and overnight stays sit side
-- by side (silver has one row per measure). Missing values stay NULL and are flagged per
-- measure; average stay is NULL when either measure is missing or travellers are zero.
select
    t.territory_key || '|' || t.residence || '|' || strftime(t.month_start, '%Y-%m') as hotel_month_key,
    t.territory_key,
    t.residence,
    t.month_start,
    max(case when measure = 'travellers' then value end)                as travellers,
    max(case when measure = 'overnight_stays' then value end)           as overnight_stays,
    coalesce(bool_or(is_missing) filter (where measure = 'travellers'), false)      as travellers_is_missing,
    coalesce(bool_or(is_missing) filter (where measure = 'overnight_stays'), false) as overnight_stays_is_missing,
    round(
        max(case when measure = 'overnight_stays' then value end)
        / nullif(max(case when measure = 'travellers' then value end), 0), 2
    )                                                                   as avg_stay_nights,
    bool_or(has_inconsistent_total)                                     as has_inconsistent_total
from {{ ref('slv_hotel_occupancy_monthly') }} t
group by t.territory_key, t.residence, t.month_start
