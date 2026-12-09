-- The gold fact must carry exactly the figures of silver: summing each measure over the whole
-- table gives the same result in both layers. Returns a row (failure) on any difference.
with gold as (
    select sum(travellers) as travellers, sum(overnight_stays) as overnight_stays
    from {{ ref('fct_hotel_monthly') }}
),

silver as (
    select
        sum(value) filter (where measure = 'travellers')      as travellers,
        sum(value) filter (where measure = 'overnight_stays') as overnight_stays
    from {{ ref('slv_hotel_occupancy_monthly') }}
)

select g.travellers, s.travellers as silver_travellers, g.overnight_stays, s.overnight_stays as silver_stays
from gold g, silver s
where g.travellers != s.travellers or g.overnight_stays != s.overnight_stays
