"""Aggregate food accounting and energy measurement checks in the NIH feeding trials."""

import argparse
import csv
from io import StringIO
from pathlib import Path

import pandas as pd

from prepare_feeding_panel import archive, read, require

ROOT = Path(__file__).resolve().parents[1]
PANEL = ROOT / "data/build/feeding/physiology-audit.tsv"
REPORT = ROOT / "docs/physiology-audit.csv"
DIETS = {"UPF": ("PROC", "UNPROC"), "LCLF": ("LC", "LF")}
KEYS = ["id", "date", "diet"]
FOOD = ["ei", "mass", "water", "edwater", "protein_kcal", "cho_kcal", "fat_kcal"]
MACRO_GRAMS = ["protgram", "chogram", "fatgram"]
MACRO_KCAL = ["protein_kcal", "cho_kcal", "fat_kcal"]
MASS_TOLERANCE = 0.01
ENERGY_TOLERANCE = 1.0
IDENTITY_TOLERANCE = 0.000001
FIELDS = [
    "study", "diet", "check", "evidence", "unit", "basis", "available", "used", "n_people",
    "mean", "se_people", "flags", "flag_rule", "tolerance",
]


def require_columns(frame, columns):
    require(frame[columns].notna().all().all(), "Incomplete source quantities")


def prepare_study(study):
    upf = study == "UPF"
    with archive(study) as release:
        baseline = read(release, "baseline")
        food = read(release, "dailyintake" if upf else "foodsnackday")
        chamber = read(release, "chamber" if upf else "chamberhip")
        if upf:
            dlw = read(release, "dlw")
            composition = read(release, "deltabc")

    require(baseline.id.is_unique and set(food.id) == set(chamber.id) == set(baseline.id),
            "Feeding audit roster mismatch")
    require(len(baseline) == (20 if upf else 16), "Unexpected feeding audit roster size")
    require(set(food.diet) == set(chamber.diet) == set(DIETS[study]), "Unexpected diet labels")
    require(not food.duplicated(["id", "date"]).any(), "Repeated food day")
    require(not chamber.duplicated(["id", "date"]).any(), "Repeated chamber day")
    require(len(food) == (560 if upf else 447) and len(chamber) == (80 if upf else 63),
            "Unexpected feeding audit day counts")

    food = food.rename(columns={"fatkcal": "fat_kcal"})
    chamber = chamber.rename(columns={"intake" if upf else "chamberei": "chamber_ei",
                                      "totalee": "chamber_ee"})
    food_columns = FOOD + ([] if upf else MACRO_GRAMS)
    require_columns(food, KEYS + food_columns)
    require_columns(chamber, KEYS + ["chamber_ee"])
    dated = chamber[KEYS + ["chamber_ei", "chamber_ee"]].merge(
        food[KEYS + ["ei"]], on=["id", "date"], how="left", suffixes=("", "_food"), validate="1:1",
    )
    has_food = dated.diet_food.notna()
    require(dated.loc[has_food, "diet_food"].eq(dated.loc[has_food, "diet"]).all(),
            "Chamber date and diet disagree with food log")
    require(has_food.equals(dated.chamber_ei.notna()) and (~has_food).sum() == int(not upf),
            "Unexpected chamber food coverage")
    food_rows = food[["id", "diet", *food_columns]].assign(basis="food_day")
    chamber_rows = dated[["id", "diet", "chamber_ei", "chamber_ee", "ei"]].assign(basis="chamber_day")
    rows = [food_rows, chamber_rows]
    if upf:
        require(len(dlw) == 38 and dlw.groupby("diet").size().to_dict() == {"PROC": 19, "UNPROC": 19}
                and set(dlw.id) <= set(baseline.id) and set(composition.id) == set(baseline.id),
                "Unexpected DLW roster")
        for diet, suffix in zip(DIETS[study], ("processed", "unproc"), strict=True):
            fields = {
                f"bceb{suffix}": "store_rate", f"eidlweb_bceb{suffix}": "released_gap",
                f"deltafm{suffix}": "fat_change", f"deltaffm{suffix}": "fat_free_change",
            }
            period_rows = dlw.loc[dlw.diet.eq(diet), ["id", "diet", "aveei", "dlweeadjeb"]].merge(
                composition[["id", *fields]].rename(columns=fields), on="id", validate="1:1",
            ).rename(columns={"aveei": "ei", "dlweeadjeb": "dlw_ee"})
            require(len(period_rows) == 19, "Unmatched DLW participant")
            require_columns(period_rows, ["ei", "dlw_ee"])
            require(period_rows.store_rate.isna().equals(period_rows.released_gap.isna())
                    and period_rows.store_rate.isna().sum() == int(diet == "UNPROC"),
                    "Unexpected DXA coverage in DLW periods")
            rows.append(period_rows.assign(basis="dlw_period"))
    panel = pd.concat(rows, ignore_index=True)
    panel["person"] = panel.id.map({person: i for i, person in enumerate(sorted(baseline.id), 1)})
    return panel.drop(columns="id").assign(study=study)


def prepare():
    PANEL.parent.mkdir(parents=True, exist_ok=True)
    panel = pd.concat([prepare_study(study) for study in DIETS], ignore_index=True)
    panel.to_csv(PANEL, sep="\t", index=False, na_rep="NA", float_format="%.10f")


