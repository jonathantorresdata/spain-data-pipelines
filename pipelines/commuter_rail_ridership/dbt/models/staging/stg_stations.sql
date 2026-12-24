-- (cp1252 file read as latin-1: identical for every accented letter used here.)
-- One row = one station in one dated copy of the Renfe station list (snapshot_date).
-- The same station appears once per copy; the dbt snapshot turns the copies into history.
select
    trim(code)                                              as station_code,
    trim(name)                                              as station_name,
    trim(latitude)                                          as latitude_raw,
    trim(longitude)                                         as longitude_raw,
    nullif(trim(address), '')                               as address,
    nullif(trim(postal_code), '')                           as postal_code,
    nullif(trim(town), '')                                  as town,
    nullif(trim(province), '')                              as province,
    nullif(trim(country), '')                               as country,
    trim(is_commuter)                                       as is_commuter,
    trim(is_metre_gauge)                                    as is_metre_gauge,
    nullif(trim(common_station), '')                        as common_station,
    strptime(regexp_extract(filename, 'snapshot_date=([0-9-]{10})', 1), '%Y-%m-%d')::date as snapshot_date,
    filename                                                as _source_file
from read_csv(
    '{{ var("bronze_dir") }}/stations/snapshot_date=*/stations.csv',
    delim = ';',
    header = true,
    quote = '"',
    encoding = 'latin-1',
    all_varchar = true,
    filename = true,
    names = [
        'code', 'name', 'latitude', 'longitude', 'address', 'postal_code', 'town',
        'province', 'country', 'is_commuter', 'is_metre_gauge', 'common_station'
    ]
)
