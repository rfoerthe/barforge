#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Roland Foerther
#
# Ported from Tagwerk 2.0.0's testdata/generate_testdata.py (MIT, same author): same
# algorithm, same seed handling, same data. Only the docstring, the comments
# and the report on stderr are English; the Markdown stays Tagwerk's German
# export format byte for byte (it is a data format that Barforge's import reads).
"""Rolling test data for Barforge's Time Tracking as Markdown (the format of
"Tagwerk --export", which Barforge imports) and, with --db, as a ready database.

18 full months plus the current month up to yesterday. Random days bring locks,
work away from the Mac, absences and the six-weekly rule violations. Fixed cases
(see `scenarios`) also cover corrections, breaks within meetings and the difference
between actual and counted working time. The weekly budget applies to the workdays
of each week, pro rata with absences and in partial weeks. Four weeks run with
other working-time rules (35 h, minimum break 20 min).

Usage (from the project folder; Tools/time-tracking-testdb.sh does this):
    python3 Tools/time-tracking-testdata.py > build/testdata/testdata.md
    python3 Tools/time-tracking-testdata.py --today 2026-12-13 --seed 20261117
    python3 Tools/time-tracking-testdata.py --db build/testdata/timetracking.db > testdata.md

With --db PATH the script also writes a fresh database in Barforge's schema (Tagwerk's
schema 3, user_version 3, application_id "BFTT") with exactly the rows Barforge stores
after importing the same Markdown, the sets of working-time rules (Markdown does not
carry them) and the marker row settings('barforge_testdata', 1).
"""

import argparse
import calendar
import datetime as dt
import os
import random
import sqlite3
import sys
from dataclasses import dataclass

SEED = 20261117
MONTHS = 18  # full calendar months before the current month
CYCLE = 6  # weeks after which the rule violations repeat
FRAME = (7 * 3600, 22 * 3600)
MIN_PAUSE = 15 * 60
MIN_REST = 11 * 3600
MAX_WORK = 10 * 3600
WEEK_TARGET = 39 * 3600
VACATION_DAYS = 30  # vacation days per year (half days count half)
TIME_OFF_DAYS = 6  # days of time off in lieu per year
SPECIAL_LEAVE_EVERY = 6  # months between two days of special leave
SPECIAL_LEAVE_OFFSET = 3  # months before the current one: the most recent special leave
SATURDAY_WORK = (4 * 3600, 6 * 3600 - 60)  # work on the Saturday before the special leave
WORK_SHARE = 0.25  # share of workdays with work away from the Mac
NO_BREAK_SHARE = 0.10  # share of workdays with more than 6 h of work without a break
H = 3600
M = 60
DAY = 24 * H
EARLIEST = 7 * H + 5 * M  # earliest start of normal days
LATEST_END = 20 * H  # latest end of normal days (rest period until 07:00)
WORK_RANGE = (5 * H + 15 * M, 9 * H + 45 * M)  # working time of normal days
# Working time of the days without a break: over 6 h, but under 9 h (else 45 min were needed)
NO_BREAK_RANGE = (6 * H + 10 * M, 8 * H + 45 * M)
NO_BREAK = "no_break"
# Markdown values (Tagwerk's German export format, read by Barforge's import)
WEEKDAYS = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
KIND_WORK = "Arbeit ohne Mac"
KIND_ABSENCE = "Abwesenheit"
KIND_COUNTING = "Erfassung"
COUNTED_FREE_DAY = "freier Tag, gezählt"
UNCOUNTED_FREE_DAY = "freier Tag, nicht gezählt"
SICK = "Krank"
MIN_WORK = 10 * M
WEEK_TOLERANCE = 8
HOLIDAY, VACATION, TIME_OFF, SPECIAL_LEAVE = "Feiertag", "Urlaub", "Zeitausgleich", "Sonderurlaub"
SATURDAY = "saturday"

# Rule violations: (week in the six-week cycle from 0, kinds on consecutive days,
# wanted weekdays 0=Mon)
SPECIALS = [
    (1, ("late_end", "early_start"), [1, 0, 2, 3]),
    (2, ("after_22",), [3, 2, 1, 0, 4]),
    (3, ("before_7",), [0, 1, 2, 3, 4]),
    (4, ("pause_20",), [2, 1, 3, 0, 4]),
    (4, ("pause_30_long",), [4, 3, 2, 1, 0]),
]
# Warnings (as Time Tracking reports them) the script checks for
REST = "rest period under 11 h"
OUTSIDE = "outside the working-time frame"
BREAK_30 = "break under 30 min"
BREAK_45 = "break under 45 min"
LONG_STRETCH = "over 6 h in one stretch"
OVER_10 = "over 10 h"
WEEKEND = "work on the weekend"
# Expected warnings per kind
EXPECTED = {
    "early_start": {REST},
    "after_22": {OUTSIDE},
    "before_7": {OUTSIDE},
    "pause_20": {BREAK_30},
    "pause_30_long": {BREAK_45},
    NO_BREAK: {BREAK_30},
    SATURDAY: {WEEKEND},
    "early_meeting": {OUTSIDE},
    "midnight": {OUTSIDE},
    "actual_threshold": {BREAK_45, OUTSIDE},
    "long_stretch": {LONG_STRETCH},
    "max_work": {OVER_10},
    "seconds": {WEEKEND},
}
VARIANTS = ["meeting", "call_pause", "other", "networking", "back_to_back", "call_morning", "call_evening"]
# Kinds entered afterwards in a lock: (duration in min from-to, note)
LOCKED = {
    "meeting": ((45, 90), "Meeting"),
    "other": ((30, 75), ""),
    "networking": ((30, 60), "Networking"),
    "back_to_back": ((51, 90), "Meeting"),  # split into meeting + call
}


# ---------- Calendar ----------------------------------------------------------


def easter(year):
    """Easter Sunday (Gregorian, anonymous algorithm)."""
    a, b, c = year % 19, year // 100, year % 100
    d, e = b // 4, b % 4
    f = (b + 8) // 25
    g = (b - f + 1) // 3
    h = (19 * a + b - d - g + 15) % 30
    i, k = c // 4, c % 4
    l = (32 + 2 * e + 2 * i - h - k) % 7
    m = (a + 11 * h + 22 * l) // 451
    month = (h + l - 7 * m + 114) // 31
    day = (h + l - 7 * m + 114) % 31 + 1
    return dt.date(year, month, day)


def holidays(year):
    """Nationwide German public holidays."""
    e = easter(year)
    return {
        dt.date(year, 1, 1),
        e - dt.timedelta(days=2),
        e + dt.timedelta(days=1),
        dt.date(year, 5, 1),
        e + dt.timedelta(days=39),
        e + dt.timedelta(days=50),
        dt.date(year, 10, 3),
        dt.date(year, 12, 25),
        dt.date(year, 12, 26),
    }


