"""Run dbt seed + build on a temp DuckDB and compare dim_date, row by row, with independent sources:
datetime.isocalendar (ISO fields), holidays 0.109 (US federal observed, NYSE), retailcal (NRF 4-5-4)."""
import os
import subprocess
import sys
import tempfile
from datetime import date, timedelta

import duckdb
import holidays
import pytest
from retailcal import PRESETS, Calendar

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DBT = os.path.join(os.path.dirname(sys.executable), "dbt")
MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
          "November", "December"]
DAYS = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
CAL = Calendar(*PRESETS["nrf-454"])
HOL_START, HOL_END = date(2026, 1, 1), date(2028, 12, 31)


def run_dbt(tmp, db, *args):
    env = dict(os.environ, PLAINFOLD_DUCKDB_PATH=os.path.join(tmp, db), DBT_TARGET_PATH=os.path.join(tmp, "target"),
               DBT_LOG_PATH=os.path.join(tmp, "logs"))
    for cmd in (["seed"], ["build"]):
        r = subprocess.run([DBT, *cmd, "--project-dir", ROOT, "--profiles-dir", ROOT, *args],
                           env=env, capture_output=True, text=True)
        assert r.returncode == 0, r.stdout + r.stderr


def load(tmp, db):
    con = duckdb.connect(os.path.join(tmp, db), read_only=True)
    cur = con.execute("select * from dim_date order by date_day")
    cols = [c[0] for c in cur.description]
    rows = [dict(zip(cols, r)) for r in cur.fetchall()]
    con.close()
    return rows


@pytest.fixture(scope="module")
def tmp():
    with tempfile.TemporaryDirectory() as t:
        yield t


@pytest.fixture(scope="module")
def small(tmp):
    run_dbt(tmp, "small.duckdb")
    return load(tmp, "small.duckdb")


@pytest.fixture(scope="module")
def large(tmp):
    run_dbt(tmp, "large.duckdb", "--vars", "{start_date: '2000-01-01', end_date: '2050-12-31'}")
    return load(tmp, "large.duckdb")


def check_retail(rows):
    for r in rows:
        d = r["date_day"]
        x = CAL.row(d)
        got = (r["retail_year"], r["retail_quarter"], r["retail_month"], r["retail_week_of_year"],
               r["retail_week_of_month"])
        want = (x["fiscal_year"], x["fiscal_quarter"], x["fiscal_period"], x["fiscal_week"], x["week_of_period"])
        assert got == want, (d, got, want)


def test_span_and_columns(small):
    assert [r["date_day"] for r in small] == [date(2026, 1, 1) + timedelta(days=i) for i in range((date(2028, 12, 31) - date(2026, 1, 1)).days + 1)]
    assert len(small) == 1096
    assert list(small[0]) == ["date_day", "year", "quarter", "month", "month_name", "day_of_month", "day_of_week",
                              "day_name", "is_weekend", "iso_year", "iso_week", "week_start_monday",
                              "is_us_federal_holiday", "us_federal_holiday_name", "is_nyse_closed",
                              "is_us_business_day", "retail_year", "retail_quarter", "retail_month",
                              "retail_week_of_year", "retail_week_of_month"]


def test_calendar_fields_vs_python(small):
    for r in small:
        d = r["date_day"]
        iso = d.isocalendar()
        assert (r["year"], r["quarter"], r["month"], r["day_of_month"]) == (d.year, (d.month - 1) // 3 + 1, d.month, d.day)
        assert r["month_name"] == MONTHS[d.month - 1]
        assert r["day_of_week"] == d.isoweekday() and r["day_name"] == DAYS[d.weekday()]
        assert r["is_weekend"] == (d.weekday() >= 5)
        assert (r["iso_year"], r["iso_week"]) == (iso[0], iso[1])
        assert r["week_start_monday"] == d - timedelta(days=d.weekday())


def test_holidays_vs_holidays_package(small):
    us = holidays.US(years=range(2026, 2029), observed=True)
    nyse = holidays.financial_holidays("XNYS", years=range(2026, 2029))
    n_fed = n_nyse = 0
    for r in small:
        d = r["date_day"]
        fed = d in us and d.weekday() < 5
        closed = d in nyse and d.weekday() < 5
        assert r["is_us_federal_holiday"] is fed, (d, us.get(d))
        assert (r["us_federal_holiday_name"] is not None) == fed
        assert r["is_nyse_closed"] is closed, (d, nyse.get(d))
        assert r["is_us_business_day"] is (d.weekday() < 5 and not fed)
        n_fed += fed
        n_nyse += closed
    assert n_fed >= 33 and n_nyse >= 29  # sanity: the comparison was not vacuous


def test_retail_vs_retailcal(small):
    check_retail(small)


def test_large_span_retail_and_null_holidays(large):
    assert len(large) == (date(2050, 12, 31) - date(2000, 1, 1)).days + 1
    check_retail(large)
    for r in large:
        d = r["date_day"]
        if HOL_START <= d <= HOL_END:
            assert r["is_us_federal_holiday"] is not None and r["is_nyse_closed"] is not None
        else:
            assert r["is_us_federal_holiday"] is None and r["is_nyse_closed"] is None
            assert r["is_us_business_day"] is None and r["us_federal_holiday_name"] is None
        iso = d.isocalendar()
        assert (r["iso_year"], r["iso_week"], r["day_of_week"]) == (iso[0], iso[1], iso[2])
