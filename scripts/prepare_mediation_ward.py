"""Align days 1–7 intake with phase-one weight and metabolic outcomes."""
from pathlib import Path

import pandas as pd

from prepare_causal_crossover import ASSAYS, DIETS, align_diets, measure, period
from prepare_feeding_panel import CACHE, archive, read, require

ROOT = Path(__file__).resolve().parents[1] / "data/build/mediation-ward"


def lab_days(records, daily, first):
    """Check release day numbers against intake dates and both diet labels."""
    days = records[["id", "date", "diet", "day"]].merge(
        daily[["id", "date", "diet", "day"]], on=["id", "date"], how="left",
        validate="m:1", suffixes=("", "_intake"),
    )
    require(days.day.eq(days.day_intake).all(), "Visit date/intake day mismatch")
    study_diet = days.id.map(first)
    same_diet = days.diet_intake.eq(study_diet)
    require((days.day.between(12, 14) & same_diet |
             days.day.eq(15) & ~same_diet).all(), "Visit must precede or lie on switch morning")


def assemble(study):
    upf = study == "UPF"
    with archive(study) as source:
        roster = read(source, "baseline").set_index("id")
        daily = read(source, "dailyintake" if upf else "foodsnackday")
        raw_weights = measure(source, "deltabw", roster, study)
        raw_blood = measure(source, "bloodpartone" if upf else "labblood", roster, study)
        raw_indices = measure(source, "ogttindex" if upf else "insulinindex", roster, study)

    first = align_diets(daily, roster, study)
    a, _ = DIETS[study]
    seq = first.eq(a)
    early = daily[daily.day.between(1, 7)]
    require(early.day.eq(early.daysondiet).all() and early.diet.eq(early.id.map(first)).all(),
            "Mediator includes a day outside period-one days 1–7")
    intake = early.groupby("id").ei.agg(["count", "mean"]).reindex(roster.index)
    require(intake["count"].eq(7).all() and early.ei.gt(0).all(), "Incomplete early intake")

    weights = raw_weights[raw_weights.day.isin([8, 14])]
    require(weights.day.eq(weights.daysondiet).all() and weights.diet.eq(weights.id.map(first)).all(),
            "Weights must follow the mediator in the first assigned period")
    weight = weights.pivot(index="id", columns="day", values="deltabw").reindex(roster.index)
    require(weight.notna().all().all(), "Incomplete first-period weights")

    marker, value = ("flag", "observedvalue") if upf else ("observationname", "value")
    blood = raw_blood[raw_blood[marker].isin(ASSAYS[study])].copy()
    phase = period(blood, first)
    indices = raw_indices[period(raw_indices, first).eq(1)].set_index("id")
    require(indices.index.is_unique and set(indices.index) == set(roster.index), "Incomplete first-phase Matsuda records")
    if upf:
        require(blood.nvisits.eq(phase + 1).all(), "Fasting visit conflicts with assignment sequence")
    else:
        require(blood.day[phase.eq(0)].eq(1).all(), "Unexpected baseline fasting visit")
        lab_days(blood[phase.eq(1)], daily, first)
        lab_days(indices.reset_index(), daily, first)

    def visit(values, phases):
        return blood.loc[phases].pivot(index="id", columns=marker, values=values).rename(
            columns=ASSAYS[study]).reindex(roster.index)

    base = visit(value, phase.eq(0))
    late = visit(value, phase.eq(1))
    base_homa = base.fasting_glucose * base.fasting_insulin / 405
    late_homa = late.fasting_glucose * late.fasting_insulin / 405
    if upf:
        pd.testing.assert_series_equal(base.fasting_homa_ir, base_homa, check_names=False)
        pd.testing.assert_series_equal(late.fasting_homa_ir, late_homa, check_names=False)
        # Exact days are absent. The paper places these at the closing visit.
        homa_day = nefa_day = matsuda_day = pd.Series(0, index=roster.index)
    else:
        base_day = visit("day", phase.eq(0))
        late_day = visit("day", phase.eq(1))
        require(base_day.fasting_glucose.eq(base_day.fasting_insulin).all(), "Different baseline draws")
        same_draw = late_day.fasting_glucose.eq(late_day.fasting_insulin)
        require(same_draw.sum() == len(same_draw) - 1, "Unexpected discordant fasting draw count")
        late_homa = late_homa.where(same_draw)
        homa_day = late_day.fasting_glucose.where(same_draw, 0)
        nefa_day, matsuda_day = late_day.fasting_nefa, indices.day

    outcomes = [
        ("fasting_homa_ir", "index", base_homa, late_homa, homa_day),
        ("weight_day14_minus_day8", "kg", roster.weight, weight[14] - weight[8],
         pd.Series(14, index=roster.index)),
        ("matsuda", "index", base_homa, indices.matsuda, matsuda_day),
        ("fasting_nefa", "mmol/L", base.fasting_nefa, late.fasting_nefa, nefa_day),
    ]
    for name, unit, baseline, outcome, day in outcomes:
        records = pd.DataFrame({
            "study": study, "endpoint": name, "unit": unit,
            "person": range(1, len(roster) + 1), "active": seq.astype(int),
            "intake": intake["mean"], "baseline": baseline, "outcome": outcome,
            "visit_day": day.astype(int),
        }, index=roster.index)
        require(records[["baseline", "intake"]].notna().all().all(), "Missing core input")
        require(records.outcome.notna().sum() == len(roster) -
                (2 if upf else 1) * int(name == "fasting_homa_ir"), "Unexpected endpoint coverage")
        yield records


def main():
    CACHE.mkdir(parents=True, exist_ok=True)
    ROOT.mkdir(parents=True, exist_ok=True)
    panel = pd.concat([records for study in DIETS for records in assemble(study)])
    panel.to_csv(ROOT / "panel.tsv", index=False, sep="\t", na_rep="NA", float_format="%.9f")
    totals = panel.groupby(["study", "endpoint", "active", "visit_day"]).outcome.count()
    print(totals.to_string())


if __name__ == "__main__":
    main()
