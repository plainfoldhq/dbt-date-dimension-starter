-- Fails (returns a row) if dim_date has gaps or duplicates: row count must equal the day span.
select min(date_day) as first_day, max(date_day) as last_day, count(*) as n
from {{ ref('dim_date') }}
having count(*) != max(date_day) - min(date_day) + 1