def workday_of(hol):
    return lambda d: d.weekday() < 5 and d not in hol


def monday_on_or_after(d):
    return d + dt.timedelta(days=-d.weekday() % 7)


def vacation_plan(year, hol, rng):
    """Vacation of a year: date -> half day? (VACATION_DAYS days in all)."""
    workday, plan = workday_of(hol), {}

    def take(days, half=False):
        for d in days:
            if workday(d) and d not in plan and used() + (0.5 if half else 1) <= VACATION_DAYS:
                plan[d] = half

    def used():
        return sum(0.5 if h else 1 for h in plan.values())

    def week(monday, days):
        return [monday + dt.timedelta(days=i) for i in range(days)]

    e = easter(year)
    take([dt.date(year, 12, 24), dt.date(year, 12, 31)], half=True)  # Christmas Eve, New Year's Eve
    take(dt.date(year, 12, d) for d in range(27, 31))
    take(e - dt.timedelta(days=k) for k in range(6, 2, -1))  # Holy Week up to Maundy Thursday
    take([e + dt.timedelta(days=40)])  # bridge day after Ascension Day
    summer = monday_on_or_after(dt.date(year, 7, 1)) + dt.timedelta(weeks=rng.randint(0, 5))
    take(week(summer, 7 * rng.choice([2, 3])))
    autumn = monday_on_or_after(dt.date(year, 10, 5)) + dt.timedelta(weeks=rng.randint(0, 3))
    take(week(autumn, 5))
    # The rest as single days, mostly on a Monday or Friday (long weekend).
    days = [dt.date(year, 1, 1) + dt.timedelta(days=i) for i in range(365 + calendar.isleap(year))]
    singles = [d for d in days if workday(d) and d not in plan]
    while used() < VACATION_DAYS and singles:
        d = rng.choice(singles)
        if d.weekday() in (0, 4) or rng.random() < 0.3:
            take([d])
        singles.remove(d)
    if used() != VACATION_DAYS:
        raise NoFit(f"{year}: not enough vacation days")
    return plan


def time_off_plan(year, hol, taken, rng):
    """Time off in lieu of a year: bridge days first, then Fridays (without vacation `taken`)."""
    workday = workday_of(hol)
    days = [dt.date(year, 1, 1) + dt.timedelta(days=i) for i in range(365 + calendar.isleap(year))]
    free = [d for d in days if workday(d) and d not in taken]
    bridges = [
        d for d in free
        if (d.weekday() == 4 and d - dt.timedelta(days=1) in hol)
        or (d.weekday() == 0 and d + dt.timedelta(days=1) in hol)
    ]
    fridays = [d for d in free if d.weekday() == 4 and d not in bridges]
    rng.shuffle(bridges)
    rng.shuffle(fridays)
    return set((bridges + fridays)[:TIME_OFF_DAYS])


def plan_absences(first, last, hol, rng):
    """Absences within the period: date -> (kind, half day?). Only workdays (Mon-Fri)."""
    out = {}
    for year in range(first.year, last.year + 1):
        vacation = vacation_plan(year, hol, rng)
        time_off = time_off_plan(year, hol, vacation, rng)
        for d, half in vacation.items():
            out[d] = (VACATION, half)
        for d in time_off:
            out[d] = (TIME_OFF, False)
        for d in holidays(year):
            if d.weekday() < 5:
                out[d] = (HOLIDAY, False)
    return {d: a for d, a in out.items() if first <= d <= last}


def special_leave_plan(first, last, hol, absences, rng):
    """Special leave every SPECIAL_LEAVE_EVERY months: date of the special leave -> the
    Saturday before it (in the week before), on which 4 to 6 h are worked.

    The months count backwards from the current month (that of `last + 1`): 3, 9, 15 ...
    months before it. Picked is a workday without a holiday and without another absence
    whose Saturday of the week before lies within the period and is no holiday."""
    today = last + dt.timedelta(days=1)
    current = today.year * 12 + today.month - 1
    out = {}
    back = SPECIAL_LEAVE_OFFSET
    while True:
        year, month0 = divmod(current - back, 12)
        start = dt.date(year, month0 + 1, 1)
        if start < first.replace(day=1):
            break
        end = dt.date(year + (month0 == 11), (month0 + 1) % 12 + 1, 1) - dt.timedelta(days=1)
        days = [start + dt.timedelta(days=i) for i in range((end - start).days + 1)]
        saturday = lambda d: d - dt.timedelta(days=d.weekday() + 2)
        candidates = [
            d for d in days
            if first <= saturday(d) and d <= last and d.weekday() < 5
            and d not in hol and d not in absences and saturday(d) not in hol
        ]
        # With four or five regular days at least four more hours on Saturday
        # still fit into the +/- 8 % band of the whole week.
        candidates = [d for d in candidates if sum(
            saturday(d) - dt.timedelta(days=i) not in absences
            for i in range(1, 6)
        ) >= 4]
        if not candidates:
            raise NoFit(f"{start}: no free Saturday before the special leave")
        d = rng.choice(candidates)
        out[d] = saturday(d)
        back += SPECIAL_LEAVE_EVERY
    return out


def absence_label(kind, half):
    return f"{kind} (halber Tag)" if half else kind


