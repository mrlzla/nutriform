"""Prepare longitudinal serum assays and two-stage clamp data under data/build."""
import csv
from hashlib import sha256
from pathlib import Path

import pandas as pd
import requests
from openpyxl import load_workbook

from prepare_challenge_dynamics import CACHE as BATH_CACHE, bath_source
from prepare_feeding_panel import archive, read
from prepare_tracer_ir import BUILD as CLAMPS, book, oxford
from study_registry import (ASSAY_INTERVALS, ASSAY_KEY, CLAMP_KEY, OXFORD_KEY,
                            pancreas_assays, pancreas_clamps, pancreas_oxford, validate_counts)

BUILD = Path(__file__).resolve().parents[1] / "data/build"
OUT = BUILD / "pancreas"
ASSAYS = ["glucose", "peptide", "insulin"]
ASSAY_HEADER = ["study", "person", "phase", "interval",
                *(f"{v}_{t}" for t in ("start", "end") for v in ASSAYS)]
CLAMP_HEADER = ["study", "person", "visit", "dose_increment", "low_insulin", "high_insulin"]
OXFORD_STAGE_HEADER = ["group", "person", "stage", "peptide_day", "peptide_night",
                       "isr_day", "isr_night", "insulin_day", "insulin_night",
                       "clearance_day", "clearance_night", "gain_day", "gain_night"]
OXFORD_WEIGHT_HEADER = ["person", "session", "stage", "linked", "isr_before", "isr_after",
                        "insulin_before", "insulin_after"]
BATH_NAMES = {"Glucose": "glucose", "C-peptide": "peptide", "Insulin": "insulin"}
BATH_UNITS = {"Glucose": "mmol/L", "C-peptide": "pg/mL", "Insulin": "pmol/L"}
BATH_VISITS = ["Baseline", "Week 4", "Week 12"]
TIMES = [0, 30, 60, 120]
LUUKKONEN_DIGEST = "eea380e58744c3496294eceaff24412fdbd7f8918136bb014c543e9f5d73ce16"
LUUKKONEN_URL = "https://pmc-oa-opendata.s3.amazonaws.com/PMC7132133.1/pnas.1922344117.sd01.xlsx"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def triplet(row):
    values = tuple(float(row[var]) for var in ASSAYS)
    require(min(values) > 0, "Invalid assay concentration")
    return values


def contrast_rows(study, person, phase, assays):
    for interval, (before, after) in ASSAY_INTERVALS.items():
        if before in assays and after in assays:
            yield study, person, phase, interval, *assays[before], *assays[after]


def bath():
    workbook = pd.read_excel(bath_source(), sheet_name="Sheet1", header=None)
    records = workbook.iloc[7:].set_index(1)
    require(len(records) == 60 and records.index.is_unique and not records.index.hasnans,
            "Unexpected Bath roster")
    columns = {}
    for col in workbook.columns:
        name = str(workbook.at[5, col]).strip()
        visit = str(workbook.at[4, col]).strip()
        if name not in BATH_NAMES or visit not in BATH_VISITS or pd.notna(workbook.at[1, col]):
            continue
        minute = 0 if workbook.at[3, col] == "Fasting" else int(str(workbook.at[2, col]).split()[0])
        if minute not in TIMES:
            continue
        key = BATH_VISITS.index(visit), minute, BATH_NAMES[name]
        require(key not in columns and workbook.at[6, col] == BATH_UNITS[name],
                f"Unexpected Bath assay {key}")
        columns[key] = col
    require(len(columns) == len(BATH_VISITS) * len(TIMES) * len(ASSAYS), "Incomplete Bath grid")

    # Use common observed draws for all three assays. The early and full meal
    # comparisons use the same complete profiles at each visit.
    for person, (_, row) in enumerate(records.iterrows(), 1):
        phases = {phase: {} for phase in ["fasting", "meal-0-30", "meal-0-120"]}
        for visit in range(len(BATH_VISITS)):
            series = {t: pd.to_numeric(pd.Series(
                {a: row[columns[visit, t, a]] for a in ASSAYS}), errors="coerce") for t in TIMES}
            if series[0].notna().all():
                phases["fasting"][visit] = triplet(series[0])
            if all(series[t].notna().all() for t in TIMES):
                for phase, grid in [("meal-0-30", TIMES[:2]), ("meal-0-120", TIMES)]:
                    area = sum((series[t] + series[u]) * (u - t) / 2 for t, u in zip(grid, grid[1:]))
                    phases[phase][visit] = triplet(area / grid[-1])
        for phase, assays in phases.items():
            yield from contrast_rows("Bath", person, phase, assays)


