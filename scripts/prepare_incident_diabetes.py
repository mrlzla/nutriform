"""Prepare longitudinal NHEFS and NLSY79 public-use extracts for Lean."""

import argparse
from collections import Counter
import csv
import hashlib
import io
from pathlib import Path
import shutil
from urllib.request import urlopen
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[1] / "data/build/incident-diabetes"
CDC = "https://wwwn.cdc.gov/nchs/data/"
WEIGHT = {
    1998: "R6344500", 2000: "R6888100", 2002: "R7598500",
    2004: "R8298300", 2006: "T0897300",
}
HEIGHT = ("R1773900", "R0779800", "R0481600")  # most recent available first
HEADER = ("cohort", "fold", "age", "male", "bmi_micro", "diagnosis_year_offset")
MAX_HORIZON = 7


def fetch(folder, directory, name):
    path = folder / name
    if path.exists():
        return path
    temp = path.with_suffix(".part")
    with urlopen(f"{CDC}{directory}/{name}", timeout=60) as response, temp.open("wb") as out:
        shutil.copyfileobj(response, out)
    if temp.stat().st_size < 1_000_000:
        raise ValueError(f"Incomplete CDC download {name}")
    temp.replace(path)
    return path


def fixed(path, expected, *fields):
    """Columns are 1-indexed inclusive according to the CDC documentation."""
    records = {}
    with path.open("rb") as source:
        for line in source:
            record = [line[start - 1:end].strip() for start, end in fields]
            key = int(record[0])
            if key in records or len(line) <= max(end for _, end in fields):
                raise ValueError(f"Duplicate or truncated record in {path.name}")
            records[key] = record[1:]
    if len(records) != expected:
        raise ValueError(f"Expected {expected} records in {path.name}, got {len(records)}")
    return records


def number(value, missing=-1):
    try:
        return int(value)
    except (ValueError, TypeError):
        return missing


def add(rows, cohort, key, age, sex, pounds, height_m, onset):
    if not (sex in (1, 2) and 60 <= pounds <= 600 and 1.2 <= height_m <= 2.2):
        return False
    bmi = pounds * 0.45359237 / height_m**2
    if not 15 <= bmi <= 65:
        return False
    split = hashlib.sha256(f"{cohort}:{key}".encode()).digest()[0] % 5
    rows.append((cohort, split, age, int(sex == 1), round(bmi * 1_000_000), onset))
    return True


def nhefs(folder):
    def interview(name, expected, *columns):
        return fixed(fetch(folder, "nhefs", name), expected, (1, 5), *columns)

    vital = fixed(fetch(folder, "nhefs", "N92vitl.txt"), 14407, (12, 16),
                  (29, 32), (46, 46), (113, 114), (119, 119),
                  (139, 140), (145, 145), (170, 171), (176, 176), (201, 202), (207, 207))
    baseline = interview("N82int.txt", 12220, (1258, 1258), (1862, 1864))
    # The 1986 wave only approached people aged 55–74 at their original NHANES I exam.
    waves = (
        interview("n86int.txt", 3608, (43, 44), (633, 634), (635, 636), (637, 638)),
        interview("n87int.txt", 9998, (90, 91), (719, 720), (721, 722), (723, 724)),
        interview("N92int.txt", 9281, (63, 64), (725, 726), (727, 728), (729, 730)),
    )
    height = fixed(fetch(folder, "nhanes1", "DU4111.txt"), 23808, (1, 5), (266, 269))
    rows = []
    tally = Counter()
    for key, vital_row in vital.items():
        birth, sex, year0, type0, year1, type1, year2, type2, year3, type3 = map(number, vital_row)
        age = 1900 + year0 - birth
        if type0 != 1 or year0 not in (82, 83, 84) or not 35 <= age <= 74 or key not in baseline:
            continue
        history, weight = map(number, baseline[key])
        if history != 2:
            continue
        tally["baseline eligible"] += 1
        if type3 not in (1, 4) or year3 <= year0 + MAX_HORIZON or key not in waves[-1]:
            tally["no eligible final interview"] += 1
            continue
        dates = []
        current_no = False
        possible = False
        for i, (wave, year, kind) in enumerate(zip(waves, (year1, year2, year3), (type1, type2, type3))):
            if key not in wave or kind not in (1, 4) or not year0 < year <= year3:
                continue
            prior, med, reported, diagnosis = map(number, wave[key])
            if reported == 1 and 0 <= diagnosis <= year:
                dates.append(diagnosis)
            if prior == 1 or med == 1 or reported in (1, 96):
                possible = True
            if i == 2:
                current_no = reported in (2, 95)
                if med == 96 or reported == 96:
                    dates.clear()
                    current_no = False
        if dates and min(dates) <= year0:
            tally["date at or before baseline"] += 1
            continue
        if not dates and (possible or not current_no):
            tally["uncertain onset"] += 1
            continue
        h = number(height.get(key, [None])[0]) / 1000  # tenths of a centimeter to metres
        first = min(dates) - year0 if dates else 0
        if not add(rows, "NHEFS", key, age, sex, weight, h, first):
            tally["missing anthropometry"] += 1
    return rows, tally


