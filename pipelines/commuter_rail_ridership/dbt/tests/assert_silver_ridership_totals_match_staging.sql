-- Silver loses no passengers: summing repeated keys keeps the staging totals, and the
-- number of staging rows equals the sum of source_rows. Returns a row only on a mismatch.
with staging as (
    select
        count(*)                              as staging_rows,
        sum(try_cast(boarded_raw as bigint))  as boarded,
        sum(try_cast(alighted_raw as bigint)) as alighted
    from {{ ref('stg_ridership') }}
),
silver as (
    select sum(source_rows) as source_rows, sum(boarded) as boarded, sum(alighted) as alighted
    from {{ ref('silver_ridership') }}
)
select *
from staging cross join silver
where staging.staging_rows != silver.source_rows
   or staging.boarded != silver.boarded
   or staging.alighted != silver.alighted
