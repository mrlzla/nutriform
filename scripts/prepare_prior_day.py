#!/usr/bin/env python3
"""Align earlier sleep and daily activity exposures with local CGM meal records."""
from collections import defaultdict
import csv
from dataclasses import dataclass
import io
from itertools import chain
from pathlib import Path
import re
import tempfile
import zipfile

from prepare_meal_history import history
from prepare_personal_glucose import field
from prepare_sensor_panel import (BUT, DAY, ROOT, SOURCE, brno, cgmacros, dict_rows,
                                  fetch, hupa, minute, number)


@dataclass(frozen=True)
class Night:
    start: float
    wake: float
    sleep: float
    efficiency: float | None = None

    @property
    def continuity(self):
        return min(1, self.sleep / (self.wake - self.start))


def night(start, wake, asleep, efficiency=None):
    if (asleep is None or not 120 <= wake - start <= 960 or
            not 60 <= asleep <= wake - start + 2):
        return None
    return Night(start, wake, asleep, efficiency)


def zip_rows(archive, name):
    with archive.open(name) as raw, io.TextIOWrapper(raw, encoding="utf-8-sig", newline="") as handle:
        yield from csv.DictReader(handle)


def cgmacros_context():
    result = {}
    with zipfile.ZipFile(SOURCE / "cgmacros.zip") as z:
        for name in z.namelist():
            match = re.search(r"/CGMacros-(\d+)\.csv$", name)
            if not match:
                continue
            days = defaultdict(dict)
            for row in zip_rows(z, name):
                met, pulse = number(row.get("METs")), number(row.get("HR"))
                if met is None or pulse is None or met <= 0 or not 30 <= pulse <= 230:
                    continue
                t = int(minute(row["Timestamp"]))
                days[t // DAY][t % DAY] = met >= 30
            result[match[1]] = {day: sum(values.values()) for day, values in days.items()
                                if len(values) >= 720}
    return result


def hupa_context():
    nights, activity = defaultdict(dict), defaultdict(dict)
    with zipfile.ZipFile(SOURCE / "hupa.zip") as z:
        steps = {}
        pulse = {}
        for name in z.namelist():
            match = re.search(r"/Raw_Data/HUPA(\d+)P/fitbit/", name)
            if not match:
                continue
            person = match[1]
            source = re.search(r"_(steps|heart)_(\d{4}-\d{2}-\d{2})\.csv$", name)
            if source:
                kind, date = source.groups()
                day = int(minute(date) // DAY)
                if kind == "steps":
                    steps[person, day] = {int(minute(f'{date} {r["dateTime"]}')) % DAY: n
                                          for r in zip_rows(z, name)
                                          if (n := number(r["value"])) is not None and n >= 0}
                else:
                    pulse[person, day] = {int(minute(f'{date} {r["Time"]}')) % DAY
                                          for r in zip_rows(z, name)
                                          if (n := number(r["Heart Rate"])) is not None and 30 <= n <= 230}
            if name.endswith("_night_summary.csv"):
                for r in zip_rows(z, name):
                    if r.get("MainSleep", "").lower() != "true":
                        continue
                    efficiency = number(r["Efficiency"])
                    if efficiency is not None and not 0 <= efficiency <= 100:
                        efficiency = None
                    t = minute(r["End Time"])
                    item = night(minute(r["Start Time"]), t, number(r["Minutes Asleep"]), efficiency)
                    if item:
                        day = int(t // DAY)
                        old = nights[person].get(day)
                        if old is None or item.sleep > old.sleep:
                            nights[person][day] = item
        for (person, day), values in steps.items():
            supported = pulse.get((person, day), set()).intersection(values)
            if len(supported) >= 720:
                activity[person][day] = sum(values[t] >= 100 for t in supported)
    return nights, activity


def brno_context():
    manifest = {name: sha for sha, name in
                (line.split(maxsplit=1) for line in (SOURCE / "but-sha.txt").read_text().splitlines())}
    name = "daily_questionnaire.csv"
    questionnaires = defaultdict(dict)
    for r in dict_rows(fetch(f"{BUT}/{name}", SOURCE / "but" / name, manifest[name])):
        day = int(minute(r["date_of_measurement"]) // DAY)
        questionnaires[r["ID"].zfill(6)][day] = (number(r["sport_activity_today"]),
                                                number(r["sleep_quality"]))
    for recording in sorted({m.split("/")[0] for m in manifest
                             if re.fullmatch(r"\d{6}/\d{6}_(CGM|meals|activities|sleep)\.csv", m)}):
        nights = {}
        intervals = defaultdict(list)
        for kind in ("activities", "sleep"):
            path = SOURCE / "but" / recording / f"{recording}_{kind}.csv"
            if not path.exists():
                continue
            for r in dict_rows(path):
                if kind == "sleep":
                    if not r["Sleep_End"] or not r["Sleep_Start"]:
                        continue
                    wake = minute(f'{r["Date"]} {r["Sleep_End"]}')
                    start = minute(f'{r["Date"]} {r["Sleep_Start"]}')
                    if start > wake:
                        start -= DAY
                    item = night(start, wake, number(r["Duration_Minutes"]))
                    if item:
                        nights[int(wake // DAY)] = item
                elif r["Date"] and r["Duration"]:
                    start = minute(r["Date"])
                    h, m, s = map(float, r["Duration"].split(":"))
                    stop = start + 60 * h + m + s / 60
                    for day in range(int(start // DAY), int(stop // DAY) + 1):
                        lo, hi = max(start, day * DAY), min(stop, (day + 1) * DAY)
                        if hi > lo:
                            intervals[day].append((lo, hi))
        daily = questionnaires[recording]
        activity = {}
        for day in intervals.keys() | daily.keys():
            spans = sorted(intervals.get(day, ()))
            sport = daily.get(day, (None, None))[0]
            if spans:
                end, total = spans[0][0], 0
                for lo, hi in spans:
                    total += max(0, hi - max(lo, end))
                    end = max(end, hi)
                # A session confirms activity. A shorter session can miss additional exercise.
                if total >= 30 or sport == 1:
                    activity[day] = total
            elif sport == 0:
                activity[day] = 0
        yield recording, nights, activity, {d: pair[1] for d, pair in daily.items()}


HEADER = ("study person session elapsed clock pre trend carbs observed sleep_hours continuity "
          "sleep_midpoint_minutes_ago fitbit_efficiency sleep_rating active_prior_day_minutes "
          "dim_light_melatonin_onset_minutes_ago")


def collect():
    for source in (cgmacros, brno, hupa):
        ids, sessions = {}, defaultdict(int)
        # Initialize the existing reader so it fetches and verifies its archive.
        stream = source()
        recordings = chain([next(stream)], stream)
        if source is cgmacros:
            daily_cg = cgmacros_context()
        elif source is hupa:
            nights_hupa, daily_hupa = hupa_context()
        else:
            but = iter(brno_context())
        for s in recordings:
            if source is brno:
                recording, nights, activity, ratings = next(but)
                if recording[:3] != s.person:
                    raise ValueError("BUT recording metadata order changed")
            elif source is hupa:
                nights, activity, ratings = nights_hupa[s.person], daily_hupa[s.person], {}
            else:
                nights, activity, ratings = {}, daily_cg[s.person], {}
            # Select isolated previous and subsequent two-hour windows, with an
            # observed carbohydrate dose in the analysis range.
            anchors = sorted(s.meals)
            following = dict(zip(anchors, anchors[1:]))
            rows = [r for r in history(s) if (r[3] <= 250 and
                    following.get(r[0], float("inf")) - r[0] >= 120)]
            if not rows:
                continue
            person = ids.setdefault(s.person, len(ids) + 1)
            sessions[person] += 1
            base = int(rows[0][0] // DAY) * DAY
            for t, pre, trend, carbs, observed in rows:
                day = int(t // DAY)
                item = nights.get(day)
                if item is not None and item.wake > t:
                    item = None
                sleep = [item.sleep/60, item.continuity, t - (item.start+item.wake)/2,
                         item.efficiency, ratings.get(day)] if item else [None]*5
                yield [s.study, person, sessions[person], int(t-base), int(t % DAY),
                       *map(field, (pre, trend, carbs, observed, *sleep, activity.get(day-1))), "NA"]
        if source is brno and next(but, None) is not None:
            raise ValueError("Unmatched BUT recording metadata")


def main():
    ROOT.mkdir(exist_ok=True, parents=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=ROOT, delete=False, newline="") as file:
        path = Path(file.name)
        try:
            writer = csv.writer(file, delimiter="\t", lineterminator="\n")
            writer.writerow(HEADER.split())
            counts = defaultdict(int)
            for row in collect():
                writer.writerow(row)
                counts[row[0]] += 1
            file.flush()
            path.replace(ROOT / "prior-day.tsv")
        finally:
            path.unlink(missing_ok=True)
    for study, count in sorted(counts.items()):
        print(f"{study}: {count} isolated meals with observed glucose")


if __name__ == "__main__":
    main()
