-- Provinces must add up to their region, and to Spain, for every housing type and month.
-- Verified on the full table (0 differences). Only provinces carry a region code in silver.
with provinces as (
    select
        t.region_code,
        m.housing_type,
        m.month_start,
        sum(m.transactions) as province_sum
    from {{ ref('slv_housing_sales_monthly') }} m
    join {{ ref('slv_territories') }} t using (territory_key)
    where t.territory_level = 'province'
    group by t.region_code, m.housing_type, m.month_start
),

regions as (
    select t.region_code, m.housing_type, m.month_start, m.transactions
    from {{ ref('slv_housing_sales_monthly') }} m
    join {{ ref('slv_territories') }} t using (territory_key)
    where t.territory_level = 'region'
),

spain as (
    select housing_type, month_start, transactions
    from {{ ref('slv_housing_sales_monthly') }}
    where territory_key = 'national-00'
),

region_check as (
    select 'region' as level, r.region_code, r.housing_type, r.month_start
    from regions r
    join provinces p using (region_code, housing_type, month_start)
    where r.transactions <> p.province_sum
),

spain_check as (
    select 'spain' as level, null as region_code, s.housing_type, s.month_start
    from spain s
    join (
        select housing_type, month_start, sum(province_sum) as total_sum
        from provinces
        group by housing_type, month_start
    ) p using (housing_type, month_start)
    where s.transactions <> p.total_sum
)

select * from region_check
union all
select * from spain_check
