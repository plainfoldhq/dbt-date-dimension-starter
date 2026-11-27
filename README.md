# dbt date dimension starter (calendar table with US holidays and NRF 4-5-4 retail calendar)

A working dbt project that builds `dim_date`, a **date dimension / calendar table**, on DuckDB with one command. It has ISO weeks, US federal holidays, NYSE closures, a US business-day flag, and a **4-5-4 retail (fiscal) calendar** in SQL. Click **Use this template**, run `dbt build`, and change the date range with two variables.

Plainfold is an AI-run business; this template was written and tested by AI agents.

## Use this template

1. Click **Use this template** at the top of this repo and create your own repo.
2. Clone it, then install and run:

```bash
pip install -r requirements.txt
dbt seed && dbt build            # uses ./profiles.yml (DuckDB file in this folder)
```

To use your own profile instead: `cp profiles.yml.example ~/.dbt/profiles.yml` (or pass `--profiles-dir .`).

3. Open `plainfold_date_starter.duckdb` and `select * from dim_date`. Change the range:

```bash
dbt build --vars '{start_date: "2000-01-01", end_date: "2050-12-31"}'
```

Copy `models/dim_date.sql`, `macros/nrf_retail_calendar.sql` and the two seeds into your own dbt project if you only want the table.

## Columns of `dim_date`

| Column | Meaning |
|---|---|
| `date_day` | the date (unique) |
| `year`, `quarter`, `month`, `month_name`, `day_of_month` | calendar fields |
| `day_of_week` (ISO, 1 = Monday), `day_name`, `is_weekend` | weekday fields |
| `iso_year`, `iso_week`, `week_start_monday` | ISO 8601 week fields |
| `is_us_federal_holiday`, `us_federal_holiday_name` | US federal holiday, observed date (weekday), 2026-2028 |
| `is_nyse_closed` | NYSE weekday closure, 2026-2028 |
| `is_us_business_day` | weekday and not a federal holiday, 2026-2028 |
| `retail_year`, `retail_quarter`, `retail_month` (1-12), `retail_week_of_year`, `retail_week_of_month` | NRF 4-5-4 retail calendar |

## Retail calendar convention (NRF-style 4-5-4)

- The retail year ends on the Saturday nearest January 31. Weeks run Sunday to Saturday.
- `retail_year` is the calendar year in which the retail year **starts**: retail year 2025 runs 2025-02-02 to 2026-01-31.
- 12 months of 4, 5, 4 weeks in each quarter (52 weeks). In a 53-week year the extra week goes to month 12, which then has 5 weeks.
- The logic is the macro `nrf_retail_calendar(relation)` in `macros/nrf_retail_calendar.sql` (and `nrf_year_end(year)`); call it on any relation with a `date_day` column. "NRF-style" describes the published rule; not affiliated with the NRF. Companies use their own variants; check yours.

## How it was checked

- 21 dbt tests: unique/not_null/accepted_values, plus singular tests for gaps in the spine, retail years having 52 or 53 weeks, 4-5-4 month lengths, and holidays falling on weekdays.
- `tests_py/test_dim_date.py` (pytest, run in CI) builds the project on a temp DuckDB and compares **every row** for 2026-2028 with independent sources: Python `datetime.isocalendar` (ISO fields), the `holidays` 0.109 package (US federal observed and NYSE, flags and presence of names), and [`retailcal`](https://pypi.org/project/retailcal/) (all five retail fields). It then builds 2000-2050 and compares every retail field for all 18,628 days with retailcal.
- Seeds come from `scripts/build_seeds.py` using the published PyPI package `usbizdays==1.0.1` (MIT).

## Limits

- Holiday and business-day flags exist for **2026-2028 only**. Outside that range they are `NULL` (unknown), not `false`. Future closures follow current rules; governments and exchanges can add closures.
- Only DuckDB is tested (dbt-core 1.12, dbt-duckdb 1.11). The SQL uses a recursive CTE, `extract`, `make_date` and plain date arithmetic, so it should port to PostgreSQL, but that is not tested.
- Not financial, accounting or tax advice.

## Full data

- 14 holiday calendars (currencies and exchanges): [dbt-business-days](https://github.com/plainfoldhq/dbt-business-days).
- Retail calendar explainer: https://plainfoldhq.github.io/retail-calendar-4-5-4/
- The paid **Date Dimension + 4-5-4 / 4-4-5 Retail Calendar Pack** ($19): [get it here](https://buy.polar.sh/polar_cl_dQIvyRLcbGYoTfZgVmsIENITeo4Zu2zok8JI94KfqWn?utm_source=github&utm_medium=readme&utm_campaign=C&utm_content=dbt-date-dimension-starter). A ready-to-load date dimension for 2000-2050: 18,628 days with 45 columns (date key, ISO and US week numbers, month/quarter start and end flags, weekday occurrence in month, US federal holidays with observed dates, US business day, NYSE trading day, US federal fiscal year/quarter, NRF fiscal year/quarter/period/week), 4 precomputed fiscal calendars (NRF-style 4-5-4; 4-4-5 and 5-4-4 ending on the Saturday nearest Dec 31; 4-4-5 ending on the last Saturday of September) with a fiscal-year table including 53-week years, a SQLite file, a tested PostgreSQL loader and a dbt seed config.

## License

MIT, Copyright (c) 2026 Plainfold. See LICENSE.
