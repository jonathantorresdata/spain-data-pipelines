-- When nothing in the row is censored, the six sex/age groups and the five sector groups
-- must each add up to the total published by the SEPE.
select *
from {{ ref('slv_unemployment_monthly') }}
where not has_censored_value
  and (
      total_unemployed != men_under_25 + men_25_44 + men_45_plus
                        + women_under_25 + women_25_44 + women_45_plus
      or total_unemployed != sector_agriculture + sector_industry + sector_construction
                           + sector_services + no_previous_job
  )
