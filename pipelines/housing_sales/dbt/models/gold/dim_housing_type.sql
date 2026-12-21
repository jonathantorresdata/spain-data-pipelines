-- One row = one housing type. Types come from two independent splits of the total
-- (age: new / second_hand, regime: free / protected); they must never be added across splits.
select * from (
    values
        ('total', 'Total', 'all'),
        ('new', 'New housing', 'age'),
        ('second_hand', 'Second-hand housing', 'age'),
        ('free', 'Free-market housing', 'regime'),
        ('protected', 'Protected housing', 'regime')
) as t (housing_type, housing_type_name, housing_split)
