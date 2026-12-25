-- Every station sits inside a box around Europe (latitude 27-72, longitude -19 to 32).
-- A value outside it means the columns were swapped or the decimal separator changed.
select *
from {{ ref('silver_stations') }}
where latitude not between 27 and 72 or longitude not between -19 and 32
