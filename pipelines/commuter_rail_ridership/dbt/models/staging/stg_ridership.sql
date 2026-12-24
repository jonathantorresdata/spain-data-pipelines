-- One row = one station, time band and commuter network, exactly as published by Renfe.
-- Counts stay as text so that silver decides how to handle anything that is not a number.
select
    trim(station_code)         as station_code,
    trim(station_name)         as station_name,
    trim(nucleo)               as nucleo,
    trim(time_band)            as time_band,
    trim(boarded_raw)          as boarded_raw,
    trim(alighted_raw)         as alighted_raw,
    filename                   as _source_file
from read_csv(
    '{{ var("bronze_dir") }}/nucleo=*/ridership.csv',
    delim = ';',
    header = true,
    encoding = 'utf-8',
    all_varchar = true,
    filename = true,
    names = ['station_code', 'station_name', 'nucleo', 'time_band', 'boarded_raw', 'alighted_raw']
)
