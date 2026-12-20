"""Align publicly shareable Hall assay visits to randomized diet sequences."""
from pathlib import Path

import pandas as pd

from prepare_feeding_panel import archive, read, require

ROOT = Path(__file__).resolve().parents[1] / "data/build/causal-crossover"
DIETS = {"UPF": ("PROC", "UNPROC"), "LCLF": ("LC", "LF")}
UPF_DIET = {
    "BaseLine": "BA", "Processed": "PROC", "Processe": "PROC", "UltraPro": "PROC",
    "Unprocessed": "UNPROC", "Unproces": "UNPROC",
}
ASSAYS = {
    "UPF": {6: "fasting_glucose", 36: "fasting_insulin", 35: "fasting_nefa",
            34: "fasting_c_peptide", 37: "fasting_homa_ir"},
    "LCLF": {"Glucose": "fasting_glucose", "Insulin": "fasting_insulin",
             "Free Fatty Acids,Serum": "fasting_nefa", "C-Peptide, Serum": "fasting_c_peptide"},
}
UNITS = {
    "fasting_homa_ir": "index", "ogtt_homa_ir": "index", "matsuda": "index",
    "ogtt_glucose_120": "mg/dL", "fasting_glucose": "mg/dL", "fasting_insulin": "uIU/mL",
    "fasting_nefa": "mmol/L", "fasting_c_peptide": "ng/mL", "liver_pdff": "percentage_points",
    "liver_pdff_label_only": "percentage_points", "energy_intake": "kcal/day",
}
KEYS = ["id", "diet"]


def align_diets(daily, roster, study):
    a, b = DIETS[study]
    require(roster.index.is_unique and set(daily.id) == set(roster.index), "Roster mismatch")
    require(not daily.duplicated(["id", "day"]).any(), "Repeated daily intake")
    offset = daily.day - daily.daysondiet
    require(daily.daysondiet.between(1, 14).all() and set(offset) == {0, 14}, "Unexpected diet days")
    sequences = daily.assign(phase=1 + offset / 14).groupby(["id", "phase"]).diet.agg(
        lambda x: x.unique().item()
    ).unstack()
    first = sequences[1].reindex(roster.index)
    require(first.value_counts().to_dict() == {a: 10, b: 10 if study == "UPF" else 6},
            "Unexpected first-period sequence counts")
    require(sequences[2].eq(first.map({a: b, b: a})).all(), "Expected opposite diets")
    order = first.map({a: "PU", b: "UP"}) if study == "UPF" else first
    require(daily.dietorder.eq(daily.id.map(order)).all(), "Conflicting diet order")
    if study == "LCLF":
        require(roster.firstdiet.eq(first).all(), "Conflicting baseline assignment")
    return first


def period(frame, first):
    return frame.diet.eq(frame.id.map(first)).map({True: 1, False: 2}).mask(frame.diet.eq("BA"), 0)


def measure(source, table, roster, study):
    data = read(source, table)
    if study == "UPF":
        data["diet"] = data.diet.replace(UPF_DIET)
    return data[data.id.isin(roster.index)].copy()


