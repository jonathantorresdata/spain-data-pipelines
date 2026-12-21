{{ config(
    materialized='incremental',
    unique_key='observation_key',
    incremental_strategy='delete+insert'
) }}
-- Grain: one territory, housing type and month.
-- Incremental with late-arriving data: the INE revises the latest months, so a normal run
-- reprocesses every month from `lookback_months` before the newest month already loaded
-- and merges it by `observation_key` (rows are replaced, new months are added). Older
-- months are never touched. A full refresh rebuilds everything. Running it twice on the
-- same bronze gives the same table (proved in tests/test_incremental.py).
select
    observation_key,
    territory_key,
    housing_type,
    month_start,
    transactions,
    is_zero
from {{ ref('slv_housing_sales_monthly') }}
{% if is_incremental() %}
where month_start >= (
    select max(month_start) - interval '{{ var("lookback_months", 6) }} months'
    from {{ this }}
)
{% endif %}
