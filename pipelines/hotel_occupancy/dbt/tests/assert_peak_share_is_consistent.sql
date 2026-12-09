-- The busiest month cannot hold less than 1/12 of the year (peak_to_average >= 1) and the
-- share must stay between 8.3% and 100% on complete years. Returns the offending rows.
select territory_year_key, peak_to_average, peak_share_pct
from {{ ref('fct_seasonality_yearly') }}
where is_complete_year
  and (peak_to_average < 1 or peak_share_pct < 100.0 / 12 - 0.01 or peak_share_pct > 100)
