select date_day from {{ ref('dim_date') }}
where is_us_federal_holiday and is_weekend
   or is_us_federal_holiday and us_federal_holiday_name is null
   or is_us_business_day and (is_weekend or is_us_federal_holiday)