def nih(study):
    with archive(study) as z:
        roster = read(z, "baseline").id
        if study == "UPF":
            raw = read(z, "bloodpartone").rename(columns={"nvisits": "visit"})
            names = {6: "glucose", 34: "peptide", 36: "insulin"}
            labs = raw[raw.flag.isin(names)].pivot(index=["id", "visit"], columns="flag",
                                                  values="observedvalue").rename(columns=names)
            require(set(labs.index.get_level_values("visit")) == {1, 2, 3}, "Unexpected UPF visits")
        else:
            raw = read(z, "labblood")
            days = read(z, "foodsnackday")
            # Establish the visit order from daily intake and the randomized
            # diet labels. Some first-period draws are earlier than day 15.
            periods = days.assign(visit=2 + (days.day - days.daysondiet) / 14)
            periods = periods[["id", "diet", "visit"]].drop_duplicates()
            raw = raw.merge(periods, on=["id", "diet"], how="left", validate="m:1")
            require(raw.visit.isna().equals(raw.diet.eq("BA")), "Unexpected LCLF visit alignment")
            raw["visit"] = raw.visit.fillna(1)
            names = {"Glucose": "glucose", "C-Peptide, Serum": "peptide", "Insulin": "insulin"}
            labs = raw[raw.observationname.isin(names)].pivot(
                index=["id", "visit", "date"], columns="observationname", values="value")
            labs = labs.rename(columns=names).dropna(subset=ASSAYS).droplevel("date")
            require(labs.index.is_unique, "Multiple complete LCLF records in one period")
    require(roster.is_unique and len(roster) == {"UPF": 20, "LCLF": 16}[study], "Unexpected NIH roster")
    for person, source_id in enumerate(roster, 1):
        profile = labs.loc[source_id].dropna(subset=ASSAYS)
        assays = {int(visit) - 1: triplet(row) for visit, row in profile.iterrows()}
        yield from contrast_rows(study, person, "fasting", assays)


def luukkonen():
    name = "luukkonen.xlsx"
    cached = BUILD / "ectopic" / name
    path = cached if cached.is_file() else OUT / name
    if path.is_file():
        blob = path.read_bytes()
    else:
        response = requests.get(LUUKKONEN_URL, timeout=(10, 60))
        response.raise_for_status()
        blob = response.content
    require(sha256(blob).hexdigest() == LUUKKONEN_DIGEST, "Unexpected Luukkonen workbook")
    if not path.is_file():
        path.write_bytes(blob)
    sheet = load_workbook(path, data_only=True)["Fig 4"]
    rows = [3, 23, 18]
    require([sheet.cell(r, 2).value for r in rows] == ["Glucose", "C-peptide", "Insulin"],
            "Unexpected Luukkonen panel layout")
    for p in range(10):
        draws = []
        for label, col in [("Before", p + 3), ("After", p + 14)]:
            require(all(sheet.cell(r - 1, col).value == label for r in rows), "Mismatched panels")
            g, c, i = (sheet.cell(r, col).value for r in rows)
            # HOMA verifies joint glucose/insulin position in each visit.
            homa = sheet.cell(28, col).value
            require(min(g, c, i) > 0 and abs(g * i / 405 - homa) < 0.01,
                    "Unverified Luukkonen glucose/insulin alignment")
            draws.extend([g, c, i])
        yield "Luukkonen", p + 1, "fasting", "entry-first", *draws


