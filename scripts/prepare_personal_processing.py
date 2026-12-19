#!/usr/bin/env python3
"""Replay the Hutchins crossover and print aggregate coefficients and checks."""
from __future__ import annotations

import argparse
import hashlib
from pathlib import Path
from statistics import mean
from urllib.request import urlopen
from zipfile import ZipFile

from openpyxl import load_workbook


ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / "data/build/personal-processing"
PAIRS = CACHE / "hutchins-pairs.tsv"
NAME = "Data_Smoothie_FINAL_UPLOAD.xlsx"
URL = "https://data.mendeley.com/public-api/zip/3m82byt9s3/download/1"
DIGEST = "a22025f49f3f60fd580456003e9b9c9890f4a835040837c24fa1b3eac9402023"
CAPILLARY_TIMES = (0, 15, 30, 45, 60, 90, 120)
CGM_TIMES = tuple(range(0, 121, 5))
MG_PER_MMOL = 18.0156


def verified_workbook() -> Path:
    workbook = CACHE / NAME
    if not workbook.exists():
        CACHE.mkdir(parents=True, exist_ok=True)
        archive = CACHE / "hutchins.zip"
        if not archive.exists():
            with urlopen(URL, timeout=30) as response:
                archive.write_bytes(response.read())
        with ZipFile(archive) as source:
            files = [name for name in source.namelist() if Path(name).name == NAME]
            if len(files) != 1:
                raise ValueError(f"Expected a single {NAME} in the dataset archive")
            payload = source.read(files[0])
        if hashlib.sha256(payload).hexdigest() != DIGEST:
            raise ValueError("Unexpected dataset checksum")
        workbook.write_bytes(payload)
    if hashlib.sha256(workbook.read_bytes()).hexdigest() != DIGEST:
        raise ValueError("Unexpected cached workbook checksum")
    return workbook


def trapezoid(times: tuple[int, ...], values: list[float | None], positive: bool) -> float:
    known = [(minute, value) for minute, value in zip(times, values, strict=True)
             if value is not None]
    if known[0][0] != 0 or known[-1][0] != 120:
        raise ValueError("Both endpoints of the glucose trace are required")
    base = known[0][1]
    result = 0.0
    for (left, glucose_left), (right, glucose_right) in zip(known, known[1:]):
        start, end = glucose_left - base, glucose_right - base
        height = (start + end) / 2
        if positive and min(start, end) < 0:
            height = 0 if max(start, end) <= 0 else max(start, end)**2 / (2 * abs(start - end))
        result += (right - left) * height
    return result


def read_arms(workbook: Path) -> dict:
    book = load_workbook(workbook, data_only=True, read_only=True)
    try:
        table = list(book["MASTER"].values)
    finally:
        book.close()
    if tuple(table[1][47:72]) != tuple(f"{t} min" for t in CGM_TIMES):
        raise ValueError("Unexpected CGM timing in the workbook")
    if any(table[2][12 + (t // 15) * 4] != "Capillary  mean" for t in CAPILLARY_TIMES):
        raise ValueError("Unexpected capillary columns in the workbook")
    arms = {}
    for row in table[4:]:
        person, arm = row[1], row[6]
        if isinstance(person, int) and arm in {"CONTROL", "WHOLE", "BLEND"}:
            if (person, arm) in arms:
                raise ValueError(f"Duplicate visit for arm {arm}")
            arms[person, arm] = row
    if set(arms) != {(p, a) for p in range(1, 16) for a in ("CONTROL", "WHOLE", "BLEND")}:
        raise ValueError("Expected 15 paired crossover records and glucose controls")
    return arms


def cgm_mean(row: tuple) -> float:
    return trapezoid(CGM_TIMES, list(row[47:72]), positive=False) * MG_PER_MMOL / 120


def capillary_iauc(row: tuple) -> float:
    return trapezoid(CAPILLARY_TIMES, [row[12 + (t // 15) * 4] for t in CAPILLARY_TIMES],
                     positive=True)


def summarize(pairs: list[tuple[float, float]]) -> dict[str, float]:
    ref, alt = zip(*pairs)
    differences = [y - x for x, y in pairs]
    delta = mean(differences)
    # Each residual uses an offset fit on the other participants only.
    errors = [d - mean(differences[:i] + differences[i + 1:]) for i, d in enumerate(differences)]
    sorted_errors = sorted(errors)
    # Nearest rank 10th and 90th percentiles for 15 held-out residuals.
    return {
        "n": len(pairs),
        "referenceMean": mean(ref),
        "alternativeMean": mean(alt),
        "referenceMin": min(ref),
        "referenceMax": max(ref),
        "delta": delta,
        "errorLow": sorted_errors[1],
        "errorHigh": sorted_errors[-2],
        "unchangedMae": mean(map(abs, differences)),
        "modelMae": mean(map(abs, errors)),
        "unchangedRmse": mean(d*d for d in differences)**0.5,
        "modelRmse": mean(e*e for e in errors)**0.5,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workbook", type=Path, help="Local copy of the exact archived workbook")
    parser.add_argument("--export-pairs", action="store_true", help="Write ignored TSV for Lean replay")
    args = parser.parse_args()
    workbook = args.workbook or verified_workbook()
    if hashlib.sha256(workbook.read_bytes()).hexdigest() != DIGEST:
        raise ValueError("Unexpected workbook checksum")
    source = read_arms(workbook)
    pairs = [(cgm_mean(source[p, "WHOLE"]), cgm_mean(source[p, "BLEND"]))
             for p in range(1, 16)]
    if args.export_pairs:
        CACHE.mkdir(parents=True, exist_ok=True)
        lines = ["whole_mg_dl\tblend_mg_dl"]
        lines.extend(f"{ref:.10f}\t{alt:.10f}" for ref, alt in pairs)
        PAIRS.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("metric,value")
    for key, value in summarize(pairs).items():
        print(f"{key},{value:.8f}")
    for arm in ("WHOLE", "BLEND"):
        # Arithmetic mean of person-specific ratios, matching the Redfern aggregate.
        gi = [100 * capillary_iauc(source[p, arm]) / capillary_iauc(source[p, "CONTROL"])
              for p in range(1, 16)]
        print(f"capillaryGI{arm.title()},{mean(gi):.8f}")


if __name__ == "__main__":
    main()
