-- One row = one residence group of the traveller. Total = resident in Spain + resident abroad.
select * from (
    values
        ('total', 'Total', false),
        ('resident_spain', 'Residents in Spain', true),
        ('resident_abroad', 'Residents abroad', true)
) as t (residence, residence_name, is_component)