def clamps():
    # Oxford extraction already cross-checks the Figure 5A insulin columns
    # against Figure 2C/E's glucose disposal and insulin-normalized disposal.
    CLAMPS.mkdir(exist_ok=True, parents=True)
    _, profiles = oxford()
    require(len(profiles) == 24, "Unexpected Oxford cohort")
    for row in profiles:
        person = row[0]
        for visit, offset in [("entry", 0), ("second", 1)]:
            low, high = row[4 + offset], row[6 + offset]
            require(high > low > 0, "Unexpected Oxford insulin stages")
            yield "Oxford", person, visit, 40, low, high
    sheet = book("cold.xlsx")["Supplemental Table 3"]
    expected = ["baseline", "low insulin phase", "high insulin phase"]
    for visit, header in [("entry", 6), ("second", 23), ("third", 40)]:
        require([sheet.cell(header, c).value for c in (5, 6, 7)] == expected and
                sheet.cell(header - 1, 5).value == "Plasma insulin (mU/l)", "Unexpected clamp units")
        for p in range(1, 10):
            row = header + p
            require(sheet.cell(row, 1).value == p, "Unexpected Maastricht participant order")
            low, high = [sheet.cell(row, c).value for c in (6, 7)]
            if high == "x":
                continue
            require(high > low > 0, "Unexpected Maastricht insulin stages")
            yield "Maastricht", p, visit, 30, 6 * low, 6 * high



OXFORD_STAGES = ["basal", "low", "high"]


def oxford_clearance(sheet, peptide):
    for group, group_label in enumerate(["MASLD", "Ctrl"]):
        block = group * 2
        for session, session_label in enumerate(["day", "night"]):
            k = block + session
            for panel, start in [(peptide, 2 + k * 12), (sheet, 22 + k * 12)]:
                require(" ".join(panel.cell(2, start).value.split()) == f"{group_label} {session_label}"
                        and [panel.cell(3, start + p).value for p in range(12)] == list(range(1, 13)),
                        "Unexpected Oxford C-peptide or secretion series order")
        for p in range(12):
            insulin = [[sheet.cell(3 + p, 1 + group * 6 + stage * 2 + session).value
                        for stage in range(3)] for session in range(2)]
            gain = [(high - low) / 40 for _, low, high in insulin]
            require(min(gain) > 0, "Invalid Oxford incremental insulin response")
            for stage, name in enumerate(OXFORD_STAGES):
                cp, ir, cl = [], [], []
                for session in range(2):
                    k = block + session
                    col = 79 + group * 6 + stage * 2 + session
                    cp.append(peptide.cell(4 + stage, 2 + k * 12 + p).value)
                    ir.append(sheet.cell(4 + stage, 22 + k * 12 + p).value)
                    cl.append(sheet.cell(3 + p, col).value)
                    if stage == 0:
                        require(abs(ir[-1] / (cl[-1] * insulin[session][0]) - 1) < 0.004,
                                "Unverified Oxford basal secretion, insulin and clearance order")
                difference = sheet.cell(3 + p, 92 + group + stage * 2).value
                require(abs(cl[1] - cl[0] - difference) < 0.00001 and min(cp + ir + cl) > 0,
                        "Check Oxford clearance panel pairing")
                yield group_label, p + 1, name, cp[0], cp[1], ir[0], ir[1], insulin[0][stage], \
                    insulin[1][stage], cl[0], cl[1], gain[0], gain[1]


def oxford_weight_loss(figure, reference):
    stages = ("Basal", "Low insulin", "High insulin")
    require(tuple(" ".join(figure.cell(4 + s, 146).value.split()) for s in range(3)) == stages,
            "Unexpected Oxford follow-up stages")
    for start, label in [(147, "MASLD BL day"), (158, "MASLD BL night"),
                         (169, "MASLD FU day"), (180, "MASLD FU night")]:
        require(" ".join(figure.cell(2, start).value.split()) == label and
                [figure.cell(3, start + p).value for p in range(11)] == list(range(1, 12)),
                "Unexpected Oxford follow-up secretion order")
    reference_profiles = {
        tuple(reference.cell(3 + p, 1 + offset).value for offset in range(6)): p for p in range(12)
    }
    for p in range(11):
        baseline = tuple(figure.cell(3 + p, 132 + offset).value for offset in range(6))
        ref = reference_profiles.get(baseline)
        for session, session_label in enumerate(["day", "night"]):
            if ref is not None:
                # The two figures use different ISR scaling. For ten exact
                # insulin profiles, check a constant ISR scale within session.
                scale = [figure.cell(4 + s, 147 + session * 11 + p).value /
                         reference.cell(4 + s, 22 + session * 12 + ref).value for s in range(3)]
                require(max(scale) / min(scale) < 1.004, "Unverified follow-up ISR alignment")
            for stage, name in enumerate(OXFORD_STAGES):
                offset = session + stage * 2
                a = figure.cell(4 + stage, 147 + session * 11 + p).value
                b = figure.cell(4 + stage, 169 + session * 11 + p).value
                c, d = baseline[offset], figure.cell(3 + p, 138 + offset).value
                require(min(a, b, c, d) > 0, "Invalid Oxford follow-up data")
                yield p + 1, session_label, name, int(ref is not None), a, b, c, d

