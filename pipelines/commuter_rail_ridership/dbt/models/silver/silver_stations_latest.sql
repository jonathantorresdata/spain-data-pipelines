-- One row = one station in the most recent dated copy of the Renfe station list.
-- This is the input of the SCD type 2 snapshot: each run compares the newest copy with the
-- history already stored and opens a new version only when an attribute changed.
select *
from {{ ref('silver_stations') }}
where snapshot_date = (select max(snapshot_date) from {{ ref('silver_stations') }})
