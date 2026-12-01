-- One row = one municipality and month.
-- Counts are integers. A value published as '<5' (censored for confidentiality) becomes NULL
-- and is flagged, so the row is kept and readers can tell "unknown, between 1 and 4" from 0.
{% set measures = [
    'total_unemployed',
    'men_under_25', 'men_25_44', 'men_45_plus',
    'women_under_25', 'women_25_44', 'women_45_plus',
    'sector_agriculture', 'sector_industry', 'sector_construction', 'sector_services',
    'no_previous_job'
] %}

with ranked as (
    -- Defensive deduplication: if the source ever repeats a municipality and month,
    -- keep the row from the most recent file. The current data has no duplicates.
    select
        *,
        row_number() over (
            partition by month_code, municipality_code
            order by _source_file desc
        ) as _row_rank
    from {{ ref('stg_registered_unemployment') }}
)

select
    municipality_code || '-' || month_code                         as municipality_month_key,
    municipality_code,
    month_start,
    province_code,
    {% for m in measures %}
    try_cast({{ m }}_raw as integer)                               as {{ m }},
    coalesce({{ m }}_raw = '<5', false)                            as {{ m }}_is_censored,
    {% endfor %}
    -- Bounds for the total: a censored value is between 1 and 4 people.
    case when total_unemployed_raw = '<5' then 1 else try_cast(total_unemployed_raw as integer) end as total_unemployed_min,
    case when total_unemployed_raw = '<5' then 4 else try_cast(total_unemployed_raw as integer) end as total_unemployed_max,
    (
        {% for m in measures %}{{ m }}_raw = '<5'{{ " or " if not loop.last }}{% endfor %}
    )                                                              as has_censored_value,
    _source_file
from ranked
where _row_rank = 1
