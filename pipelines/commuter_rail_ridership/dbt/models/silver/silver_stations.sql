-- One row = one station in one dated copy of the Renfe station list (station_code + snapshot_date).
-- Same grain as staging, typed and flagged. Nothing is dropped:
--   * coordinates become doubles; a value that does not parse stays NULL and is flagged in
--     `has_valid_coordinates` (outside a box around Europe, or missing);
--   * `is_in_spain` is false for the foreign stations the file lists (France, Portugal), whose
--     province is empty; analyses on Spanish networks can filter them out explicitly;
--   * Renfe writes Yes/No as SI/NO; they become booleans;
--   * names carry non-breaking spaces in places, which are replaced by normal spaces.
-- This table is the input of the SCD type 2 snapshot built in the gold stage.
select
    lpad(station_code, 5, '0') || '|' || snapshot_date::varchar              as station_snapshot_key,
    lpad(station_code, 5, '0')                                              as station_code,
    trim(replace(station_name, chr(160), ' '))                              as station_name,
    try_cast(latitude_raw as double)                                        as latitude,
    try_cast(longitude_raw as double)                                       as longitude,
    coalesce(
        try_cast(latitude_raw as double) between 27 and 72
        and try_cast(longitude_raw as double) between -19 and 32,
        false
    )                                                                       as has_valid_coordinates,
    address,
    postal_code,
    town,
    province,
    country,
    coalesce(country = 'ESPAÑA', false)                                     as is_in_spain,
    is_commuter = 'SI'                                                      as is_commuter_station,
    is_metre_gauge = 'SI'                                                   as is_metre_gauge,
    common_station,
    snapshot_date,
    _source_file
from {{ ref('stg_stations') }}
