#!/usr/bin/env python3
# /// script
# requires-python = ">=3.10"
# dependencies = ["openpyxl==3.1.5", "xlrd==2.0.2"]
# ///
"""Extract public, paired fasting and clamp data to the ignored build directory."""

import argparse
import csv
import hashlib
import math
from dataclasses import dataclass
from pathlib import Path
from urllib.request import urlopen

import openpyxl
import xlrd


OUTPUT = Path(__file__).resolve().parents[1] / "data/build/clamp-ir"
PLOS = "https://journals.plos.org/plosone/article/file?id=10.1371%2Fjournal.pone.0143880.s010&type=supplementary"
PMC = "https://pmc-oa-opendata.s3.amazonaws.com/PMC11946896.1/42255_2025_1236_MOESM"
SOURCES = {
    "ohashi.xls": (PLOS, "ce1594dd0916895cfd05275189eefd606946e4a27730f4200e66e51833281b1a"),
    "fgf_s3.xlsx": (f"{PMC}4_ESM.xlsx", "98ec2c08803b533af25c65a741d72880836ebbcedacb64e9c666cb0429f692de"),
    "fgf_ext_s3.xlsx": (f"{PMC}8_ESM.xlsx", "e6b5ca06d50a026bff9f23d610e93c16f87d0aee4d6aa4f17ec9dfd36318c353"),
}
HEADER = [
    "study", "protocol_group", "fasting_glucose_mg_dl_micro", "fasting_insulin_uu_ml_micro",
    "gir_mg_kg_min_micro", "late_glucose_mg_dl_micro", "late_insulin_uu_ml_micro",
    "published_model_outlier",
]


@dataclass(frozen=True)
class Record:
    study: str
    group: int
    glucose: float
    insulin: float
    gir: float
    late_glucose: float
    late_insulin: float
    model_outlier: bool = False

    def to_row(self):
        measurements = (self.glucose, self.insulin, self.gir, self.late_glucose, self.late_insulin)
        if not all(math.isfinite(x) and x > 0 for x in measurements):
            raise ValueError(f"Invalid measurement in {self.study} protocol group {self.group}")
        return [self.study, self.group, *(round(x * 1_000_000) for x in measurements), int(self.model_outlier)]


def require(condition, msg):
    if not condition:
        raise ValueError(msg)


def fetch(name: str, offline: bool) -> Path:
    url, digest = SOURCES[name]
    path = OUTPUT / name
    if path.exists():
        blob = path.read_bytes()
    else:
        if offline:
            raise FileNotFoundError(path)
        with urlopen(url, timeout=60) as response:
            blob = response.read()
    require(hashlib.sha256(blob).hexdigest() == digest, f"Unexpected source bytes for {name}")
    if not path.exists():
        path.write_bytes(blob)
    return path


def ohashi(path: Path) -> list[Record]:
    sheet = xlrd.open_workbook(path, formatting_info=True).sheet_by_name("data")
    cols = (0, 7, 27, 37, 36, 46)
    headers = [sheet.cell_value(1, c) for c in cols]
    require(headers == ["No", "GIR", "C-PG(0)", "C-IRI(0)", "C-PG at end", "C-IRI at end"],
            "Unexpected Ohashi header")
    records = []
    for i in range(2, sheet.nrows):
        person, gir, glucose, insulin, late_g, late_i = [sheet.cell_value(i, c) for c in cols]
        require(person == i - 1, "Unexpected Ohashi subject order")
        # The eight rows shaded gray in the source were outliers for the authors' dynamic model.
        xf = sheet.cell_xf_index(i, 0)
        require(xf in {83, 164}, "Unexpected Ohashi formatting")
        records.append(Record("Ohashi2015", 0, glucose, insulin, gir, late_g, late_i, xf == 164))
    require(len(records) == 121 and sum(r.model_outlier for r in records) == 8, "Unexpected Ohashi counts")
    return records


def nicolaisen(fig_path: Path, ext_path: Path) -> list[Record]:
    figures = openpyxl.load_workbook(fig_path, data_only=True, read_only=False)
    extended = openpyxl.load_workbook(ext_path, data_only=True, read_only=False)
    records = []
    for group, n, gir_panel, glucose_panel, insulin_panel in [(2, 5, "4e", "4e", "4g"), (3, 6, "4f", "4f", "4h")]:
        gir = figures[f"Figure {gir_panel}"]
        g = extended[f"EXT FIG {glucose_panel}"]
        i = extended[f"EXT FIG {insulin_panel}"]
        first = 2 + n
        require(gir.cell(4, first).value == "HP" and
                g.cell(4, first).value == i.cell(4, first).value == "HPD", "Missing habitual diet block")
        require([gir.cell(row, 1).value for row in range(9, 14)] == [60, 75, 90, 105, 120],
                "Unexpected GIR averaging window")
        require([g.cell(row, 1).value for row in (5, 11, 13)] == [0, 90, 120] and
                [i.cell(row, 1).value for row in (5, 7, 8)] == [0, 90, 120],
                "Unexpected glucose or insulin sampling times")
        for offset, col in enumerate(range(first, first + n)):
            # Panels e/f publish the mean over the last 60 minutes separately from the traces.
            # Check the series ordering within the GIR panel via its rounded 15-minute trace.
            published_gir = gir.cell(19 + offset, 2).value
            samples = [gir.cell(row, col).value for row in range(9, 14)]
            trapezoid_mean = (samples[0] / 2 + sum(samples[1:-1]) + samples[-1] / 2) / 4
            require(abs(trapezoid_mean - published_gir) <= 0.4, "GIR summary does not match its series")
            # The panels give the same grid of phase/series columns without subject IDs.
            # This positional pairing is evaluated separately in the Lean linkage sensitivity.
            records.append(Record(
                "Nicolaisen2025", group, 18 * g.cell(5, col).value, i.cell(5, col).value,
                published_gir, 9 * (g.cell(11, col).value + g.cell(13, col).value),
                (i.cell(7, col).value + i.cell(8, col).value) / 2,
            ))
    require(len(records) == 11, "Unexpected Nicolaisen counts")
    return records


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true", help="Use and verify already-downloaded workbooks")
    args = parser.parse_args()
    OUTPUT.mkdir(parents=True, exist_ok=True)
    ohashi_path, figure4, extended4 = [fetch(name, args.offline) for name in SOURCES]
    records = ohashi(ohashi_path) + nicolaisen(figure4, extended4)
    result = OUTPUT / "participants.tsv"
    temporary = result.with_suffix(".tmp")
    with temporary.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle, delimiter="\t", lineterminator="\n")
        writer.writerow(HEADER)
        writer.writerows(r.to_row() for r in records)
    temporary.replace(result)
    print(f"Prepared {len(records)} observed participant visits across two studies in {result}")


if __name__ == "__main__":
    main()
