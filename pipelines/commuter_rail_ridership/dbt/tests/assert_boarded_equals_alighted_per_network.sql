-- Every passenger who boards also alights: per network the two totals must be equal in the
-- published profile (the national totals are both 1,493,468). A difference of more than 1%
-- means rows were lost or a network file was cut.
select nucleo, sum(boarded) as boarded, sum(alighted) as alighted
from {{ ref('silver_ridership') }}
group by nucleo
having abs(sum(boarded) - sum(alighted)) > 0.01 * greatest(sum(boarded), 1)
