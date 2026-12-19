"""Extend the pinned eligible meal timeline with previous context and sampled peaks.

No fitting here. Only the aggregate validation CSV belongs in Git.
"""
from bisect import bisect_left
from collections import defaultdict
import csv
from pathlib import Path
import tempfile

from prepare_meal_history import history
from prepare_sensor_panel import ROOT, DAY, cgmacros, brno, hupa, arizona


def field(value):
    return "NA" if value is None else f"{value:.6f}"


def context(s, minute):
    return [field(f(minute) if f is not None else None) for f in (s.activity, s.sleep, s.insulin)]


def collect():
    records = []
    for source in (cgmacros, brno, hupa, arizona):
        people = {}
        sessions = defaultdict(int)
        for s in source():
            rows = list(history(s))
            if not rows:
                continue
            person = people.setdefault(s.person, len(people)+1)
            sessions[person] += 1
            base = rows[0][0]
            samples = sorted(s.glucose)
            for t, pre, trend, carbs, mean_delta in rows:
                # The existing reader already verifies coverage for the full window.
                window = samples[bisect_left(samples,t):bisect_left(samples,t+120)]
                peak_delta = max(s.glucose[x] for x in window)-pre
                records.append([s.study,person,sessions[person],round(t-base),
                                field(pre),field(trend),field(carbs),field(mean_delta),
                                field(peak_delta),int(t % DAY),*context(s,t)])
        if not people:
            raise ValueError(f"No usable observations for {source.__name__}")
    return sorted(records)


def main():
    ROOT.mkdir(exist_ok=True, parents=True)
    records = collect()
    old = ROOT/"history.tsv"
    if old.exists():
        with old.open() as f:
            saved = list(csv.reader(f, delimiter="\t"))[1:]
        if [[str(x) for x in r[:8]] for r in records] != saved:
            raise ValueError("Timeline mismatch. Check the source versions against prepare_meal_history.py")
    with tempfile.NamedTemporaryFile(mode="w",dir=ROOT,delete=False,newline="") as f:
        writer = csv.writer(f, delimiter="\t", lineterminator="\n")
        writer.writerow("study person session minute pre trend carbs change peak clock activity sleep bolus".split())
        writer.writerows(records)
    Path(f.name).replace(ROOT/"personal.tsv")
    print(f"Prepared {len(records)} chronological measurements")


if __name__ == "__main__":
    main()
