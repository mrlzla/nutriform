#!/usr/bin/env python3
"""Prepare longitudinal observations from the Edinburgh exercise-timing trial."""

import argparse
import csv
import hashlib
import io
from collections import Counter
from math import isclose, isfinite
from pathlib import Path
from urllib.request import urlopen

import openpyxl


BUILD = Path(__file__).resolve().parents[1] / "data/build/mediation-extra"
EDINBURGH_URL = "https://researchdata.bath.ac.uk/672/1/Data.xlsx"
EDINBURGH_SHA256 = "dfd28d29ae05e8986d6d0290111371665a2d9f76c2810fb377d78a97febec853"

ARMS = {
    "CONTROL": ("control", 9),
    "BREAKFAST-EXERCISE": ("carb_before_exercise", 12),
    "EXERCISE-BREAKFAST": ("exercise_before_carb", 9),
}

# One-based Excel columns. The glucose, insulin, NEFA and C-peptide cells
# are the fasting samples of the baseline and post-intervention OGTTs.
COLUMNS = {
    "weight_0": 3,
    "weight_3": 4,
    "weight_6": 5,
    "waist_0": 9,
    "waist_3": 10,
    "waist_6": 11,
    "peak_fat_0": 21,
    "peak_fat_3": 22,
    "peak_fat_6": 23,
    "glucose_0": 83,
    "glucose_6": 92,
    "insulin_0": 101,
    "insulin_6": 110,
    "ogis_0": 123,
    "ogis_6": 124,
    "nefa_0": 126,
    "nefa_6": 133,
    "cpep_0": 140,
    "cpep_6": 147,
}
FIELDS = [
    "id", "arm", "weight_0", "weight_3", "weight_6",
    "waist_0", "waist_3", "waist_6", "peak_fat_0", "peak_fat_3", "peak_fat_6",
    "lipid_exercise_week1", "glucose_0", "glucose_6", "insulin_0", "insulin_6",
    "ogis_0", "ogis_6", "nefa_0", "nefa_6", "cpep_0", "cpep_6", "ogis_complete",
]


def load_source(path: Path) -> bytes:
    if path.exists():
        data = path.read_bytes()
    else:
        with urlopen(EDINBURGH_URL, timeout=60) as response:
            data = response.read()
    if hashlib.sha256(data).hexdigest() != EDINBURGH_SHA256:
        raise ValueError(f"Unexpected SHA-256 for Edinburgh workbook at {path}")
    if not path.exists():
        path.write_bytes(data)
    return data


def measured(value: object) -> float | None:
    if value in (None, "-"):
        return None
    if type(value) not in (int, float) or not isfinite(value):
        raise ValueError(f"Unexpected measurement {value!r}")
    return float(value)


def prepare_edinburgh(data: bytes) -> list[dict]:
    workbook = openpyxl.load_workbook(io.BytesIO(data), read_only=True, data_only=True)
    try:
        rows = list(workbook["Training Study"].values)
    finally:
        workbook.close()

    records = []
    counts = Counter()
    arm = None
    for row in rows[1:]:
        label = row[0]
        if label is None:
            continue
        if label in ARMS:
            arm, _ = ARMS[label]
            continue
        if not isinstance(label, int) or arm is None or label != counts[arm] + 1:
            raise ValueError(f"Unexpected participant row {label!r} in {arm!r}")
        counts[arm] += 1

        record = {field: measured(row[column - 1]) for field, column in COLUMNS.items()}
        record["id"] = f"{arm}_{label:02}"
        record["arm"] = arm
        for field in ("insulin_0", "insulin_6"):
            # Mercodia 10-1113-01: 6 pmol/L per mU/L (one µU/mL).
            record[field] /= 6.0

        first_session = measured(row[23])
        if (first_session is None) != (arm == "control"):
            raise ValueError(f"Unexpected training session for {record['id']}")
        record["lipid_exercise_week1"] = first_session

        # A cached baseline index exists for a row with an incomplete baseline
        # profile. The release marks the corresponding paired change as missing.
        published_change = measured(row[124])
        record["ogis_complete"] = int(published_change is not None)
        if published_change is not None and not isclose(
            record["ogis_6"] - record["ogis_0"], published_change, abs_tol=1e-8
        ):
            raise ValueError(f"Paired OGIS check failed for {record['id']}")
        records.append(record)

    if counts != {arm: count for arm, count in ARMS.values()}:
        raise ValueError(f"Released roster differs from published arm sizes: {counts}")
    return records


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=BUILD)
    args = parser.parse_args()
    args.output_dir.mkdir(parents=True, exist_ok=True)
    records = prepare_edinburgh(load_source(args.output_dir / "edinburgh.xlsx"))
    output = args.output_dir / "edinburgh.tsv"
    with output.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, FIELDS, delimiter="\t", lineterminator="\n")
        writer.writeheader()
        writer.writerows(records)
    print(f"Wrote {len(records)} Edinburgh rows to {output}")


if __name__ == "__main__":
    main()
