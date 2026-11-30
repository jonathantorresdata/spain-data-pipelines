-- One row = one municipality and month, exactly as published by the SEPE.
-- Counts stay as text here: recent files hide small values as '<5', handled in silver.
select
    month_code,
    strptime(month_code, '%Y%m')::date              as month_start,
    trim(region_code)                               as region_code,
    trim(region_name)                               as region_name,
    lpad(trim(province_code), 2, '0')               as province_code,
    trim(province_name)                             as province_name,
    lpad(trim(municipality_code), 5, '0')           as municipality_code,
    trim(municipality_name)                         as municipality_name,
    trim(total_unemployed)                          as total_unemployed_raw,
    trim(men_under_25)                              as men_under_25_raw,
    trim(men_25_44)                                 as men_25_44_raw,
    trim(men_45_plus)                               as men_45_plus_raw,
    trim(women_under_25)                            as women_under_25_raw,
    trim(women_25_44)                               as women_25_44_raw,
    trim(women_45_plus)                             as women_45_plus_raw,
    trim(sector_agriculture)                        as sector_agriculture_raw,
    trim(sector_industry)                           as sector_industry_raw,
    trim(sector_construction)                       as sector_construction_raw,
    trim(sector_services)                           as sector_services_raw,
    trim(no_previous_job)                           as no_previous_job_raw,
    filename                                        as _source_file
from read_csv(
    '{{ var("bronze_dir") }}/year=*/registered_unemployment.csv',
    delim = ';',
    header = false,
    skip = 2,
    encoding = 'latin-1',
    all_varchar = true,
    filename = true,
    names = [
        'month_code', 'month_name', 'region_code', 'region_name', 'province_code', 'province_name',
        'municipality_code', 'municipality_name', 'total_unemployed',
        'men_under_25', 'men_25_44', 'men_45_plus', 'women_under_25', 'women_25_44', 'women_45_plus',
        'sector_agriculture', 'sector_industry', 'sector_construction', 'sector_services', 'no_previous_job'
    ]
)
where month_code is not null