def save(name, header, rows):
    with (OUT / name).open("w", newline="") as output:
        writer = csv.writer(output, delimiter="\t", lineterminator="\n")
        writer.writerow(header)
        for row in rows:
            writer.writerow([f"{v:.9f}" if isinstance(v, float) else v for v in row])


def validate_assays(frame):
    require(not frame.duplicated([*ASSAY_KEY, "person"]).any(), "Duplicate pancreas assay record")
    validate_counts(pancreas_assays(), ASSAY_KEY, frame.to_dict("records"), "Pancreas assays")


def validate_clamps(frame):
    require(not frame.duplicated([*CLAMP_KEY, "person"]).any(), "Duplicate pancreas clamp visit")
    plan = pancreas_clamps()
    validate_counts(plan, CLAMP_KEY, frame.to_dict("records"), "Pancreas clamps")
    dose = {(row["study"], row["visit"]): row["dose_increment"] for row in plan}
    entry = set(frame.loc[frame.visit == "entry", ["study", "person"]]
                .itertuples(index=False, name=None))
    for study, person, visit, increment in frame[
        ["study", "person", "visit", "dose_increment"]
    ].itertuples(index=False, name=None):
        require((study, person) in entry, f"{study} participant {person}: missing entry clamp")
        require(increment == dose[study, visit], f"{study} {visit}: unexpected insulin dose increment")


def validate_oxford(stages, weight):
    plan = pancreas_oxford()
    reference = stages.assign(panel="reference", session="paired")
    weight_plan = [row for row in plan if row["panel"] == "weight"]
    weight_group, = {row["group"] for row in weight_plan}
    followup = weight.assign(panel="weight", group=weight_group)
    for frame, design in [(reference, [p for p in plan if p["panel"] == "reference"]),
                          (followup, weight_plan)]:
        require(not frame.duplicated([*OXFORD_KEY, "person"]).any(), "Duplicate Oxford profile")
        validate_counts(design, OXFORD_KEY, frame.to_dict("records"), "Oxford profiles")
    require(followup.linked.isin([0, 1]).all(), "Invalid Oxford linkage flag")
    require(followup.groupby("person").linked.nunique().eq(1).all(),
            "Inconsistent Oxford linkage across visits")
    linked = [{**row, "people": row["linked_people"]} for row in weight_plan]
    validate_counts(linked, OXFORD_KEY, followup[followup.linked == 1].to_dict("records"),
                    "Linked Oxford profiles")


def main():
    OUT.mkdir(exist_ok=True, parents=True)
    # The source download functions cache the original bytes and verify SHA-256.
    BATH_CACHE.mkdir(exist_ok=True, parents=True)
    (BUILD / "feeding").mkdir(exist_ok=True, parents=True)
    assays = [*bath(), *nih("UPF"), *nih("LCLF"), *luukkonen()]
    clamp_rows = list(clamps())
    validate_assays(pd.DataFrame(assays, columns=ASSAY_HEADER))
    validate_clamps(pd.DataFrame(clamp_rows, columns=CLAMP_HEADER))
    oxford_book = book("oxford_s3.xlsx")
    source = oxford_book["Fig. 5"]
    clearance_rows = list(oxford_clearance(source, oxford_book["Fig. S4"]))
    weight_rows = list(oxford_weight_loss(oxford_book["Fig. 7"], source))
    validate_oxford(pd.DataFrame(clearance_rows, columns=OXFORD_STAGE_HEADER),
                    pd.DataFrame(weight_rows, columns=OXFORD_WEIGHT_HEADER))
    save("oxford-stages.tsv", OXFORD_STAGE_HEADER, clearance_rows)
    save("oxford-weight.tsv", OXFORD_WEIGHT_HEADER, weight_rows)
    save("assays.tsv", ASSAY_HEADER, assays)
    save("clamps.tsv", CLAMP_HEADER, clamp_rows)
    frame = pd.DataFrame(assays)
    print(frame.groupby([0, 2, 3]).size().to_string())


if __name__ == "__main__":
    main()
