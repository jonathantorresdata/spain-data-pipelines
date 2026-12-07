-- One row = one series and month, exactly as published by the INE (table 2074).
-- A series is the combination of territory, measure (travellers / overnight stays) and residence.
-- Territory labels keep the source code prefix ("01 Andalucía"); values stay as text because
-- the INE writes thousands with dots and marks missing values with '.', both handled in silver.
select
    trim(territory_total)                                   as territory_total,
    nullif(trim(region_label), '')                          as region_label,
    nullif(trim(province_label), '')                        as province_label,
    trim(measure_label)                                     as measure_label,
    nullif(trim(residence_level_1), '')                     as residence_level_1,
    nullif(trim(residence_level_2), '')                     as residence_level_2,
    trim(period_code)                                       as period_code,
    strptime(trim(period_code) || '01', '%YM%m%d')::date    as month_start,
    trim(value_raw)                                         as value_raw,
    filename                                                as _source_file
from read_csv(
    '{{ var("bronze_dir") }}/year=*/hotel_occupancy.csv',
    delim = '\t',
    header = true,
    encoding = 'utf-8',
    all_varchar = true,
    filename = true,
    quote = '',
    names = [
        'territory_total', 'region_label', 'province_label', 'measure_label',
        'residence_level_1', 'residence_level_2', 'period_code', 'value_raw'
    ]
)
where period_code is not null
