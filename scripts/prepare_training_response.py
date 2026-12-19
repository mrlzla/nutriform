#!/usr/bin/env python3
"""Extract relative VO₂peak observations from three publisher supplements.

Pass Bonafiglia S1 XLSX, Renwick supplementary ZIP, and de Lannoy S1 XLSX.
The script checks schemas, pairs observations, and writes Lean to stdout.
"""

import argparse
from collections import Counter
from decimal import Decimal
from io import BytesIO
from zipfile import ZipFile

from prepare_followup import checked, rows

BONA = "864a19e5825db14a401db86f9d041b7060e9dcd458f631fd9c7dc180e0182124"
DELANNOY = "cf00da423b8007eb4605490a2f61dd5b4e906dbb45c3c55a6df7a3581d6f889d"
RENWICK = "1f81ede99bde269e9270bcc2ff6a3c253ca00c240d7cc8722d275eef4c762215"


def hundredths(value):
    scaled = Decimal(value) * 100
    rounded = round(scaled)
    if rounded <= 0 or abs(scaled - rounded) > Decimal("0.000001"):
        raise ValueError(f"Invalid relative VO₂peak {value}")
    return rounded


def bonafiglia(path):
    first_label, header, times, *data = rows(checked(path, BONA))
    if (first_label["A"], header["C"], times["C"], times["D"]) != (
        "Training Period 1", "Relative VO2 (ml/min/kg)", "Pre", "Post"
    ):
        raise ValueError("Bonafiglia relative VO₂peak columns changed")
    periods = [{}, {}]
    period = 0
    for row in data:
        person = row["A"]
        if person == "Training Period 2" and period == 0:
            period = 1
            continue
        if not person.isdigit() or person in periods[period]:
            raise ValueError("Unexpected or duplicate Bonafiglia row")
        periods[period][person] = (row["B"], hundredths(row["C"]), hundredths(row["D"]))
    first, second = periods
    if len(first) != 21 or first.keys() != second.keys():
        raise ValueError("Bonafiglia crossover IDs or count changed")
    output = []
    for person, a in first.items():
        b = second[person]
        if {a[0], b[0]} != {"SIT", "END"}:
            raise ValueError("Crossover requires one pair per protocol")
        sit, end = (a, b) if a[0] == "SIT" else (b, a)
        output.append((*sit[1:], *end[1:], a[0] == "SIT"))
    # Match the protocols first, then sort by baseline to avoid reproducing source IDs/order.
    return sorted(output)


def renwick(path):
    with ZipFile(checked(path, RENWICK)) as archive:
        s5 = "sms70130-sup-0008-DataS2@Supplementary Material 5.xlsx"
        header, *data = rows(BytesIO(archive.read(s5)))
    if [header[c] for c in "ABCEGI"] != [
        "ParticipantID", "Allocation", "BslVO2Rel1", "BslVO2Rel2", "PstVO2Rel1", "PstVO2Rel2"
    ]:
        raise ValueError("Renwick S5 relative VO₂peak columns changed")
    if len({row["A"] for row in data}) != 37 or Counter(r["B"] for r in data) != {
        "LVSIT": 17, "CTL": 20,
    }:
        raise ValueError("Renwick paired sample changed")
    output = []
    for row in data:
        pair = tuple(hundredths(row[c]) if c in row else None for c in "CEGI")
        if (pair[0] is None and pair[1] is None) or pair[2] is None or pair[3] is None:
            raise ValueError("Renwick participant is missing a visit")
        output.append((row["B"] == "LVSIT", *pair))
    return sorted(output, key=lambda x: (x[0], x[1] or x[2]))


def de_lannoy(path):
    header, *data = rows(checked(path, DELANNOY))
    if [header[c] for c in "ABCDEFGSTV"] != [
        "ID", "Group", "Gender", "Age", "WtV00", "WtV24", "BMIV00", "VO2mxV00",
        "VO2mxV24", "TPAEpochPDV00",
    ]:
        raise ValueError("de Lannoy S1 columns changed")
    if len(data) != 216 or len({r["A"] for r in data}) != 216:
        raise ValueError("de Lannoy S1 participant count changed")
    arms = {"Control": ".control", "LVLI": ".lowAmount", "HVLI": ".highAmount",
            "HVHI": ".highIntensity"}
    output = []
    for r in data:
        if any(c not in r for c in "EFST"):
            continue
        baseline = round(100000 * Decimal(r["S"]) / Decimal(r["E"]))
        followup = round(100000 * Decimal(r["T"]) / Decimal(r["F"]))
        age, sex = int(r["D"]), r["C"]
        activity = optional_nat(int(r["V"]) if "V" in r else None)
        if min(baseline, followup) <= 0 or sex not in {"Female", "Male"} or not 18 <= age < 100:
            raise ValueError("Unexpected de Lannoy measurement")
        output.append((arms[r["B"]], baseline, followup, age, sex == "Female", activity))
    if Counter(r[0] for r in output) != {
        ".control": 42, ".lowAmount": 53, ".highAmount": 56, ".highIntensity": 41,
    }:
        raise ValueError("de Lannoy complete-case counts changed")
    return sorted(output, key=lambda row: (row[0], row[1], *row[3:]))


def optional_nat(value):
    return f"(some {value})" if value is not None else "none"


def lean_value(value):
    if type(value) is bool:
        return str(value).lower()
    return str(value)


def render(name, ty, data):
    return (f"def {name} : List {ty} := [\n" + ",\n".join(
        "  ⟨" + ", ".join(map(lean_value, row)) + "⟩" for row in data
    ) + "\n]\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bonafiglia_xlsx")
    parser.add_argument("renwick_zip")
    parser.add_argument("de_lannoy_xlsx")
    args = parser.parse_args()
    a = bonafiglia(args.bonafiglia_xlsx)
    b = renwick(args.renwick_zip)
    # Renwick releases one single-test baseline. Keep its missingness explicit.
    observed = [
        (arm, optional_nat(pre1), optional_nat(pre2), post1, post2)
        for arm, pre1, pre2, post1, post2 in b
    ]
    print("""module

/-! Generated by scripts/prepare_training_response.py.
Relative VO₂peak in hundredths of mL/kg/min. Sources and extraction in
`docs/TRAINING_RESPONSE.md`. Each row is a participant without a source ID. -/
@[expose] public section
namespace NutriForm.Validation.TrainingResponse

structure CrossoverReadings where
  sitPre : Nat
  sitPost : Nat
  endurancePre : Nat
  endurancePost : Nat
  sitFirst : Bool

structure RandomizedReadings where
  assignedSprint : Bool
  preFirst : Option Nat
  preSecond : Option Nat
  postFirst : Nat
  postSecond : Nat

inductive TreadmillArm where
  | control | lowAmount | highAmount | highIntensity
  deriving DecidableEq

structure TreadmillReadings where
  arm : TreadmillArm
  baseline : Nat
  followup : Nat
  ageYears : Nat
  female : Bool
  activityEpochs : Option Nat
""")
    print(render("bonafigliaReadings", "CrossoverReadings", a))
    print(render("renwickReadings", "RandomizedReadings", observed))
    print(render("deLannoyReadings", "TreadmillReadings", de_lannoy(args.de_lannoy_xlsx)))
    print("end NutriForm.Validation.TrainingResponse")


if __name__ == "__main__":
    main()
