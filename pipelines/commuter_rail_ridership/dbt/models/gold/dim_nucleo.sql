-- One row = one commuter network (nucleo). The key is the lower-case ASCII folder name used
-- in bronze. Counts come from silver ridership, so a network with no data cannot appear.
select
    nucleo                                              as nucleo_key,
    upper(substr(replace(nucleo, '_', ' '), 1, 1)) || substr(replace(nucleo, '_', ' '), 2)                  as nucleo_name,
    count(distinct station_code)                        as station_count,
    count(distinct station_code) filter (where not in_station_list) as stations_missing_from_list
from {{ ref('silver_ridership') }}
group by nucleo
