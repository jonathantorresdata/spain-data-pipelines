-- Profiling found 24 rows (Madrid travellers and Cantabria overnight stays, every January
-- from 1999 to 2011 except 2007) where the published total disagrees with its parts.
-- They are flagged and kept as published. A new inconsistency from 2012 on is a failure.
select *
from {{ ref('slv_hotel_occupancy_monthly') }}
where has_inconsistent_total and month_start >= date '2012-01-01'
