"""Append measured meal context to the pinned local personal glucose timeline."""
from bisect import bisect_left
from collections import defaultdict
import csv
import io
from itertools import repeat
from pathlib import Path
import re
import tempfile
import zipfile

from prepare_meal_history import history
from prepare_personal_glucose import context, field
from prepare_sensor_panel import (
    DAY, ROOT, SOURCE, brno, cgmacros, dict_rows, hupa, minute, number, registered_sources,
)

PERSONAL_HEADER = "study person session minute pre trend carbs change peak clock activity sleep bolus".split()
CONTEXT_HEADER = "protein fat fiber exercise_minutes gap_minutes".split()
NO_NUTRIENTS = (None, None, None)


def grams(value, maximum=float("inf")):
    value = number(value)
    return value if value is not None and 0 <= value <= maximum else None


def add_meal(meals, t, row):
    if t in meals:
        raise ValueError("Duplicate meal timestamp in a macronutrient source")
    meals[t] = number(row["Carbs"])


def count_minutes(t, values, threshold):
    hour = [values.get(t - i) for i in range(1, 61)]
    if None in hour:
        return None
    return sum(value >= threshold for value in hour)


def cgmacros_context():
    pattern = re.compile(r"/CGMacros-(\d+)\.csv$")
    with zipfile.ZipFile(SOURCE / "cgmacros.zip") as archive:
        names = sorted(name for name in archive.namelist() if pattern.search(name))
        for name in names:
            meals, nutrients, met = {}, {}, {}
            with io.TextIOWrapper(archive.open(name), encoding="utf-8-sig") as f:
                for row in csv.DictReader(f):
                    t = minute(row["Timestamp"])
                    if (value := number(row.get("METs"))) is not None and value > 0:
                        met[t] = value
                    if row["Meal Type"].strip():
                        add_meal(meals, t, row)
                        # Use the upper limits in the version 1.0.0 data dictionary.
                        nutrients[t] = tuple(grams(row[key], 176) for key in ("Protein", "Fat", "Fiber"))
            yield pattern.search(name)[1], meals, nutrients, lambda t, met=met: count_minutes(t, met, 30)


def overlap_minutes(t, intervals):
    start = end = t - 60
    duration = 0
    for lo, hi in intervals:
        if lo >= t:
            break
        left, right = max(lo, start, end), min(hi, t)
        duration += max(0, right - left)
        end = max(end, right)
    return duration


def brno_context():
    paths = {line.split(maxsplit=1)[1] for line in (SOURCE / "but-sha.txt").read_text().splitlines()}
    recordings = sorted({name.split("/")[0] for name in paths
                         if re.fullmatch(r"\d{6}/\d{6}_(CGM|meals|activities|sleep)\.csv", name)})
    for recording in recordings:
        meals, nutrients = {}, {}
        prefix = f"{recording}/{recording}"
        name = f"{prefix}_meals.csv"
        if name in paths:
            for row in dict_rows(SOURCE / "but" / name):
                t = minute(row["Time"])
                add_meal(meals, t, row)
                nutrients[t] = grams(row["Protein"]), grams(row["Fats"]), None

        name = f"{prefix}_activities.csv"
        activity = None
        if name in paths:
            intervals = []
            for row in dict_rows(SOURCE / "but" / name):
                if not row["Date"] or not row["Duration"]:
                    continue
                start = minute(row["Date"])
                hours, minutes, seconds = map(float, row["Duration"].split(":"))
                duration = hours * 60 + minutes + seconds / 60
                if duration > 0:
                    intervals.append((start, start + duration))
            if intervals:
                intervals.sort()
                activity = lambda t, intervals=intervals: overlap_minutes(t, intervals)
        yield recording[:3], meals, nutrients, activity


def hupa_context():
    participants = re.compile(r"/Preprocessed/HUPA(\d+)P\.csv$")
    step_files = re.compile(r"/Raw_Data/HUPA(\d+)P/fitbit/.*_steps_(\d{4}-\d{2}-\d{2})\.csv$")
    with zipfile.ZipFile(SOURCE / "hupa.zip") as archive:
        names = sorted(name for name in archive.namelist() if participants.search(name))
        files = defaultdict(list)
        for name in archive.namelist():
            if match := step_files.search(name):
                files[match[1]].append((name, match[2]))
        for name in names:
            person = participants.search(name)[1]
            steps = {}
            for member, date in files[person]:
                with io.TextIOWrapper(archive.open(member), encoding="utf-8-sig") as f:
                    for row in csv.DictReader(f):
                        if (value := number(row["value"])) is not None and value >= 0:
                            steps[minute(f'{date} {row["dateTime"]}')] = value
            yield person, None, {}, lambda t, steps=steps: count_minutes(t, steps, 100)


def session_rows(session, person, session_index, selected, nutrients, exercise):
    base = selected[0][0]
    samples = sorted(session.glucose)
    times = sorted(session.meals)
    for t, pre, trend, carbs, change in selected:
        index = bisect_left(times, t)
        gap = t - times[index - 1] if index else None
        window = samples[bisect_left(samples, t):bisect_left(samples, t + 120)]
        peak = max(session.glucose[x] for x in window) - pre
        prefix = [session.study, person, session_index, round(t - base),
                  field(pre), field(trend), field(carbs), field(change), field(peak),
                  int(t % DAY), *context(session, t)]
        values = (*nutrients.get(t, NO_NUTRIENTS), exercise(t) if exercise is not None else None, gap)
        yield prefix + [field(value) for value in values]


def collect():
    records = []
    supplements = {cgmacros: cgmacros_context, brno: brno_context, hupa: hupa_context}
    for source in registered_sources():
        supplement = supplements.get(source)
        people = {}
        sessions = defaultdict(int)
        paired = (zip(source(), supplement(), strict=True) if supplement is not None
                  else zip(source(), repeat((None, None, {}, None))))
        for session, (raw_person, raw_meals, nutrients, exercise) in paired:
            if ((raw_person is not None and raw_person != session.person)
                    or (raw_meals is not None and raw_meals != session.meals)):
                raise ValueError(f"Raw meal context does not match the {session.study} recording")
            selected = list(history(session))
            if selected:
                person = people.setdefault(session.person, len(people) + 1)
                sessions[person] += 1
                records.extend(session_rows(session, person, sessions[person], selected, nutrients, exercise))
        if not people:
            raise ValueError(f"No usable observations for {source.__name__}")
    return sorted(records, key=lambda row: row[:len(PERSONAL_HEADER)])


def main():
    with (ROOT / "personal.tsv").open(encoding="utf-8", newline="") as f:
        reader = csv.reader(f, delimiter="\t")
        if next(reader, None) != PERSONAL_HEADER:
            raise ValueError("Unexpected personal.tsv header")
        saved = list(reader)
    records = collect()
    width = len(PERSONAL_HEADER)
    if [[str(x) for x in row[:width]] for row in records] != saved:
        raise ValueError("Timeline mismatch with personal.tsv. Check the pinned sources and rebuild the timeline.")

    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", newline="", dir=ROOT,
                                     delete=False) as output:
        path = Path(output.name)
        try:
            writer = csv.writer(output, delimiter="\t", lineterminator="\n")
            writer.writerow(PERSONAL_HEADER + CONTEXT_HEADER)
            writer.writerows(records)
            output.close()
            path.replace(ROOT / "context.tsv")
        finally:
            path.unlink(missing_ok=True)
    print(f"Prepared {len(records)} meals with context in {ROOT / 'context.tsv'}")


if __name__ == "__main__":
    main()