def food_checks(frame):
    dry_mass = frame.mass - frame.water
    atwater_mass = frame[MACRO_KCAL].div([4, 4, 9]).sum(axis=1, min_count=3)
    checks = [
        ("water_within_total_mass", "composition_bound", "g/day", dry_mass, "below", MASS_TOLERANCE),
        ("excluded_water_within_total_water", "composition_bound", "g/day",
         frame.water - frame.edwater, "below", MASS_TOLERANCE),
        ("macro_energy_sum", "food_accounting", "kcal/day",
         frame.ei - frame[MACRO_KCAL].sum(axis=1, min_count=3), "absolute", ENERGY_TOLERANCE),
        ("dry_mass_energy_ceiling", "atwater_screen", "kcal/day",
         9 * dry_mass - frame.ei, "below", ENERGY_TOLERANCE),
        ("dry_mass_atwater_macro_equivalents", "atwater_screen", "g/day",
         dry_mass - atwater_mass, "below", MASS_TOLERANCE),
    ]
    if frame[MACRO_GRAMS].notna().any().any():
        grams = frame[MACRO_GRAMS]
        general_factor_energy = grams.mul([4, 4, 9]).sum(axis=1, min_count=3)
        checks.extend([
            ("dry_mass_reported_macros", "composition_bound", "g/day",
             dry_mass - grams.sum(axis=1, min_count=3), "below", MASS_TOLERANCE),
            ("energy_from_reported_macros_atwater", "atwater_screen", "kcal/day",
             frame.ei - general_factor_energy, "absolute", ENERGY_TOLERANCE),
        ])
    return checks


def summarize(study, diet, basis, check, evidence, unit, people, values, rule="", tolerance=None):
    observations = pd.DataFrame({"person": list(people), "value": list(values)})
    measured = observations.dropna(subset=["value"])
    by_person = measured.groupby("person").value.mean()
    flags = ""
    if rule == "below":
        flags = int(measured.value.lt(-tolerance).sum())
    if rule == "absolute":
        flags = int(measured.value.abs().gt(tolerance).sum())
    return dict(study=study, diet=diet, basis=basis, check=check, evidence=evidence, unit=unit,
                available=len(observations), used=len(measured), n_people=len(by_person),
                mean=f"{round(by_person.mean(), 3) + 0.0:.3f}" if len(by_person) else "",
                se_people=f"{by_person.sem():.3f}" if len(by_person) > 1 else "",
                flags=flags, flag_rule=rule, tolerance=tolerance if tolerance is not None else "")


def audit(panel):
    for study, diets in DIETS.items():
        study_rows = panel[panel.study.eq(study)]
        for diet in diets:
            rows = study_rows[study_rows.diet.eq(diet)]
            food = rows[rows.basis.eq("food_day")]
            for name, evidence, unit, values, rule, tolerance in food_checks(food):
                yield summarize(study, diet, "food_day", name, evidence, unit, food.person, values,
                                rule, tolerance)
            chamber = rows[rows.basis.eq("chamber_day")]
            yield summarize(study, diet, "chamber_day", "chamber_intake_log_copy", "shared_source_identity",
                            "kcal/day", chamber.person, chamber.chamber_ei - chamber.ei,
                            "absolute", IDENTITY_TOLERANCE)
            for name, values in (
                ("chamber_intake", chamber.chamber_ei),
                ("chamber_expenditure", chamber.chamber_ee.where(chamber.chamber_ei.notna())),
                ("chamber_balance", chamber.chamber_ei - chamber.chamber_ee),
            ):
                yield summarize(study, diet, "matched_chamber_day", name, "food_and_gas_exchange",
                                "kcal/day", chamber.person, values)
            if study == "UPF":
                period = rows[rows.basis.eq("dlw_period")]
                balance = period.ei - period.dlw_ee
                gap = balance - period.store_rate
                for name, values in (
                    ("period_balance", balance),
                    ("period_balance_with_dxa", balance.where(period.store_rate.notna())),
                    ("period_storage_rate", period.store_rate),
                    ("period_closure_gap", gap),
                ):
                    yield summarize(study, diet, "dlw_period", name, "partly_coupled_dlw_dxa",
                                    "kcal/day", period.person, values)
                storage_from_dxa = (9300 * period.fat_change + 1100 * period.fat_free_change) / 14
                yield summarize(study, diet, "dlw_period", "released_storage_rate_reconstruction",
                                "shared_source_identity", "kcal/day", period.person,
                                period.store_rate - storage_from_dxa, "absolute", IDENTITY_TOLERANCE)
                yield summarize(study, diet, "dlw_period", "released_period_gap_copy", "shared_source_identity",
                                "kcal/day", period.person, gap - period.released_gap,
                                "absolute", IDENTITY_TOLERANCE)
        chamber = study_rows[study_rows.basis.eq("chamber_day")].copy()
        chamber["balance"] = chamber.chamber_ei - chamber.chamber_ee
        per_diet = chamber.groupby(["person", "diet"]).balance.mean().unstack()
        difference = per_diet[diets[0]] - per_diet[diets[1]]
        yield summarize(study, f"{diets[0]}-{diets[1]}", "paired_people", "chamber_balance_contrast",
                        "food_and_gas_exchange", "kcal/day", difference.index, difference)


def render(panel):
    output = StringIO()
    writer = csv.DictWriter(output, fieldnames=FIELDS, lineterminator="\n")
    writer.writeheader()
    writer.writerows(audit(panel))
    return output.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--prepare", action="store_true", help="extract ignored TSV from pinned Hall releases")
    args = parser.parse_args()
    if args.prepare:
        prepare()
    if not PANEL.is_file():
        parser.error("prepared TSV missing. Run scripts/physiology_audit.py --prepare first")
    print(render(pd.read_table(PANEL)), end="")


if __name__ == "__main__":
    main()
