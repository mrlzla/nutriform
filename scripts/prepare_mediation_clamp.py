#!/usr/bin/env python3
# /// script
# requires-python = ">=3.10"
# dependencies = ["openpyxl==3.1.5"]
# ///
"""Prepare adjacent-visit marker changes and later clamp outcomes after surgery."""

import argparse
import csv
import hashlib
from collections import Counter
from pathlib import Path
from urllib.request import urlopen

from prepare_lipid_signals import (
    OUTPUT as LIPID_CACHE,
    SOURCES,
    encode,
    fetch,
    log_change,
    openpyxl,
    positive,
    require,
)


OUTPUT = Path(__file__).resolve().parents[1] / "data/build/mediation-clamp"
NAME = "gancheva.xlsx"
HEADER = [
    "participant_index", "start_week", "marker_week", "outcome_week",
    "m_start_micro", "m_marker_micro", "m_outcome_micro",
    "nefa_change_log_micro", "insulin_change_log_micro",
    "dag_change_log_micro", "ceramide_change_log_micro",
]
WINDOWS = ((0, 2, 12), (2, 12, 24), (12, 24, 52))


def source(offline):
    if (LIPID_CACHE / NAME).exists():
        return fetch(NAME, True)
    path = OUTPUT / NAME
    url, digest = SOURCES[NAME]
    if path.exists():
        blob = path.read_bytes()
    else:
        if offline:
            raise FileNotFoundError(path)
        with urlopen(url, timeout=60) as response:
            blob = response.read()
    require(hashlib.sha256(blob).hexdigest() == digest, f"Unexpected source bytes for {NAME}")
    if not path.exists():
        temporary = path.with_suffix(".tmp")
        temporary.write_bytes(blob)
        temporary.replace(path)
    return path


def extract(sheet):
    rows = iter(sheet.values)
    headers = tuple(column.strip() for column in next(rows))
    expected = ("Patient", "Timepoint", "Insulin", "Free fatty acids",
                "M value", "M_DAG_18_1_18_1", "LD_Cer_C18")
    require(headers[:7] == expected, "Unexpected Gancheva Figure 1 headers")
    require(next(rows)[:2] == ("dumy", 1), "Expected workbook placeholder before participant blocks")
    identifiers = set()
    observed = []
    for person in range(1, 50):
        visits = [next(rows) for _ in range(5)]
        key = visits[0][0]
        require(isinstance(key, str) and key not in identifiers and
                [visit[:2] for visit in visits] ==
                [(key, 1), (None, 2), (None, 3), (None, 4), (None, 5)],
                "Unexpected Gancheva participant block or visit order")
        identifiers.add(key)
        for index, weeks in enumerate(WINDOWS):
            start, middle, end = visits[index:index + 3]
            clamps = (start[4], middle[4], end[4])
            if not all(map(positive, clamps)):
                continue
            markers = [log_change(start[column], middle[column]) for column in (3, 2, 5, 6)]
            observed.append([person, *weeks, *encode(*clamps, *markers)])
    require(all(row[1] is None for row in rows), "Unexpected Gancheva visits outside surgery blocks")
    require(Counter(row[3] for row in observed) == {12: 34, 24: 32, 52: 36},
            "Unexpected number of complete clamp triples")
    return observed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true", help="Use verified downloaded workbooks")
    args = parser.parse_args()
    OUTPUT.mkdir(mode=0o700, parents=True, exist_ok=True)
    book = openpyxl.load_workbook(source(args.offline), data_only=True, read_only=True)
    try:
        records = extract(book["Fig 1"])
    finally:
        book.close()
    target = OUTPUT / "windows.tsv"
    temporary = target.with_suffix(".tmp")
    with temporary.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle, delimiter="\t", lineterminator="\n")
        writer.writerow(HEADER)
        writer.writerows(records)
    temporary.replace(target)
    print(f"Prepared {len(records)} clamp windows from {len({r[0] for r in records})} participants")


if __name__ == "__main__":
    main()
