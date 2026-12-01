-- Profiling showed that '<5' first appears in 2022 files. A censored value before that
-- means the source changed or the parsing broke. Fixture data starts in 2025, so it passes.
select *
from {{ ref('slv_unemployment_monthly') }}
where has_censored_value and month_start < date '2022-01-01'