def period_for(today):
    """(first day, last day): the first of the month 18 months before the current one up to yesterday."""
    months = today.year * 12 + today.month - 1 - MONTHS
    return dt.date(months // 12, months % 12 + 1, 1), today - dt.timedelta(days=1)


# ---------- Expected times and rules --------------------------------------------


@dataclass(frozen=True)
class Rules:
    weekly: int = WEEK_TARGET
    min_pause: int = MIN_PAUSE

    @property
    def daily(self):
        return self.weekly // 5


def rule_history(first):
    # Four full weeks part-time, then today's rules again.
    start = monday_on_or_after(first) + dt.timedelta(weeks=16)
    return {dt.date.min: Rules(), start: Rules(35 * H, 20 * M),
            start + dt.timedelta(weeks=4): Rules()}


def rules_on(history, date):
    return history[max(d for d in history if d <= date)]


def target_on(history, absences, date):
    if date.weekday() >= 5:
        return 0
    target = rules_on(history, date).daily
    kind, half = absences.get(date, (None, False))
    if kind is None or kind == TIME_OFF:
        return target
    return target // 2 if half else 0


def shown(spans):
    """Cut every shown time to minutes first, then add up."""
    return sum((t // M - f // M) * M for f, t in spans)


def signed_time(seconds):
    return ("+" if seconds >= 0 else "-") + f"{abs(seconds) // H}:{abs(seconds) % H // M:02d}"


def union(spans):
    out = []
    for f, t in sorted(spans):
        if out and f <= out[-1][1]:
            out[-1] = (out[-1][0], max(out[-1][1], t))
        else:
            out.append((f, t))
    return out


def fill_gaps(spans, min_pause):
    out = []
    for f, t in union(spans):
        if out and f - out[-1][1] < min_pause:
            out[-1] = (out[-1][0], max(out[-1][1], t))
        else:
            out.append((f, t))
    return out


def clip(spans, lo, hi):
    return [(max(f, lo), min(t, hi)) for f, t in spans if min(t, hi) > max(f, lo)]


class Day:
    def __init__(self, periods, blocks=(), kind=None, *, start=None, end=None,
                 breaks=(), expected=None, counting=None):
        self.periods = list(periods)
        self.blocks = list(blocks)
        self.kind = kind
        self.start, self.end = start, end
        self.breaks = list(breaks)
        self.counting = counting
        # Fixed cases name the expected blocks, so the rules for corrections in
        # TTDay.unframedSpans need not be rebuilt here.
        self.expected = expected
        self.min_pause = MIN_PAUSE

    def shift(self, by):
        self.periods = [(f + by, t + by) for f, t in self.periods]
        self.blocks = [(f + by, t + by, n) for f, t, n in self.blocks]

    def first(self):
        return min([f for f, _ in self.periods] + [f for f, _, _ in self.blocks])

    def last(self):
        return max([t for _, t in self.periods] + [t for _, t, _ in self.blocks])

    def unframed(self):
        if self.expected is not None:
            return self.expected
        return fill_gaps(self.periods + [(f, t) for f, t, _ in self.blocks], self.min_pause)

    def spans(self):
        return clip(self.unframed(), *FRAME)

    def work(self):
        return shown(self.spans())

    def pause(self):
        spans = self.spans()
        return shown([(a[1], b[0]) for a, b in zip(spans, spans[1:])])

    def outside(self):
        all_ = self.unframed()
        out = clip(all_, 0, FRAME[0]) + clip(all_, FRAME[1], DAY)
        return [s for s in out if s[1] - s[0] >= M]

    def actual(self):
        return union(self.spans() + self.outside())


def warnings(days):
    """Warnings per day like TTWarning.dayWarnings, to check the planning."""
    out, prev = {}, None
    for d, day in sorted(days.items()):
        spans, found = day.actual(), set()
        work = sum(t - f for f, t in spans)
        pause = stretch = longest = 0
        for i, (f, t) in enumerate(spans):
            if i and f - spans[i - 1][1] >= 15 * M:
                pause += f - spans[i - 1][1]
                stretch = 0
            stretch += t - f
            longest = max(longest, stretch)
        if work > 9 * H and pause < 45 * M:
            found.add(BREAK_45)
        elif work > 6 * H and pause < 30 * M:
            found.add(BREAK_30)
        if longest > 6 * H and pause > 0:
            found.add(LONG_STRETCH)
        if work > MAX_WORK:
            found.add(OVER_10)
        if spans and prev is not None:
            rest = (d - prev[0]).days * DAY + spans[0][0] - prev[1]
            if rest < MIN_REST:
                found.add(REST)
        if day.outside():
            found.add(OUTSIDE)
        if day.spans() and d.weekday() >= 5:
            found.add(WEEKEND)
        if found:
            out[d] = found
        if spans:
            prev = (d, spans[-1][1])
    return out


# ---------- Building days -------------------------------------------------------


def counts(lock, min_pause):
    """Does a lock count as working time? (short, or entered as work away from the Mac)"""
    _, dur, note = lock
    return note is not None or dur < min_pause


def build_day(start, work, locks, min_pause=MIN_PAUSE):
    """Periods (unlocked) and work away from the Mac for one day.

    `work` is the counted working time of the periods including the locks that count.
    `locks` are (position in counted working time, duration, note): note None = a normal
    lock (from 15 min a break), otherwise entered afterwards as work away from the Mac."""
    periods, blocks, t, elapsed = [], [], start, 0
    for lock in sorted(locks, key=lambda l: l[0]):
        pos, dur, note = lock
        run = pos - elapsed
        assert run > 0, (start, work, locks)
        periods.append((t, t + run))
        if note is not None:
            blocks.append((t + run, t + run + dur, note))
        t += run + dur
        elapsed = pos + (dur if counts(lock, min_pause) else 0)
    assert work > elapsed, (start, work, locks)
    periods.append((t, t + (work - elapsed)))
    return periods, blocks


def free_pos(rng, lo, hi, dur, note, taken, min_pause, gap=30 * M):
    """Position for a lock at a distance from the others (or None)."""
    if hi < lo:
        return None
    own = dur if counts((0, dur, note), min_pause) else 0
    for _ in range(50):
        pos = rng.randint(lo, hi)
        if all(
            pos > p + (d if counts((p, d, n), min_pause) else 0) + gap or pos + own + gap < p
            for p, d, n in taken
        ):
            return pos
    return None


def short_locks(rng, work, taken, min_pause):
    """0-3 short locks (3-12 min) spread over the day, not close to other locks."""
    out = []
    for _ in range(rng.randint(0, 3)):
        dur = rng.randint(3 * M, 12 * M) + rng.randint(0, 59)
        pos = free_pos(rng, 45 * M, work - 45 * M, dur, None, taken + out, min_pause)
        if pos is not None:
            out.append((pos, dur, None))
    return out


def normal_day(rng, work, variant, min_start, min_pause):
    """A day with `work` counted working time; `variant` is the kind of work away from the
    Mac, NO_BREAK (worked through: no lock of 15 min or more - the day's only rule
    violation) or None. Returns None when the kind does not fit into the day."""
    call = rng.randint(15, 40) * M if variant in ("call_morning", "call_evening") else 0
    pwork = work - call  # working time of the periods
    start = int(min(max(rng.gauss(8 * H, 35 * M), EARLIEST), 9 * H + 30 * M)) + rng.randint(0, 59)
    locks = []
    if variant == NO_BREAK:
        pass  # no lunch break and no coffee break, only short locks
    elif work > 6 * H or rng.random() < 0.5:
        # Lunch break around 12-13 h; from 9 h of work at least 45 min
        lunch = rng.randint(45, 60) if work > 9 * H else rng.randint(30, 55)
        pos = min(max(12 * H + rng.randint(0, 50) * M - start, 3 * H), pwork - 2 * H)
        # At most six hours after the lunch break as well.
        pos = max(pos, pwork - 6 * H)
        locks.append((pos, lunch * M, None))
    if variant != NO_BREAK and work > 6 * H and rng.random() < 0.3:
        # Coffee break in the afternoon (counts as a break)
        locks.append((int(pwork * 0.8), rng.randint(min_pause // M, 22) * M, None))
    if variant == "call_pause" or variant in LOCKED:
        if variant == "call_pause":
            dur, note = rng.randint(20, 35) * M + rng.randint(0, 59), "Telefonat"
        else:
            (lo, hi), note = LOCKED[variant]
            dur = rng.randint(lo, hi) * M
        pos = free_pos(rng, 75 * M, pwork - dur - 60 * M, dur, note, locks, min_pause)
        if pos is None:
            return None
        locks.append((pos, dur, note))
    locks += short_locks(rng, pwork, locks, min_pause)
    day = Day(*build_day(start, pwork, locks, min_pause), kind=variant)
    if variant == "call_morning":
        gap = rng.randint(20, 45) * M + rng.randint(0, 59)
        first = day.first()
        day.blocks.insert(0, (first - gap - call, first - gap, "Telefonat"))
    elif variant == "call_evening":
        gap = rng.randint(30, 75) * M + rng.randint(0, 59)
        last = day.last()
        day.blocks.append((last + gap, last + gap + call, rng.choice(["Telefonat", "Telefonat", "Meeting"])))
    # move into the allowed time: not before 07:00 or before the end of the rest period,
    # done by 20:00 at the latest
    lower = max(EARLIEST, min_start)
    if day.first() < lower:
        day.shift(lower - day.first() + rng.randint(0, 15 * M))
    if day.last() > LATEST_END:
        day.shift(-min(day.last() - LATEST_END, day.first() - lower))
    if day.last() > LATEST_END:
        return None
    # Whole locks keep the bounds of the Mac to the second. Only calls entered
    # freely outside a lock start on full minutes.
    if variant == "back_to_back":
        # Only the cut within the lock is set to a full minute.
        (f, t, _), = day.blocks
        cut = rng.randint((f + M - 1) // M + 30, t // M - 20) * M
        day.blocks = [(f, cut, "Meeting"), (cut, t, "Telefonat")]
    elif variant in ("call_morning", "call_evening"):
        day.blocks = [(f // M * M, t // M * M, n) for f, t, n in day.blocks]
    return day


def saturday_day(rng, min_start, min_pause, work):
    """Work on the Saturday before the special leave: 4 to 6 h in one go from 9-10:30 h
    (after the rest period), interrupted at most by short locks under 15 min."""
    start = max(rng.randint(9 * H, 10 * H + 30 * M), min_start) + rng.randint(0, 59)
    locks = short_locks(rng, work, [], min_pause)
    return Day(*build_day(start, work, locks, min_pause), kind=SATURDAY, counting=COUNTED_FREE_DAY)


def special_day(rng, kind):
    """Days with a rule violation."""
    s = rng.randint(0, 59)
    if kind == "late_end":  # ends 21:2x - with "early_start" on the next day < 11 h of rest
        p = build_day(11 * H + 40 * M + s, 9 * H, [(4 * H, 45 * M + 13, None), (7 * H, 6 * M + 40, None)])
    elif kind == "early_start":
        p = build_day(7 * H + 4 * M + s, 8 * H, [(5 * H, 40 * M + 7, None)])
    elif kind == "after_22":
        p = build_day(13 * H + 40 * M + s, 8 * H + 30 * M, [(4 * H + 30 * M, 45 * M + 21, None)])
    elif kind == "before_7":
        p = build_day(6 * H + 12 * M + s, 8 * H + 40 * M, [(6 * H, 40 * M + 30, None)])
    elif kind == "pause_20":
        p = build_day(8 * H + 2 * M + s, 7 * H, [(4 * H, 20 * M + 15, None)])
    elif kind == "pause_30_long":
        p = build_day(7 * H + 30 * M + s, 9 * H + 20 * M, [(4 * H + 30 * M, 30 * M + 40, None), (2 * H, 8 * M, None)])
    else:
        raise ValueError(kind)
    return Day(*p, kind=kind)


# ---------- Planning the period -------------------------------------------------


class NoFit(Exception):
    """A day cannot be built within the rules with this seed."""


def place_specials(mondays, workdays, current):
    """Date -> kind of rule violation (the wanted day, otherwise another day of the week).

    `current` is the Monday of the current week; from it the six-week cycles in which
    the violations repeat count backwards."""
    out = {}
    for monday in mondays:
        position = (monday - current).days // 7 % CYCLE
        for week, kinds, candidates in SPECIALS:
            if week != position:
                continue
            for wd in candidates:
                dates = [monday + dt.timedelta(days=wd + i) for i in range(len(kinds))]
                if all(d in workdays and d not in out and d.weekday() < 5 for d in dates):
                    out.update(zip(dates, kinds))
                    break
    return out


def scenarios():
    """Times fixed independently, for sequences of actions that are easy to get wrong."""
    def t(h, m=0):
        return h * H + m * M

    return {
        # The same lunch lock edited in three ways. The expected times do not
        # depend on what the generator computes, on purpose.
        "automatic_pause": Day([(t(8), t(12) + 37), (t(13) + 12, t(17))],
                               expected=[(t(8), t(12) + 37), (t(13) + 12, t(17))]),
        "mixed_pause": Day([(t(8), t(10)), (t(13), t(17))], [(t(10), t(12), "Meeting")],
                           breaks=[(t(11, 45), t(12))],
                           expected=[(t(8), t(11, 45)), (t(13), t(17))]),
        "shortened_pause": Day([(t(8), t(12)), (t(13), t(17))],
                               [(t(12), t(12, 15), "Telefonat"), (t(12, 45), t(13), "Telefonat")],
                               expected=[(t(8), t(12, 15)), (t(12, 45), t(17))]),
        "manual": Day([], start=t(8), end=t(16, 30), breaks=[(t(12), t(12, 30))],
                      expected=[(t(8), t(12)), (t(12, 30), t(16, 30))]),
        "early_meeting": Day([], [(t(6), t(9), "Meeting")], start=t(6), end=t(14, 45),
                             breaks=[(t(6, 15), t(6, 35)), (t(12), t(12, 30))],
                             expected=[(t(6), t(6, 15)), (t(6, 35), t(12)), (t(12, 30), t(14, 45))]),
        "meeting_pause": Day([], [(t(8), t(16, 30), "Meeting")], breaks=[(t(12), t(12, 30))],
                             expected=[(t(8), t(12)), (t(12, 30), t(16, 30))]),
        "both_sides": Day([(t(8), t(18))], [(t(7, 30), t(8), "Telefonat"), (t(18), t(18, 30), "Meeting")],
                          start=t(9), end=t(17), breaks=[(t(12), t(12, 30))],
                          expected=[(t(7, 30), t(8)), (t(9), t(12)), (t(12, 30), t(17)), (t(18), t(18, 30))]),
        "start_only": Day([], [(t(7), t(7, 30), "Telefonat"), (t(14), t(15, 30), "Meeting")],
                          start=t(8), breaks=[(t(12), t(12, 30))],
                          expected=[(t(7), t(7, 30)), (t(8), t(12)), (t(12, 30), t(15, 30))]),
        "end_only": Day([], [(t(8, 30), t(10), "Meeting"), (t(17), t(17, 30), "Telefonat")],
                        end=t(16), breaks=[(t(12), t(12, 30))],
                        expected=[(t(8, 30), t(12)), (t(12, 30), t(16)), (t(17), t(17, 30))]),
        "midnight": Day([], start=t(13, 45), end=DAY, breaks=[(t(18), t(18, 45))],
                        expected=[(t(13, 45), t(18)), (t(18, 45), DAY)]),
        "actual_threshold": Day([(t(6), t(15, 45))], breaks=[(t(11, 30), t(12))],
                                expected=[(t(6), t(11, 30)), (t(12), t(15, 45))]),
        "long_stretch": Day([(t(8), t(14, 15)), (t(15), t(16, 45))]),
        "max_work": Day([(t(8), t(13)), (t(13, 45), t(19))]),
        "short_call": Day([(t(8), t(12)), (t(12, 45), t(16, 30))],
                          [(t(12), t(12, 10), "Telefonat")]),
        # The first lock is too short with a minimum break of 20 minutes.
        "part_time": Day([(t(8), t(10)), (t(10, 15), t(12)), (t(12, 30), t(15, 30))],
                         expected=[(t(8), t(12)), (t(12, 30), t(15, 30))]),
        "uncounted": Day([(t(10), t(12))], counting=UNCOUNTED_FREE_DAY, expected=[]),
        "seconds": Day([(t(11) + 10, t(11) + 50)], counting=COUNTED_FREE_DAY),
    }


def place_scenarios(weeks, history, specials, saturdays, hol, last):
    """At most one fixed case per week. Absences come first."""
    fixed = {}
    reserved = set()
    for kind, day in scenarios().items():
        day.kind = kind
        for monday, week in reversed(list(weeks.items())):
            if monday in reserved or monday + dt.timedelta(days=6) > last:
                continue
            if (rules_on(history, monday).min_pause > MIN_PAUSE) != (kind == "part_time"):
                continue
            if kind in ("seconds", "uncounted"):
                date = monday + dt.timedelta(days=5 if kind == "seconds" else 6)
                if date in saturdays or date in hol:
                    continue
            else:
                if kind == "part_time":
                    candidates = [d for d in week if d not in specials
                                  and specials.get(d - dt.timedelta(days=1)) != "after_22"]
                    if not candidates:
                        continue
                    date = candidates[0]
                elif len(week) < 4 or any(d in specials for d in week):
                    continue
                else:
                    wd = 4 if kind == "midnight" else 0 if kind in ("early_meeting", "actual_threshold") else 2
                    date = monday + dt.timedelta(days=wd)
                if date not in week or (kind == "midnight" and date + dt.timedelta(days=1) in saturdays):
                    continue
            fixed[date] = day
            reserved.add(monday)
            break
        else:
            raise NoFit(f"No free day for {kind}")
    return fixed


def week_limits(target):
    """Allowed full minutes, rounded inwards."""
    return ((target * (100 - WEEK_TOLERANCE) + 100 * M - 1) // (100 * M) * M,
            target * (100 + WEEK_TOLERANCE) // (100 * M) * M)


def distribute(rng, total, bounds):
    """Spreads the rest of the budget so that it always lasts for the days left."""
    remaining = total
    for i, (lo, hi) in enumerate(bounds):
        rest = bounds[i + 1:]
        low = max(lo, remaining - sum(b for _, b in rest))
        high = min(hi, remaining - sum(a for a, _ in rest))
        wish = round(rng.gauss(remaining / (len(rest) + 1), H) / M) * M
        value = max(low, min(high, wish))
        yield value
        remaining -= value


def generate(first, last, seed):
    rng = random.Random(seed)
    history = rule_history(first)
    hol = set().union(*(holidays(y) for y in range(first.year, last.year + 1)))
    absences = plan_absences(first, last, hol, rng)
    special_leave = special_leave_plan(first, last, hol, absences, rng)
    for d in special_leave:
        absences[d] = (SPECIAL_LEAVE, False)
    saturdays = set(special_leave.values())
    half_days = {d for d, (_, half) in absences.items() if half}
    all_days = [first + dt.timedelta(days=i) for i in range((last - first).days + 1)]
    workdays = [d for d in all_days if d.weekday() < 5 and d not in absences]
    # Sick on two workdays in a row.
    sick = next(d for d in workdays if d.weekday() == 1 and d + dt.timedelta(days=1) in workdays)
    for d in (sick, sick + dt.timedelta(days=1)):
        absences[d] = (SICK, False)
        workdays.remove(d)

    weeks = {}
    for d in all_days:
        monday = d - dt.timedelta(days=d.weekday())
        week = weeks.setdefault(monday, [])
        if d in workdays:
            week.append(d)
    today = last + dt.timedelta(days=1)
    specials = place_specials([m for m in weeks if m >= first], set(workdays),
                              today - dt.timedelta(days=today.weekday()))
    fixed = place_scenarios(weeks, history, specials, saturdays, hol, last)
    for d, kind in specials.items():
        fixed[d] = special_day(rng, kind)

    # The fixed cases count towards the share; the rest is spread evenly.
    free = [d for d in workdays if d not in fixed]
    count = round(len(workdays) * WORK_SHARE) - sum(bool(day.blocks) for day in fixed.values())
    variants = VARIANTS[:]
    rng.shuffle(variants)
    picks = [rng.choice(free[i * len(free) // count:(i + 1) * len(free) // count]) for i in range(count)]
    away = dict(zip(picks, (variants * count)[:count]))
    free = [d for d in free if d not in away]
    count = round(len(workdays) * NO_BREAK_SHARE)
    no_break = {rng.choice(free[i * len(free) // count:(i + 1) * len(free) // count]) for i in range(count)}

    # Time off in lieu goes to the balance, not to the budget for presence.
    cost = sum(target_on(history, absences, d) for d, (kind, _) in absences.items() if kind == TIME_OFF)
    extra = cost / len(workdays)
    plan, saturday_work, account = {}, {}, 0
    for monday, week in weeks.items():
        in_week = lambda d: 0 <= (d - monday).days < 7
        daily = rules_on(history, monday).daily
        account -= daily * sum(1 for d, (k, _) in absences.items() if k == TIME_OFF and in_week(d))
        half = sorted(d for d in half_days if in_week(d))
        for d in half:
            plan[d] = daily // 2 + rng.randint(-10, 10) * M
        target = daily * len(week) + daily // 2 * len(half)
        low, high = week_limits(target)
        saturday = monday + dt.timedelta(days=5)
        if saturday in saturdays:
            # The hours of the week include the Saturday, the balance does not.
            # Both are to keep the pro rata budget.
            max_extra = min(SATURDAY_WORK[1], high - low)
            if max_extra < SATURDAY_WORK[0]:
                raise NoFit(f"{saturday}: week before too short for Saturday work")
            saturday_work[saturday] = rng.randint(SATURDAY_WORK[0] // M, max_extra // M) * M
            high -= saturday_work[saturday]
        # In very short weeks a fixed violation alone can break the weekly
        # budget. Then the budget comes first.
        while True:
            opened = [d for d in week if d not in fixed]
            bounds = []
            for d in opened:
                lo, hi = NO_BREAK_RANGE if d in no_break else WORK_RANGE
                if specials.get(d - dt.timedelta(days=1)) == "after_22":
                    hi = min(hi, 8 * H)
                bounds.append((lo, hi))
            used = sum(plan[d] for d in half) + sum(fixed[d].work() for d in week if d in fixed)
            lo = max(low - used, sum(a for a, _ in bounds))
            hi = min(high - used, sum(b for _, b in bounds))
            if lo <= hi:
                break
            removable = [d for d in week if d in specials and d in fixed]
            if not removable:
                raise NoFit(f"{monday}: weekly budget out of reach")
            for d in removable:
                del fixed[d]
        wish = rng.uniform(low, high) + extra * len(week) - .3 * account
        rest = min(hi, max(lo, round((wish - used) / M) * M))
        plan.update(zip(opened, distribute(rng, rest, bounds)))
        account += used + rest - target

    days, prev = {}, None
    for d in sorted(set(plan) | set(fixed) | saturdays):
        rules = rules_on(history, d)
        min_start = 0
        if prev is not None:
            min_start = prev[1] + MIN_REST - (d - prev[0]).days * DAY + rng.randint(5, 25) * M
        if d in fixed:
            day = fixed[d]
        elif d in saturdays:
            day = saturday_day(rng, min_start, rules.min_pause, saturday_work[d])
        else:
            variant = NO_BREAK if d in no_break else away.get(d)
            for _ in range(20):
                day = normal_day(rng, plan[d], variant, min_start, rules.min_pause)
                if day is not None:
                    break
            if day is None:
                raise NoFit(f"{d}: no fitting course of the day for {variant}")
        day.min_pause = rules.min_pause
        days[d] = day
        actual = day.actual()
        if actual:
            prev = (d, actual[-1][1])
    return days, hol, absences, special_leave


def expected_warnings(days):
    out = {}
    for d, day in days.items():
        if day.kind in EXPECTED:
            out[d] = EXPECTED[day.kind]
    return out


def no_break_days(days):
    return [d for d in sorted(days) if days[d].kind == NO_BREAK]


def no_break_ok(days):
    """Days without a break are a single actual block of work."""
    for d in no_break_days(days):
        spans = days[d].actual()
        if len(spans) != 1 or spans[0][1] - spans[0][0] <= 6 * H:
            return False
    return True


# ---------- Output --------------------------------------------------------------


def clock(s):
    return f"{s // 3600:02d}:{s % 3600 // 60:02d}:{s % 60:02d}"


def date_cell(d):
    return f"{WEEKDAYS[d.weekday()]}, {d:%d.%m.%Y}"


def write_markdown(out, days, absences, first, last, seed):
    # The header names Tagwerk's script: the fixtures in Tests/Fixtures/TimeTracking were
    # made with it, and the output stays byte-identical to Tagwerk's.
    out.write(f"# Tagwerk – Testdaten {first:%d.%m.%Y} bis {last:%d.%m.%Y}\n\n")
    out.write(f"Erzeugt mit testdata/generate_testdata.py (Startwert {seed}).\n\n")
    out.write("## Korrekturen\n\n")

    out.write("| Datum | Art | Von | Bis | Notiz |\n|:------|:----|:---:|:---:|:------|\n")
    for d in sorted(set(days) | set(absences)):
        if d in absences:
            out.write(f"| {date_cell(d)} | {KIND_ABSENCE} | – | – | {absence_label(*absences[d])} |\n")
        if d not in days:
            continue
        day = days[d]
        for label, value in (("Arbeitsbeginn", day.start), ("Feierabend", day.end)):
            if value is not None:
                out.write(f"| {date_cell(d)} | {label} | {clock(value)} | – | |\n")
        for f, t in day.breaks:
            out.write(f"| {date_cell(d)} | Pause | {clock(f)} | {clock(t)} | |\n")
        for f, t, note in day.blocks:
            out.write(f"| {date_cell(d)} | {KIND_WORK} | {clock(f)} | {clock(t)} | {note} |\n")
        if day.counting is not None:
            out.write(f"| {date_cell(d)} | {KIND_COUNTING} | – | – | {days[d].counting} |\n")
    out.write("\n## Erfasste Perioden\n\n| Datum | Von | Bis |\n|:------|:---:|:---:|\n")
    for d in sorted(days):
        for f, t in days[d].periods:
            out.write(f"| {date_cell(d)} | {clock(f)} | {clock(t)} |\n")


REPORT_WEEKDAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
REPORT_KINDS = {
    HOLIDAY: "holiday", VACATION: "vacation", TIME_OFF: "time off in lieu", SPECIAL_LEAVE: "special leave",
    SICK: "sick",
}


def report_date(d):
    return f"{REPORT_WEEKDAYS[d.weekday()]} {d:%d.%m.%Y}"


def report_absence(kind, half):
    return f"{REPORT_KINDS[kind]} (half day)" if half else REPORT_KINDS[kind]


def weeks(days, absences, history):
    """Work on workdays and weekends and the pro rata budget per week."""
    totals = {}
    for d, day in sorted(days.items()):
        week = d.isocalendar()[:2]
        work, weekend, target = totals.get(week, (0, 0, 0))
        if d.weekday() < 5:
            work += day.work()
            target += target_on(history, absences, d)
        else:
            weekend += day.work()
        totals[week] = work, weekend, target
    return totals


@dataclass
class Dataset:
    first: dt.date
    last: dt.date
    seed: int
    days: dict
    absences: dict
    special_leave: dict
    history: dict

    @property
    def dates(self):
        return sorted(set(self.days) | set(self.absences))

    def balance(self):
        # Time off in lieu goes off the account. Work on the weekend does not count.
        return sum((self.days[d].work() if d in self.days else 0)
                   - target_on(self.history, self.absences, d)
                   for d in self.dates if d.weekday() < 5)

    def write(self, out):
        write_markdown(out, self.days, self.absences, self.first, self.last, self.seed)

    def check(self):
        cases = {day.kind for day in self.days.values()}
        missing = (set(scenarios()) | set(VARIANTS)) - cases
        if missing:
            raise NoFit(f"Missing cases: {sorted(missing)}")
        for i in range((self.last - self.first).days + 1):
            d = self.first + dt.timedelta(days=i)
            if d.weekday() < 5 and d not in self.days and d not in self.absences:
                raise NoFit(f"{d}: workday without an entry")
        for d, day in self.days.items():
            if day.kind == "back_to_back" and day.blocks[0][1] % M:
                raise NoFit(f"{d}: cut between two activities not on a full minute")
            if day.kind in LOCKED or day.kind == "call_pause":
                gap = (day.blocks[0][0], day.blocks[-1][1])
                if gap not in [(a[1], b[0]) for a, b in zip(day.periods, day.periods[1:])]:
                    raise NoFit(f"{d}: work away from the Mac differs from the lock")
            for f, t, _ in day.blocks:
                if t - f < MIN_WORK or any(f < b and a < t for a, b in day.periods):
                    raise NoFit(f"{d}: wrong bounds of work away from the Mac")
        for week, (work, weekend, target) in weeks(self.days, self.absences, self.history).items():
            lo, hi = week_limits(target)
            if not lo <= work <= work + weekend <= hi:
                raise NoFit(f"{week}: weekly budget not kept")
        found = warnings(self.days)
        expected = expected_warnings(self.days)
        if found != expected:
            d = next(d for d in sorted(found.keys() | expected.keys()) if found.get(d) != expected.get(d))
            raise NoFit(f"{d}: {found.get(d)} instead of {expected.get(d)}")
        if not no_break_ok(self.days):
            raise NoFit("wrong day without a break")

    def report(self):
        """Overview on stderr: rules, week totals, absences, cases and warnings."""
        def log(text):
            print(text, file=sys.stderr)

        log(f"Period {self.first:%d.%m.%Y} to {self.last:%d.%m.%Y}, seed {self.seed}")
        for d, rules in self.history.items():
            label = f"from {d:%d.%m.%Y}" if d != dt.date.min else "at first"
            log(f"Rules {label}: {rules.weekly // H} h a week, minimum break {rules.min_pause // M} min")
        for (year, week), (work, weekend, target) in sorted(weeks(self.days, self.absences, self.history).items()):
            if target:
                total = work + weekend
                log(f"  W{week:02d}/{year}: {clock(total)[:5]} h of {clock(target)[:5]} h ({(total / target - 1) * 100:+.1f} %)")
        log(f"Time account at the end: {signed_time(self.balance())} h")
        log(f"{len(self.absences)} absences:")
        for d, absence in sorted(self.absences.items()):
            log(f"  {report_date(d)}  {report_absence(*absence)}")
        for d, sat in sorted(self.special_leave.items()):
            log(f"Special leave {report_date(d)}, Saturday work {report_date(sat)}: {clock(self.days[sat].work())[:5]} h")
        weekdays = [day for d, day in self.days.items() if d.weekday() < 5]
        away = sum(bool(day.blocks) for day in weekdays)
        log(f"Work away from the Mac on {away} of {len(weekdays)} workdays.")
        log(f"More than 6 h without a break on {len(no_break_days(self.days))} workdays.")
        log("Fixed cases:")
        cases = scenarios()
        for d, day in sorted(self.days.items()):
            if day.kind in cases:
                log(f"  {report_date(d)}  {day.kind}")
        log("Expected warnings:")
        for d, found in sorted(expected_warnings(self.days).items()):
            log(f"  {report_date(d)}  {', '.join(sorted(found))}")


def dataset(today, seed=SEED):
    first, last = period_for(today)
    reason = None
    for attempt in range(seed, seed + 100):
        try:
            days, _, absences, special_leave = generate(first, last, attempt)
            result = Dataset(first, last, attempt, days, absences, special_leave, rule_history(first))
            result.check()
            return result
        except NoFit as error:
            reason = error
    raise NoFit(f"No fitting test data after 100 tries. Last problem: {reason}")


# ---------- Database (Barforge's TimeTrackingDatabase) ----------------------------

SCHEMA_VERSION = 3
APPLICATION_ID = 0x42465454  # "BFTT", TimeTrackingDatabase.applicationID
TESTDATA_KEY = "barforge_testdata"  # marker row in `settings`: the database holds test data
DAY_END = 86_400  # TTLimits.dayEnd
# TTAbsenceKind.id and TTFreeDay.id
ABSENCE_IDS = {VACATION: 1, SICK: 2, HOLIDAY: 3, TIME_OFF: 4, SPECIAL_LEAVE: 5}
FREE_DAY_IDS = {UNCOUNTED_FREE_DAY: 0, COUNTED_FREE_DAY: 1}
WORKDAYS = 0b0011111  # Mon-Fri, TTLimits.allWorkdays

# The statements of TimeTrackingDatabase.initSchema, in its order for a new file.
SCHEMA_ABSENCES = """CREATE TABLE IF NOT EXISTS absences (
    date TEXT PRIMARY KEY,
    kind INTEGER NOT NULL,
    half INTEGER NOT NULL DEFAULT 0
) WITHOUT ROWID;"""
SCHEMA_FREE_DAYS = """CREATE TABLE IF NOT EXISTS auto_counting (
    date TEXT PRIMARY KEY,
    counts INTEGER NOT NULL
) WITHOUT ROWID;"""
SCHEMA_WORK_RULES = """CREATE TABLE IF NOT EXISTS work_rules (
    valid_from TEXT PRIMARY KEY,
    min_pause_s INTEGER NOT NULL,
    weekly_target_s INTEGER NOT NULL,
    frame_from_s INTEGER NOT NULL,
    frame_to_s INTEGER NOT NULL,
    workdays INTEGER NOT NULL,
    free_days_count INTEGER NOT NULL DEFAULT 0
) WITHOUT ROWID;"""
SCHEMA_SETTINGS = """CREATE TABLE IF NOT EXISTS settings (
    key TEXT PRIMARY KEY,
    value INTEGER NOT NULL
) WITHOUT ROWID;"""
SCHEMA_WORK = """CREATE TABLE IF NOT EXISTS work_blocks (
    date TEXT NOT NULL,
    idx INTEGER NOT NULL,
    from_s INTEGER NOT NULL,
    to_s INTEGER NOT NULL,
    note TEXT NOT NULL DEFAULT '',
    PRIMARY KEY (date, idx)
) WITHOUT ROWID;"""
SCHEMA_BASE = ("""CREATE TABLE periods (
    date TEXT NOT NULL,
    idx INTEGER NOT NULL,
    from_s INTEGER NOT NULL,
    to_s INTEGER NOT NULL,
    PRIMARY KEY (date, idx)
) WITHOUT ROWID;""", """CREATE TABLE breaks (
    date TEXT NOT NULL,
    idx INTEGER NOT NULL,
    from_s INTEGER NOT NULL,
    to_s INTEGER,
    PRIMARY KEY (date, idx)
) WITHOUT ROWID;""", """CREATE TABLE day_marks (
    date TEXT PRIMARY KEY,
    start_s INTEGER,
    end_s INTEGER
) WITHOUT ROWID;""")


def add_period(periods, f, t):
    """TTDay.addPeriod: clamped to the day, overlapping and touching periods merge."""
    if t < f:
        return periods
    return union(periods + [(min(max(f, 0), DAY_END), min(max(t, 0), DAY_END))])


def add_work(work, f, t, note):
    """TTDay.addWork: older work in that time is cut away, adjoining blocks stay apart,
    sorted by (from, to) and stable."""
    f, t = min(max(f, 0), DAY_END), min(max(t, 0), DAY_END)
    if t <= f:
        return work
    out = []
    for a, b, n in work:  # TTSpan.subtract of (f, t)
        if a < f:
            out.append((a, min(b, f), n))
        if b > t:
            out.append((max(a, t), b, n))
    out = [(a, b, n) for a, b, n in out if b > a]
    out.append((f, t, note.strip()))
    return sorted(out, key=lambda w: (w[0], w[1]))


def day_rows(days, absences):
    """The rows per date as Barforge stores them after importing the Markdown of
    write_markdown (TTImport.parseFile, then TimeTrackingDatabase.writeDay)."""
    out = {}
    for d in sorted(set(days) | set(absences)):
        day = days.get(d)
        rows = {"periods": [], "breaks": [], "work": [], "marks": None, "absence": None, "free_day": None}
        if day is not None:
            for f, t, note in day.blocks:
                rows["work"] = add_work(rows["work"], f, t, note)
            for f, t in day.periods:
                rows["periods"] = add_period(rows["periods"], f, t)
            rows["breaks"] = sorted(day.breaks)
            if day.start is not None or day.end is not None:
                rows["marks"] = (day.start, day.end)
            if day.counting is not None:
                rows["free_day"] = FREE_DAY_IDS[day.counting]
        if d in absences:
            kind, half = absences[d]
            rows["absence"] = (ABSENCE_IDS[kind], 1 if half else 0)
        out[d] = rows
    return out


def rule_rows(history):
    """The rows of `work_rules` and of `settings` (the rules of today, the time account
    over all recorded days), as TimeTrackingDatabase.saveSettings writes them."""
    rules = [("" if d == dt.date.min else d.isoformat(), r.min_pause, r.weekly, *FRAME, WORKDAYS, 0)
             for d, r in sorted(history.items())]
    _, min_pause, weekly, frame_from, frame_to, workdays, _ = rules[-1]
    return rules, [("min_pause_s", min_pause), ("weekly_target_s", weekly), ("frame_from_s", frame_from),
                   ("frame_to_s", frame_to), ("workdays", workdays), ("account_from_day", 0), ("account_carry_s", 0)]


def write_database(path, data):
    """Writes a fresh database in Barforge's schema to `path` (replacing a file there):
    the schema as TimeTrackingDatabase.initSchema creates it, the days as writeDay stores
    them, the working-time rules, and the marker row. Journal mode DELETE (Barforge switches to WAL itself),
    owner-only."""
    path = os.path.abspath(path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = f"{path}.tmp-{os.getpid()}"
    for p in (tmp, tmp + "-journal"):
        if os.path.exists(p):
            os.remove(p)
    os.close(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600))
    try:
        db = sqlite3.connect(tmp, isolation_level=None)
        try:
            db.execute("PRAGMA journal_mode = DELETE")
            db.execute("BEGIN")
            for statement in (SCHEMA_ABSENCES, SCHEMA_FREE_DAYS, SCHEMA_WORK_RULES, SCHEMA_SETTINGS, SCHEMA_WORK):
                db.execute(statement)
            db.execute(f"PRAGMA user_version = {SCHEMA_VERSION}")
            for statement in SCHEMA_BASE:
                db.execute(statement)
            db.execute(f"PRAGMA application_id = {APPLICATION_ID}")
            for d, rows in day_rows(data.days, data.absences).items():
                key = d.isoformat()
                for table, name in (("periods", "periods"), ("breaks", "breaks")):
                    for i, (f, t) in enumerate(rows[name]):
                        db.execute(f"INSERT INTO {table} (date, idx, from_s, to_s) VALUES (?, ?, ?, ?)", (key, i, f, t))
                for i, (f, t, note) in enumerate(rows["work"]):
                    db.execute("INSERT INTO work_blocks (date, idx, from_s, to_s, note) VALUES (?, ?, ?, ?, ?)",
                               (key, i, f, t, note))
                if rows["marks"] is not None:
                    db.execute("INSERT INTO day_marks (date, start_s, end_s) VALUES (?, ?, ?)", (key, *rows["marks"]))
                if rows["absence"] is not None:
                    db.execute("INSERT INTO absences (date, kind, half) VALUES (?, ?, ?)", (key, *rows["absence"]))
                if rows["free_day"] is not None:
                    db.execute("INSERT INTO auto_counting (date, counts) VALUES (?, ?)", (key, rows["free_day"]))
            rules, settings = rule_rows(data.history)
            db.executemany("INSERT INTO work_rules (valid_from, min_pause_s, weekly_target_s, frame_from_s, "
                           "frame_to_s, workdays, free_days_count) VALUES (?, ?, ?, ?, ?, ?, ?)", rules)
            db.executemany("INSERT INTO settings (key, value) VALUES (?, ?)", settings)
            db.execute("INSERT INTO settings (key, value) VALUES (?, 1)", (TESTDATA_KEY,))
            db.execute("COMMIT")
            check = db.execute("PRAGMA integrity_check").fetchone()[0]
            if check != "ok":
                raise RuntimeError(f"integrity check of {tmp} failed: {check}")
        finally:
            db.close()
    except BaseException:
        os.remove(tmp)
        raise
    # A stale -wal next to the new file would be replayed into it on the next open.
    for suffix in ("-wal", "-shm", "-journal"):
        if os.path.exists(path + suffix):
            os.remove(path + suffix)
    os.replace(tmp, path)


# ---------- Command line ----------------------------------------------------------


def main():
    ap = argparse.ArgumentParser(
        description="Generate test data for Barforge's Time Tracking (Markdown on stdout, report on stderr).")
    ap.add_argument("--today", type=dt.date.fromisoformat, default=dt.date.today(),
                    help="reference day YYYY-MM-DD (default: today); the data ends the day before")
    ap.add_argument("--seed", type=int, default=SEED, help=f"seed of the random generator (default: {SEED})")
    ap.add_argument("--db", metavar="PATH",
                    help="also write a fresh database in Barforge's schema to PATH (replaces a file there)")
    ap.add_argument("--no-markdown", action="store_true", help="do not write the Markdown to stdout")
    args = ap.parse_args()
    try:
        data = dataset(args.today, args.seed)
    except NoFit as error:
        sys.exit(str(error))
    if not args.no_markdown:
        data.write(sys.stdout)
    if args.db:
        write_database(args.db, data)
    data.report()


if __name__ == "__main__":
    main()
