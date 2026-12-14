-- One row = one territory, housing type and month, exactly as published by the INE (table 6150).
-- Territory labels keep the source code prefix ("01 Andalucía"); values stay as text because
-- the INE writes thousands with dots, handled in silver.
select
    trim(national_total)                                    as national_total,
    nullif(trim(region_label), '')                          as region_label,
    nullif(trim(province_label), '')                        as province_label,
    trim(housing_type_label)                                as housing_type_label,
    trim(period_code)                                       as period_code,
    strptime(trim(period_code) || '01', '%YM%m%d')::date    as month_start,
    trim(value_raw)                                         as value_raw,
    filename                                                as _source_file
from read_csv(
    '{{ var("bronze_dir") }}/year=*/housing_sales.csv',
    delim = '\t',
    header = true,
    encoding = 'utf-8',
    all_varchar = true,
    filename = true,
    quote = '',
    names = [
        'national_total', 'region_label', 'province_label', 'housing_type_label',
        'period_code', 'value_raw'
    ]
)
where period_code is not null
