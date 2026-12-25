-- Passengers in one half-hour band at one station are non-negative and below 30,000
-- (the observed maximum is 11,228). Outside that range the parsing or the layout changed.
select *
from {{ ref('silver_ridership') }}
where boarded < 0 or alighted < 0 or boarded > 30000 or alighted > 30000
