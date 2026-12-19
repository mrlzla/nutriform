"""Check the clinical forecast cutoff against the two pinned OSF releases."""
import pandas as pd

from prepare_feeding_panel import archive, read, require


def audit(study):
    upf = study == "UPF"
    with archive(study) as source:
        food = read(source, "dailyintake" if upf else "foodsnackday")
        fasting = read(source, "bloodpartone" if upf else "labblood")
        ogtt = read(source, "ogttindex" if upf else "insulinindex")
        weight = read(source, "deltabw")
    keys = ["id", "diet"]
    food["phase"] = 1 + (food.day - food.daysondiet) / 14
    require(food.phase.isin([1, 2]).all(), "Unexpected diet-period numbering")
    require(food.groupby(keys).phase.nunique().eq(1).all(), "Ambiguous study period")
    phase = food.groupby(keys).phase.first()
    early = food[food.phase.eq(2) & food.daysondiet.le(7)]
    require(early.groupby("id").day.agg(set).eq(set(range(15, 22))).all(),
            "Incomplete second-period predictor window")
    day7 = weight[weight.id.isin(food.id) & weight.daysondiet.eq(7)].join(phase, on=keys)
    require(len(day7) == len(phase) and day7.day.eq(7 + 14 * (day7.phase - 1)).all(),
            "Weight predictor does not match the study day")

    if upf:
        fasting = fasting[fasting.flag.isin([6, 33, 36])].copy()
        fasting["diet"] = fasting.diet.replace({"Processe": "PROC", "Unproces": "UNPROC"})
        ogtt["diet"] = ogtt.diet.replace({"Processed": "PROC", "Unprocessed": "UNPROC"})
        entry = fasting[fasting.diet.eq("BaseLine")]
        require(entry.nvisits.eq(1).all(), "Fasting entry visit number")
        visits = fasting[~fasting.diet.eq("BaseLine")].join(phase, on=keys)
        require(visits.nvisits.eq(visits.phase + 1).all(), "Fasting visit order")
        require(ogtt.set_index(keys).index.is_unique and
                set(ogtt.set_index(keys).index) == set(phase.index), "OGTT period join")
        print("UPF fasting visits 1, 2 and 3. OGTTs have diet labels only.")
        return

    assays = ["Glucose", "Insulin", "CRP,High Sensitivity, Comprehensive"]
    fasting = fasting[fasting.observationname.isin(assays)]
    start = pd.to_datetime(food[food.day.eq(1)].set_index("id").date)
    require(start.index.is_unique, "Ambiguous study start")
    require(pd.to_datetime(food.date).eq(food.id.map(start) + pd.to_timedelta(food.day - 1, unit="D")).all(),
            "Food date does not match study day")
    for label, timeline in [("fasting", fasting), ("OGTT", ogtt)]:
        dated = timeline.assign(date=pd.to_datetime(timeline.date)).join(start.rename("start"), on="id")
        require(dated.date.eq(dated.start + pd.to_timedelta(dated.day - 1, unit="D")).all(),
                f"{label} date does not match study day")
        entry = dated[dated.diet.eq("BA")]
        require(entry.empty or entry.day.eq(1).all(), "Unexpected entry date")
        visits = dated[~dated.diet.eq("BA")].join(phase, on=keys)
        first = visits[visits.phase.eq(1)].day
        second = visits[visits.phase.eq(2)].day
        require(visits.phase.notna().all() and set(visits.set_index(keys).index) == set(phase.index),
                f"Incomplete {label} crossover visit join")
        require(first.between(12, 15).all() and second.eq(29).all(), f"Unexpected {label} chronology")
        print(f"LCLF {label} visit days {sorted(map(int, first.unique()))} and {sorted(map(int, second.unique()))}.")


if __name__ == "__main__":
    for cohort in ["UPF", "LCLF"]:
        audit(cohort)
