-- Interior retail years: months 1..12 follow 4-5-4 weeks per quarter (28/35/28 days); month 12 gets 35 days in a 53-week year.
with m as (
    select retail_year, retail_month, count(*) as n_days, max(retail_week_of_year) as year_weeks
    from {{ ref('dim_date') }}
    group by retail_year, retail_month
),
yr as (select retail_year, max(retail_week_of_year) as weeks from {{ ref('dim_date') }} group by retail_year)
select m.*
from m join yr using (retail_year)
where m.retail_year > (select min(retail_year) from yr) and m.retail_year < (select max(retail_year) from yr)
  and m.n_days != case when m.retail_month in (2, 5, 8, 11) then 35
                       when m.retail_month = 12 and yr.weeks = 53 then 35 else 28 end
