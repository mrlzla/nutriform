"""Prepare dated ward observations. Forecast features and model fitting stay in Lean."""

import pandas as pd

from prepare_feeding_panel import CACHE, SOURCES, archive, read, require

COLUMNS = ["study", "person", "day", "ree", "kcal", "protein_share", "carb_share",
           "fiber_per_1000", "density", "hunger", "fullness"]


def observations(study):
    processing = study == "UPF"
    with archive(study) as source:
        baseline = read(source, "baseline").set_index("id")
        intake = read(source, "dailyintake" if processing else "foodsnackday")
        ratings = read(source, "hungrysatiety")
    expected_people = 20 if processing else 16
    require(baseline.index.is_unique and len(baseline) == expected_people
            and set(intake.id) == set(baseline.index) and set(ratings.id) <= set(baseline.index), "Unexpected roster")
    require(intake.day.isin(range(1, 29)).all() and not intake.duplicated(["id", "day"]).any()
            and intake.daysondiet.eq((intake.day-1) % 14+1).all(), "Invalid intake days")

    # Recover the full observation calendar, including the LCLF day with a
    # rating but absent intake. Anchor time and regimen to the intake release.
    intake["phase"] = (intake.day-1) // 14
    intake["anchor"] = intake.date-pd.to_timedelta(intake.day, unit="D")
    require(intake.groupby("id").anchor.nunique().eq(1).all(), "Invalid calendar")
    require(intake.groupby(["id", "phase"]).diet.nunique().eq(1).all()
            and intake.groupby("id").diet.nunique().eq(2).all(), "Invalid regimen")
    calendar = pd.MultiIndex.from_product([baseline.index, range(1, 29)],
                                          names=["id", "day"]).to_frame(index=False)
    calendar["phase"] = (calendar.day-1) // 14
    calendar = calendar.join(intake.groupby("id").anchor.first(), on="id", validate="m:1")
    calendar = calendar.join(intake.groupby(["id", "phase"]).diet.first(), on=["id", "phase"],
                             validate="m:1")
    calendar["date"] = calendar.anchor+pd.to_timedelta(calendar.day, unit="D")
    require(calendar[["date", "diet"]].notna().all().all(), "Incomplete calendar")

    fiber = intake.fiber if processing else intake.fibergram
    mass = intake.mass-intake.edwater
    require(intake.ei.gt(0).all() and mass.gt(0).all(), "Invalid intake quantities")
    intake["protein_share"] = intake.protein_kcal/intake.ei
    intake["carb_share"] = intake.cho_kcal/intake.ei
    intake["fiber_per_1000"] = fiber*1000/intake.ei
    intake["density"] = intake.ei/mass
    intake = intake.rename(columns={"ei": "kcal"})
    diet_cols = COLUMNS[4:9]
    require(intake[diet_cols].notna().all().all(), "Partial intake measurements")
    rows = calendar.merge(intake[["id", "day", *diet_cols]], on=["id", "day"], validate="1:1",
                          how="left")
    missing = rows.loc[rows.kcal.isna(), "day"].tolist()
    require(missing == ([] if processing else [23]), "Unexpected missing intake days")

    ratings = ratings.dropna(subset=["date"]).copy()
    ratings["diet"] = ratings.diet.replace({"Ultraproc": "PROC", "Unproc": "UNPROC"})
    key = ["id", "date", "diet"]
    joined = ratings.merge(calendar[key], on=key, how="left", indicator=True, validate="m:1")
    require(joined._merge.eq("both").all(), "Ratings do not match the calendar")
    require(ratings[["hungryave", "fullnessave"]].notna().all().all(), "Partial rating pair")
    # Average repeat assessments from the same date, without using survey EI.
    daily_ratings = ratings.groupby(key)[["hungryave", "fullnessave"]].mean().rename(
        columns={"hungryave": "hunger", "fullnessave": "fullness"})
    rows = rows.join(daily_ratings, on=key, validate="1:1")
    rows = rows.join(baseline.ree, on="id", validate="m:1")
    rows["study"] = study
    rows["person"] = rows.groupby("id").ngroup()+1
    print(study, f"{expected_people} people, {len(intake)} observed food days, "
                 f"{len(daily_ratings)} dated rating pairs")
    return rows.sort_values(["person", "day"])[COLUMNS]


def main():
    CACHE.mkdir(parents=True, exist_ok=True)
    out = pd.concat([observations(study) for study in SOURCES])
    out.to_csv(CACHE / "personal-intake.tsv", sep="\t", index=False, na_rep="NA", float_format="%.8f")


if __name__ == "__main__":
    main()
