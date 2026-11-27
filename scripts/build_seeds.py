#!/usr/bin/env python3
"""Generate seeds/us_federal_holidays.csv and seeds/nyse_closures.csv for 2026-2028
from the published PyPI package usbizdays (pip install usbizdays==1.0.1). Weekday closures only."""
import csv
import os
from datetime import date, timedelta

from usbizdays import holiday_name

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "seeds")
START, END = date(2026, 1, 1), date(2028, 12, 31)


def rows(calendar):
    d = START
    while d <= END:
        name = holiday_name(d, calendar)
        if name and d.weekday() < 5:
            yield d.isoformat(), name
        d += timedelta(days=1)


for cal, fname, cols in (("federal", "us_federal_holidays.csv", ("holiday_date", "holiday_name")),
                         ("nyse", "nyse_closures.csv", ("closure_date", "closure_name"))):
    with open(os.path.join(OUT, fname), "w", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(cols)
        w.writerows(rows(cal))
