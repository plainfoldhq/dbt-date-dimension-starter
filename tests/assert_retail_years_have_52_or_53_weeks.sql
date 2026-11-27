-- Every retail year fully inside the spine (the first and last years may be cut off) must have
-- 364 or 371 days, and its weeks must run 1..52 or 1..53.
select retail_year, count(*) as n_days, max(retail_week_of_year) as last_week
from {{ ref('dim_date') }}
group by retail_year
having retail_year > (select min(retail_year) from {{ ref('dim_date') }})
   and retail_year < (select max(retail_year) from {{ ref('dim_date') }})
   and not ((count(*) = 364 and max(retail_week_of_year) = 52)
         or (count(*) = 371 and max(retail_week_of_year) = 53))
