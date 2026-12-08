-- A value is NULL exactly when the source marked it missing. Anything else means the
-- parsing of the INE number format broke (for example a new thousands separator).
select *
from {{ ref('slv_hotel_occupancy_monthly') }}
where is_missing <> (value is null)
