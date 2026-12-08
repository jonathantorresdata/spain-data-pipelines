-- Travellers and overnight stays are counts: they cannot be negative.
select *
from {{ ref('slv_hotel_occupancy_monthly') }}
where value < 0
