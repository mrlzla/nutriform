"""Turn public sensor recordings into local chronological sequences for Lean."""
from collections import defaultdict
import csv
from prepare_sensor_panel import ROOT, Windows, cgmacros, brno, hupa, arizona


def history(session):
    window = Windows(session.glucose, session.interval)
    previous = float("-inf")
    for minute, carb in sorted(session.meals.items()):
        gap = minute - previous
        previous = minute
        # The previous outcome window must already be complete. A later meal
        # during this outcome window does not retroactively exclude the event.
        if gap < 120 or carb is None or carb <= 0:
            continue
        baseline = window.prior(minute)
        post = window.mean(minute, 0, 120)
        if baseline is not None and post is not None:
            yield minute, *baseline, carb, post-baseline[0]


def main():
    ROOT.mkdir(exist_ok=True, parents=True)
    records = []
    for source in (cgmacros, brno, hupa, arizona):
        people = {}
        sessions = defaultdict(int)
        total = 0
        for s in source():
            meals = list(history(s))
            if not meals:
                continue
            person = people.setdefault(s.person, len(people)+1)
            sessions[person] += 1
            base = meals[0][0]
            for t, *values in meals:
                records.append([s.study, person, sessions[person], round(t-base)] +
                               [f"{v:.6f}" for v in values])
                total += 1
        if not people:
            raise ValueError(f"No records from {source.__name__}")
        print(source.__name__, len(people), total)
    with (ROOT / "history.tsv").open("w", newline="") as file:
        writer = csv.writer(file, delimiter="\t", lineterminator="\n")
        writer.writerow(["study","person","session","minute","pre","trend","carbs","change"])
        writer.writerows(sorted(records))


if __name__ == "__main__":
    main()
