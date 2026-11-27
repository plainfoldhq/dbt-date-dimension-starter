{#
  NRF 4-5-4 retail calendar in plain SQL (date arithmetic with integer day offsets; DuckDB tested).

  Convention (same as retailcal preset "nrf-454"):
    * A retail (fiscal) year ends on the Saturday nearest January 31 (ties cannot occur: nearest
      Saturday is at most 3 days away). Weeks run Sunday-Saturday.
    * The year is named by the calendar year in which it STARTS: retail_year 2025 = 2025-02-02 .. 2026-01-31.
    * 12 retail months of 4-5-4 / 4-5-4 / 4-5-4 / 4-5-4 weeks (52 weeks). A 53-week year adds the
      extra week to month 12, which then has 5 weeks instead of 4.
    * retail_quarter = months 1-3, 4-6, 7-9, 10-12. retail_week_of_year is 1..52 or 53.
      retail_week_of_month is 1..4 or 1..5 (month 12: 1..5 in a 53-week year).
#}

{# SQL expression: the fiscal year-end Saturday anchored on January 31 of calendar year `y` #}
{% macro nrf_year_end(y) -%}
(make_date({{ y }}, 1, 31)
  - cast(mod(cast(extract(isodow from make_date({{ y }}, 1, 31)) as integer) + 1, 7) as integer)
  + case when mod(cast(extract(isodow from make_date({{ y }}, 1, 31)) as integer) + 1, 7) <= 3 then 0 else 7 end)
{%- endmacro %}

{# Select: date_day plus retail_year, retail_quarter, retail_month, retail_week_of_year, retail_week_of_month,
   retail_year_start, retail_year_end, retail_weeks_in_year for every row of relation `rel` (needs a date_day column). #}
{% macro nrf_retail_calendar(rel) -%}
with nrf_a as (
    select
        date_day,
        case when date_day > {{ nrf_year_end('cast(extract(year from date_day) as integer)') }}
             then cast(extract(year from date_day) as integer)
             else cast(extract(year from date_day) as integer) - 1 end as retail_year
    from {{ rel }}
),
nrf_b as (
    select
        date_day,
        retail_year,
        {{ nrf_year_end('retail_year') }} + 1 as retail_year_start,
        {{ nrf_year_end('(retail_year + 1)') }} as retail_year_end
    from nrf_a
),
nrf_c as (
    select
        *,
        cast((retail_year_end - retail_year_start + 1) / 7 as integer) as retail_weeks_in_year,
        cast(floor((date_day - retail_year_start) / 7.0) as integer) + 1 as retail_week_of_year
    from nrf_b
),
nrf_d as (
    select
        *,
        case
            when retail_week_of_year >= 49 then 12 when retail_week_of_year >= 44 then 11
            when retail_week_of_year >= 40 then 10 when retail_week_of_year >= 36 then 9
            when retail_week_of_year >= 31 then 8  when retail_week_of_year >= 27 then 7
            when retail_week_of_year >= 23 then 6  when retail_week_of_year >= 18 then 5
            when retail_week_of_year >= 14 then 4  when retail_week_of_year >= 10 then 3
            when retail_week_of_year >= 5 then 2   else 1 end as retail_month
    from nrf_c
)
select
    date_day,
    retail_year,
    case when retail_month <= 3 then 1 when retail_month <= 6 then 2
         when retail_month <= 9 then 3 else 4 end as retail_quarter,
    retail_month,
    retail_week_of_year,
    retail_week_of_year - case retail_month
        when 1 then 0 when 2 then 4 when 3 then 9 when 4 then 13 when 5 then 17 when 6 then 22
        when 7 then 26 when 8 then 30 when 9 then 35 when 10 then 39 when 11 then 43 else 48 end as retail_week_of_month,
    retail_year_start,
    retail_year_end,
    retail_weeks_in_year
from nrf_d
{%- endmacro %}