def linked_visits(study):
    upf = study == "UPF"
    with archive(study) as source:
        roster = read(source, "baseline").set_index("id")
        daily = read(source, "dailyintake" if upf else "foodsnackday")
        first = align_diets(daily, roster, study)
        blood = measure(source, "bloodpartone" if upf else "labblood", roster, study)
        ogtt = measure(source, "ogttgraph" if upf else "bloodseries", roster, study)
        indices = measure(source, "ogttindex" if upf else "insulinindex", roster, study)
        scans = measure(source, "liverfat" if upf else "liver", roster, study)

    marker, value = ("flag", "observedvalue") if upf else ("observationname", "value")
    blood = blood[blood[marker].isin(ASSAYS[study])].copy()
    visit = period(blood, first)
    if upf:
        require(blood.nvisits.eq(visit + 1).all(), "UPF lab visit conflicts with diet order")
    else:
        require(blood.day.where(visit.eq(0)).dropna().eq(1).all() and
                blood.day.where(visit.eq(1)).dropna().isin([12, 14, 15]).all() and
                blood.day.where(visit.eq(2)).dropna().eq(29).all(), "Unexpected LCLF lab days")
        # Single-analyte endpoints keep their released measurement even when the labs span two days.
        day = blood.pivot(index=KEYS, columns=marker, values="day").rename(columns=ASSAYS[study])
        same_draw = day.fasting_glucose.eq(day.fasting_insulin)
    labs = blood.pivot(index=KEYS, columns=marker, values=value).rename(columns=ASSAYS[study])
    homa = labs.fasting_glucose * labs.fasting_insulin / 405
    if upf:
        pd.testing.assert_series_equal(labs.fasting_homa_ir, homa, check_names=False)
    else:
        require(same_draw.sum() == len(same_draw) - 1, "Check fasting glucose and insulin draw dates")
        labs["fasting_homa_ir"] = homa.where(same_draw)

    if upf:
        t0 = ogtt[ogtt.time.eq(0)].set_index(KEYS)
        ogtt_homa = t0.glucose * t0.insulin / 405
        g120 = ogtt[ogtt.time.eq(120)].set_index(KEYS).glucose
    else:
        require(ogtt.time.eq(120).all() and ogtt.testname.eq("OGTT Test Glucose Serial -").all(),
                "Expected 120-minute OGTT glucose")
        i = indices.set_index(KEYS)
        pd.testing.assert_series_equal(i.homair, i.glucosebase * i.insulinbase / 405, check_names=False)
        ogtt_homa = i.homair
        g120 = ogtt.set_index(KEYS).value
    matsuda = indices.set_index(KEYS).matsuda
    ogtt_values = [ogtt_homa.rename("ogtt_homa_ir"), g120.rename("ogtt_glucose_120"), matsuda.rename("matsuda")]
    expected = {(pid, diet) for pid in roster.index for diet in DIETS[study]}
    require(all(v.index.is_unique and set(v.index) == expected and v.notna().all() for v in ogtt_values),
            "Unexpected OGTT endpoint coverage")

    scans["diet"] = scans.diet.replace({"Baseline": "BA"})
    if upf:
        liver = 100 * scans.set_index(KEYS).pdff_bht2t1
    else:
        # Scan-day numbering places baseline at day 13. Keep the release's diet label
        # only when it also agrees with the sequence-defined first/second phase.
        phase = period(scans, first)
        day = scans.daysinstudy
        aligned = ((phase.eq(0) & day.eq(13)) | (phase.eq(1) & day.between(14, 28)) |
                   (phase.eq(2) & day.gt(28)))
        require((~aligned).sum() == 2, "Unexpected LCLF scan alignment")
        liver = 100 * scans[aligned].set_index(KEYS).bh_mrs_pdff
    energy = daily.groupby(KEYS).ei.agg(["mean", "count"])
    require(energy["count"].value_counts().to_dict() == ({14: 40} if upf else {14: 31, 13: 1}),
            "Unexpected ad libitum calories coverage")

    combined = labs
    for series in ogtt_values + [liver.rename("liver_pdff"), energy["mean"].rename("energy_intake")]:
        combined = combined.join(series, how="outer", validate="1:1")
    if not upf:
        combined = combined.join((100 * scans.set_index(KEYS).bh_mrs_pdff).rename("liver_pdff_label_only"),
                                 how="outer", validate="1:1")
    return roster, first, combined


def endpoint_records(study):
    roster, first, combined = linked_visits(study)
    a, b = DIETS[study]
    for endpoint in UNITS:
        if endpoint not in combined:
            continue
        grid = combined[endpoint].unstack().reindex(roster.index)
        base = grid.get("BA", pd.Series(float("nan"), index=grid.index))
        p1, p2 = grid[a].where(first.eq(a), grid[b]), grid[b].where(first.eq(a), grid[a])
        for seq, baseline, start, end in zip(first.eq(a), base, p1, p2, strict=True):
            yield study, endpoint, UNITS[endpoint], int(seq), baseline, start, end


def main():
    ROOT.mkdir(parents=True, exist_ok=True)
    columns = ["study", "endpoint", "unit", "index_diet_first", "baseline", "p1", "p2"]
    rows = pd.DataFrame([row for study in DIETS for row in endpoint_records(study)], columns=columns)
    rows.to_csv(ROOT / "panel.tsv", sep="\t", index=False, na_rep="NA", float_format="%.9f")
    print(rows.groupby(["study", "endpoint"])[["baseline", "p1", "p2"]].count().to_string())


if __name__ == "__main__":
    main()
