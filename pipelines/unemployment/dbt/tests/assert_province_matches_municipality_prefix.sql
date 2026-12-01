-- The first two digits of a municipality code are its province code.
select municipality_code, province_code
from {{ ref('slv_municipalities') }}
where left(municipality_code, 2) != province_code