def nlsy79(path):
    rows = []
    tally = Counter()
    with ZipFile(path) as archive:
        names = [name for name in archive.namelist() if name.endswith(".csv")]
        if len(names) != 1:
            raise ValueError("Expected one CSV from the NLS Investigator basic download")
        with archive.open(names[0]) as source:
            reader = csv.DictReader(io.TextIOWrapper(source, encoding="utf-8-sig", newline=""))
            known = {"R0000100", "R0000500", "R0214800", "H0000200", "H0004900",
                     "H0013201", "H0017600", "H0017701", *HEIGHT, *WEIGHT.values()}
            if not reader.fieldnames or known.difference(reader.fieldnames):
                raise ValueError(f"Missing NLSY79 fields {known.difference(reader.fieldnames or [])}")
            keys = set()
            for row in reader:
                key = int(row["R0000100"])
                if key in keys:
                    raise ValueError("Duplicate NLSY79 respondent")
                keys.add(key)
                year0, year1 = (int(row[var]) for var in ("H0000200", "H0013201"))
                age = year0 - (1900 + int(row["R0000500"]))
                if year0 not in WEIGHT or not 39 <= age <= 49 or int(row["H0004900"]) != 0:
                    continue
                tally["baseline eligible"] += 1
                if year1 <= year0 + MAX_HORIZON:
                    tally["no eligible final interview"] += 1
                    continue
                said, year = (int(row[var]) for var in ("H0017600", "H0017701"))
                if said == 1 and 1900 <= year <= year0:
                    tally["date at or before baseline"] += 1
                    continue
                if said not in (0, 1) or (said == 1 and not year0 < year <= year1 + 1):
                    tally["uncertain onset"] += 1
                    continue
                stature = next((int(row[var]) for var in HEIGHT if 48 <= int(row[var]) <= 86), 0)
                weight = int(row[WEIGHT[year0]])
                first = year - year0 if said == 1 else 0
                if not add(rows, "NLSY79", key, age, int(row["R0214800"]), weight,
                           stature * 0.0254, first):
                    tally["missing anthropometry"] += 1
    if len(keys) != 12686:
        raise ValueError(f"Expected 12686 NLSY79 respondents, got {len(keys)}")
    return rows, tally


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--nlsy", type=Path, default=ROOT / "source/nlsy79.zip")
    parser.add_argument("--source", type=Path, default=ROOT / "source")
    parser.add_argument("--out", type=Path, default=ROOT / "diabetes.tsv")
    args = parser.parse_args()
    if not args.nlsy.is_file():
        parser.error("NLSY79 Basic Download zip is required. See docs/INCIDENT_DIABETES.md.")
    args.source.mkdir(parents=True, exist_ok=True)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    all_rows = []
    for name, (rows, tally) in (("NHEFS", nhefs(args.source)), ("NLSY79", nlsy79(args.nlsy))):
        if not rows:
            raise ValueError(f"No eligible participants in {name}")
        print(name, dict(tally))
        print("  final", len(rows), "cases through year 5 / 7",
              sum(0 < row[-1] <= 5 for row in rows), sum(0 < row[-1] <= 7 for row in rows))
        shared = [row for row in rows if 40 <= row[2] <= 44]
        print("  ages 40–44", len(shared), "cases through year 5 / 7",
              sum(0 < row[-1] <= 5 for row in shared), sum(0 < row[-1] <= 7 for row in shared))
        all_rows.extend(rows)
    with args.out.open("w", encoding="utf-8", newline="") as out:
        writer = csv.writer(out, delimiter="\t", lineterminator="\n")
        writer.writerow(HEADER)
        writer.writerows(sorted(all_rows))


if __name__ == "__main__":
    main()
