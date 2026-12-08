-- One row = one territory, measure, residence group and month (the same series x month grain
-- as staging, with typed values and flags).
-- Values are integers: the INE writes thousands with dots ("11.277.841"). Missing values
-- ('.' or '""', 85 rows, hotels closed or not reported) become NULL and are flagged with
-- `is_missing`; they are never dropped and never replaced by zero.
-- Rows published as "Total" residence carry `parts_gap` = total - (residents in Spain +
-- residents abroad). The INE rounds each figure, so a gap of up to 3 is rounding; a larger
-- gap is a source inconsistency, flagged in `has_inconsistent_total` and kept as published.
with typed as (
    select
        case
            when province_label is not null then 'province-' || regexp_extract(province_label, '^(\d{2}) ', 1)
            when region_label is not null then 'region-' || regexp_extract(region_label, '^(\d{2}) ', 1)
            else 'national-00'
        end                                                        as territory_key,
        case measure_label
            when 'Viajero' then 'travellers'
            when 'Pernoctaciones' then 'overnight_stays'
        end                                                        as measure,
        case residence_level_2
            when 'Residentes en España' then 'resident_spain'
            when 'Residentes en el Extranjero' then 'resident_abroad'
            else 'total'
        end                                                        as residence,
        month_start,
        value_raw in ('.', '""')                                   as is_missing,
        case when value_raw in ('.', '""') then null
             else try_cast(replace(value_raw, '.', '') as bigint) end as value,
        case when value_raw in ('.', '""') then value_raw end      as missing_marker,
        _source_file
    from {{ ref('stg_hotel_occupancy') }}
),

ranked as (
    -- Defensive deduplication: if the source ever repeats a row, keep the most recent file.
    select
        *,
        row_number() over (
            partition by territory_key, measure, residence, month_start
            order by _source_file desc
        ) as _row_rank
    from typed
),

deduplicated as (
    select * from ranked where _row_rank = 1
),

parts as (
    select
        territory_key, measure, month_start,
        max(case when residence = 'total' then value end)           as total_value,
        max(case when residence = 'resident_spain' then value end)  as spain_value,
        max(case when residence = 'resident_abroad' then value end) as abroad_value
    from deduplicated
    group by territory_key, measure, month_start
)

select
    d.territory_key || '|' || d.measure || '|' || d.residence || '|'
        || strftime(d.month_start, '%Y-%m')                        as observation_key,
    d.territory_key,
    d.measure,
    d.residence,
    d.month_start,
    d.value,
    d.is_missing,
    d.missing_marker,
    case when d.residence = 'total'
         then p.total_value - (p.spain_value + p.abroad_value) end as parts_gap,
    coalesce(d.residence = 'total'
             and abs(p.total_value - (p.spain_value + p.abroad_value)) > 3, false)
                                                                   as has_inconsistent_total,
    d._source_file
from deduplicated d
join parts p using (territory_key, measure, month_start)
