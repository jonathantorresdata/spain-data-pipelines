-- Grain: one municipality, month and segment (see dim_segment). Unpivoted from silver so
-- the same measure can be sliced by sex/age or by sector. `unemployed` is NULL when the
-- SEPE censored the value ('<5'); the flag says so. Within a segment_type the segments add up
-- to the total; across types they do not (each type is a separate breakdown of the same people).
    select
        municipality_code || '-' || strftime(month_start, '%Y%m') || '-' || 'men_under_25' as segment_fact_key,
        municipality_code,
        month_start,
        'men_under_25' as segment_key,
        men_under_25 as unemployed,
        men_under_25_is_censored as is_censored
    from {{ ref('slv_unemployment_monthly') }}
union all
    select
        municipality_code || '-' || strftime(month_start, '%Y%m') || '-' || 'men_25_44' as segment_fact_key,
        municipality_code,
        month_start,
        'men_25_44' as segment_key,
        men_25_44 as unemployed,
        men_25_44_is_censored as is_censored
    from {{ ref('slv_unemployment_monthly') }}
union all
    select
        municipality_code || '-' || strftime(month_start, '%Y%m') || '-' || 'men_45_plus' as segment_fact_key,
        municipality_code,
        month_start,
        'men_45_plus' as segment_key,
        men_45_plus as unemployed,
        men_45_plus_is_censored as is_censored
    from {{ ref('slv_unemployment_monthly') }}
union all
    select
        municipality_code || '-' || strftime(month_start, '%Y%m') || '-' || 'women_under_25' as segment_fact_key,
        municipality_code,
        month_start,
        'women_under_25' as segment_key,
        women_under_25 as unemployed,
        women_under_25_is_censored as is_censored
    from {{ ref('slv_unemployment_monthly') }}
union all
    select
        municipality_code || '-' || strftime(month_start, '%Y%m') || '-' || 'women_25_44' as segment_fact_key,
        municipality_code,
        month_start,
        'women_25_44' as segment_key,
        women_25_44 as unemployed,
        women_25_44_is_censored as is_censored
    from {{ ref('slv_unemployment_monthly') }}
union all
    select
        municipality_code || '-' || strftime(month_start, '%Y%m') || '-' || 'women_45_plus' as segment_fact_key,
        municipality_code,
        month_start,
        'women_45_plus' as segment_key,
        women_45_plus as unemployed,
        women_45_plus_is_censored as is_censored
    from {{ ref('slv_unemployment_monthly') }}
union all
    select
        municipality_code || '-' || strftime(month_start, '%Y%m') || '-' || 'sector_agriculture' as segment_fact_key,
        municipality_code,
        month_start,
        'sector_agriculture' as segment_key,
        sector_agriculture as unemployed,
        sector_agriculture_is_censored as is_censored
    from {{ ref('slv_unemployment_monthly') }}
union all
    select
        municipality_code || '-' || strftime(month_start, '%Y%m') || '-' || 'sector_industry' as segment_fact_key,
        municipality_code,
        month_start,
        'sector_industry' as segment_key,
        sector_industry as unemployed,
        sector_industry_is_censored as is_censored
    from {{ ref('slv_unemployment_monthly') }}
union all
    select
        municipality_code || '-' || strftime(month_start, '%Y%m') || '-' || 'sector_construction' as segment_fact_key,
        municipality_code,
        month_start,
        'sector_construction' as segment_key,
        sector_construction as unemployed,
        sector_construction_is_censored as is_censored
    from {{ ref('slv_unemployment_monthly') }}
union all
    select
        municipality_code || '-' || strftime(month_start, '%Y%m') || '-' || 'sector_services' as segment_fact_key,
        municipality_code,
        month_start,
        'sector_services' as segment_key,
        sector_services as unemployed,
        sector_services_is_censored as is_censored
    from {{ ref('slv_unemployment_monthly') }}
union all
    select
        municipality_code || '-' || strftime(month_start, '%Y%m') || '-' || 'no_previous_job' as segment_fact_key,
        municipality_code,
        month_start,
        'no_previous_job' as segment_key,
        no_previous_job as unemployed,
        no_previous_job_is_censored as is_censored
    from {{ ref('slv_unemployment_monthly') }}
