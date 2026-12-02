-- One row = one population segment published by the SEPE.
-- Two independent breakdowns of the same total live here, told apart by `segment_type`:
-- 'sex_age' (six groups) and 'sector' (five groups). Never add both types together.
select * from (
    values
        ('men_under_25',        'sex_age', 'Men',   'Under 25', null),
        ('men_25_44',           'sex_age', 'Men',   '25-44',    null),
        ('men_45_plus',         'sex_age', 'Men',   '45 and over', null),
        ('women_under_25',      'sex_age', 'Women', 'Under 25', null),
        ('women_25_44',         'sex_age', 'Women', '25-44',    null),
        ('women_45_plus',       'sex_age', 'Women', '45 and over', null),
        ('sector_agriculture',  'sector',  null,    null, 'Agriculture'),
        ('sector_industry',     'sector',  null,    null, 'Industry'),
        ('sector_construction', 'sector',  null,    null, 'Construction'),
        ('sector_services',     'sector',  null,    null, 'Services'),
        ('no_previous_job',     'sector',  null,    null, 'No previous job')
) as t(segment_key, segment_type, sex, age_group, sector)
