-- A traveller stays at least one night, so overnight stays cannot be below travellers in the
-- same territory, residence group and month. Rows with a missing or inconsistent figure are skipped.
-- Profiling found one exception below 1,000 travellers (Ceuta, residents abroad, January 2021:
-- 109 travellers, 101 overnight stays: a stay that starts at month end is counted in the next month),
-- so the rule applies from 1,000 travellers.
with pivoted as (
    select
        territory_key, residence, month_start,
        max(case when measure = 'travellers' then value end)       as travellers,
        max(case when measure = 'overnight_stays' then value end)  as overnight_stays
    from {{ ref('slv_hotel_occupancy_monthly') }}
    where not has_inconsistent_total
    group by territory_key, residence, month_start
)
select *
from pivoted
where overnight_stays < travellers and travellers >= 1000
