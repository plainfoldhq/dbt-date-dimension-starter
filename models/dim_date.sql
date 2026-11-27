{#- Date dimension. Vars: start_date, end_date (defaults in dbt_project.yml).
    Tested on DuckDB only; uses recursive CTE, extract(), make_date() that PostgreSQL also has. -#}
with recursive spine as (
    select cast('{{ var("start_date") }}' as date) as date_day
    union all
    select cast(date_day + 1 as date) from spine
    where date_day < cast('{{ var("end_date") }}' as date)
),

retail as (
    {{ nrf_retail_calendar('spine') }}
),

base as (
    select
        date_day,
        cast(extract(year from date_day) as integer) as year,
        cast(extract(quarter from date_day) as integer) as quarter,
        cast(extract(month from date_day) as integer) as month,
        cast(extract(day from date_day) as integer) as day_of_month,
        cast(extract(isodow from date_day) as integer) as day_of_week,
        cast(extract(isoyear from date_day) as integer) as iso_year,
        cast(extract(week from date_day) as integer) as iso_week
    from spine
)

select
    b.date_day,
    b.year,
    b.quarter,
    b.month,
    case b.month when 1 then 'January' when 2 then 'February' when 3 then 'March' when 4 then 'April'
        when 5 then 'May' when 6 then 'June' when 7 then 'July' when 8 then 'August'
        when 9 then 'September' when 10 then 'October' when 11 then 'November' else 'December' end as month_name,
    b.day_of_month,
    b.day_of_week,
    case b.day_of_week when 1 then 'Monday' when 2 then 'Tuesday' when 3 then 'Wednesday' when 4 then 'Thursday'
        when 5 then 'Friday' when 6 then 'Saturday' else 'Sunday' end as day_name,
    b.day_of_week >= 6 as is_weekend,
    b.iso_year,
    b.iso_week,
    cast(b.date_day - (b.day_of_week - 1) as date) as week_start_monday,
    case when b.date_day between cast('{{ var("holiday_data_start") }}' as date) and cast('{{ var("holiday_data_end") }}' as date)
         then h.holiday_date is not null end as is_us_federal_holiday,
    h.holiday_name as us_federal_holiday_name,
    case when b.date_day between cast('{{ var("holiday_data_start") }}' as date) and cast('{{ var("holiday_data_end") }}' as date)
         then n.closure_date is not null end as is_nyse_closed,
    case when b.date_day between cast('{{ var("holiday_data_start") }}' as date) and cast('{{ var("holiday_data_end") }}' as date)
         then b.day_of_week <= 5 and h.holiday_date is null end as is_us_business_day,
    r.retail_year,
    r.retail_quarter,
    r.retail_month,
    r.retail_week_of_year,
    r.retail_week_of_month
from base b
join retail r on r.date_day = b.date_day
left join {{ ref('us_federal_holidays') }} h on h.holiday_date = b.date_day
left join {{ ref('nyse_closures') }} n on n.closure_date = b.date_day
order by b.date_day
