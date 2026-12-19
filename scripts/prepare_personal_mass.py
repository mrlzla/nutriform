"""Join scale and food days from the pinned NIH releases for Lean replay."""

import pandas as pd

from prepare_feeding_panel import CACHE, SOURCES, archive, read, require

DEST = CACHE / "personal_mass.tsv"
FOOD = ["ei", "cho_kcal", "sodium"]
KEYS = ["id", "diet", "day", "daysondiet"]


def study_days(study):
    is_upf = study == "UPF"
    with archive(study) as release:
        baseline = read(release, "baseline")[["id", "ree", "fm"]]
        weight = read(release, "deltabw")
        intake = read(release, "dailyintake" if is_upf else "foodsnackday")

    expected = 20 if is_upf else 16
    require(baseline.id.is_unique and len(baseline) == expected, "Unexpected baseline roster")
    require(set(intake.id) == set(baseline.id), "Food days disagree with baseline roster")
    require(not intake.duplicated(["id", "date"]).any(), "Repeated food date")
    weight = weight[weight.id.isin(baseline.id)]
    require(not weight.duplicated(["id", "day"]).any(), "Repeated weighing day")
    require(weight.groupby("id").day.apply(lambda days: sorted(days) == list(range(1, 29))).all(),
            "Incomplete scale records")
    require(set(weight.id) == set(baseline.id), "Scale days disagree with baseline roster")
    known_diets = {"PROC", "UNPROC"} if is_upf else {"LC", "LF"}
    require(set(weight.diet) == known_diets and (weight.day.sub(1) % 14 + 1).eq(weight.daysondiet).all(),
            "Unexpected diet or day labels")
    period = (weight.day.astype(int) - 1) // 14 + 1
    require(weight.groupby(["id", period]).diet.nunique().eq(1).all() and
            weight.groupby(["id", "diet"]).size().eq(14).all(), "Incomplete diet sequence")
    join_keys = KEYS + ([] if is_upf else ["date"])
    merged = weight[join_keys + ["deltabw"]].merge(
        intake[join_keys + FOOD], on=join_keys, how="outer", validate="1:1", indicator=True)
    missing = merged["_merge"].eq("left_only")
    require(not merged["_merge"].eq("right_only").any() and missing.sum() == int(not is_upf),
            "Misaligned scale and food days")
    require(not merged.loc[~missing, FOOD].isna().any().any(), "Partially missing food record")
    require(merged.loc[missing, "daysondiet"].eq(9).all(), "Unexpected missing intake day")
    require(merged.deltabw.notna().all() and merged.loc[merged.daysondiet.eq(1), "deltabw"].eq(0).all(),
            "Invalid scale reference")

    out = merged.merge(baseline, on="id", validate="m:1").sort_values(["id", "day"])
    out["person"] = out.groupby("id").ngroup() + 1
    out["phase"] = (out.day.astype(int) - 1) // 14 + 1
    out["day"] = out.daysondiet.astype(int)
    out["study"] = study
    out["carbohydrate_g"] = out.cho_kcal / 4
    out = out.rename(columns={"ree": "resting_kcal", "fm": "baseline_fat_kg", "deltabw": "weight_change_kg",
                              "ei": "intake_kcal", "sodium": "sodium_mg"})
    cols = ["study", "person", "phase", "day", "resting_kcal", "baseline_fat_kg", "weight_change_kg",
            "intake_kcal", "carbohydrate_g", "sodium_mg"]
    require(out[cols[:7]].notna().all().all(), "Missing required model input")
    print(study, expected, "people,", len(out), "scale days,", int(missing.sum()), "missing food days")
    return out[cols]


def main():
    CACHE.mkdir(parents=True, exist_ok=True)
    panel = pd.concat([study_days(study) for study in SOURCES], ignore_index=True)
    panel.to_csv(DEST, sep="\t", index=False, na_rep="NA", float_format="%.8f")
    print(DEST.relative_to(CACHE.parents[2]))


if __name__ == "__main__":
    main()
