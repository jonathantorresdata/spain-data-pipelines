-- Grain: one municipality and month. Measures are the total registered unemployed with
-- bounds for censored values ('<5' is between 1 and 4 people). Midpoint is a convenience
-- estimate for aggregates; use min/max when exactness matters.
select
    municipality_month_key,
    municipality_code,
    month_start,
    total_unemployed,
    total_unemployed_is_censored,
    total_unemployed_min,
    total_unemployed_max,
    (total_unemployed_min + total_unemployed_max) / 2.0 as total_unemployed_estimate,
    has_censored_value
from {{ ref('slv_unemployment_monthly') }}
