-- One row = one territory, housing type and month (the same grain as staging, typed and flagged).
-- Values are integers: the INE writes thousands with dots ("54.548"). The table has no missing
-- or censored values; a figure that cannot be parsed would be NULL and flagged in
-- `is_unparseable`, never dropped (a test fails if that ever happens).
-- A published 0 is a real count (for example no protected housing sold in a small province in
-- a month) and is kept as 0; `is_zero` marks it so analyses can treat growth from 0 with care.
-- `housing_type` belongs to one of two independent splits of the total: by age (new,
-- second_hand) or by regime (free, protected). They are never additive across splits.
with typed as (
    select
        case
            when province_label is not null then 'province-' || regexp_extract(province_label, '^(\d{2}) ', 1)
            when region_label is not null then 'region-' || regexp_extract(region_label, '^(\d{2}) ', 1)
            else 'national-00'
        end                                                        as territory_key,
        case housing_type_label
            when 'Viviendas: Total' then 'total'
            when 'Vivienda nueva' then 'new'
            when 'Vivienda usada' then 'second_hand'
            when 'Vivienda libre' then 'free'
            when 'Vivienda protegida' then 'protected'
        end                                                        as housing_type,
        case
            when housing_type_label in ('Vivienda nueva', 'Vivienda usada') then 'age'
            when housing_type_label in ('Vivienda libre', 'Vivienda protegida') then 'regime'
            else 'all'
        end                                                        as housing_split,
        month_start,
        try_cast(replace(value_raw, '.', '') as bigint)            as transactions,
        _source_file
    from {{ ref('stg_housing_sales') }}
),

ranked as (
    -- Defensive deduplication: if the source ever repeats a row, keep the most recent file.
    select
        *,
        row_number() over (
            partition by territory_key, housing_type, month_start
            order by _source_file desc
        ) as _row_rank
    from typed
)

select
    territory_key || '|' || housing_type || '|' || strftime(month_start, '%Y-%m') as observation_key,
    territory_key,
    housing_type,
    housing_split,
    month_start,
    transactions,
    transactions is null                                           as is_unparseable,
    coalesce(transactions = 0, false)                              as is_zero,
    _source_file
from ranked
where _row_rank = 1
