-- One row = one municipality. Code is the key; the name is the latest one published.
select
    municipality_code,
    municipality_name,
    province_code,
    province_name,
    region_code,
    region_name,
    first_month,
    last_month,
    was_renamed
from {{ ref('slv_municipalities') }}
