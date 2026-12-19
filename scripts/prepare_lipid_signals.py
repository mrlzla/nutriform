#!/usr/bin/env python3
# /// script
# requires-python = ">=3.10"
# dependencies = ["openpyxl==3.1.5"]
# ///
"""Prepare within-participant muscle lipid and insulin resistance changes."""

import argparse
import csv
import hashlib
import math
from collections import Counter
from pathlib import Path
from urllib.request import urlopen

import openpyxl


OUTPUT = Path(__file__).resolve().parents[1] / "data/build/lipid-signals"
SOURCES = {
    "gancheva.xlsx": (
        "https://media.springernature.com/original/springer-static/esm/art%3A10.1038%2Fs41467-019-12081-0/MediaObjects/41467_2019_12081_MOESM4_ESM.xlsx",
        "860c16e02e9a9a6ca60ef0cf6c42d3557e46e5b7b9b45c99feaad6b16f5c972b",
    ),
    "misty.xlsx": (
        "https://ndownloader.figshare.com/files/42507022",
        "e073fde8ac9a735ef07cc99c0abb39b0aa26f6b7f02cdd694685af001ca15a08",
    ),
}
HEADER = [
    "study", "participant_index", "group", "week", "resistance_log_micro", "dag_log_micro",
    "cer_log_micro", "nefa_log_micro", "tag_log_micro", "pkc_log_micro", "downstream_log_micro",
    "near_zero_clamp_m",
]


def require(condition, message):
    if not condition:
        raise ValueError(message)


def fetch(name, offline):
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
        temporary = path.with_suffix(".tmp")
        temporary.write_bytes(blob)
        temporary.replace(path)
    return path


def positive(value):
    return type(value) in (float, int) and math.isfinite(value) and value > 0


def log_change(before, after):
    if positive(before) and positive(after):
        return math.log(after) - math.log(before)
    return None


def ratio_change(pre, post, num, den):
    numerator = log_change(pre[num], post[num])
    denominator = log_change(pre[den], post[den])
    if numerator is None or denominator is None:
        return None
    return numerator - denominator


def encode(*values):
    return ["" if x is None else round(x * 1_000_000) for x in values]


def gancheva(book):
    rows = iter(book["Fig 1"].values)
    header = tuple(s.strip() for s in next(rows))
    require(header == (
        "Patient", "Timepoint", "Insulin", "Free fatty acids", "M value", "M_DAG_18_1_18_1",
        "LD_Cer_C18", "totJNK", "pJNK", "PKCthetaMEM", "PKCthetaCYT",
    ), "Unexpected Gancheva Figure 1 headers")
    require(next(rows)[:2] == ("dumy", 1), "Expected workbook placeholder before participant blocks")
    participants = {}
    for _ in range(49):
        visits = [next(rows) for _ in range(5)]
        key = visits[0][0]
        require(isinstance(key, str) and key not in participants and
                [v[:2] for v in visits] == [(key, 1), (None, 2), (None, 3), (None, 4), (None, 5)],
                "Unexpected Gancheva participant block or visit order")
        participants[key] = visits
    require(all(v[1] is None for v in rows), "Unexpected Gancheva visits outside surgery blocks")

    records = []
    for index, visits in enumerate(participants.values(), 1):
        pre = visits[0]
        for week, post in zip((2, 12, 24, 52), visits[1:]):
            m, dag, cer, nefa = (log_change(pre[c], post[c]) for c in (4, 5, 6, 3))
            if None in (m, dag, cer, nefa):
                continue
            pkc = ratio_change(pre, post, num=9, den=10)
            jnk = ratio_change(pre, post, num=8, den=7)
            near_zero_clamp_m = int(min(pre[4], post[4]) <= 0.01)
            records.append([
                "Gancheva2019", index, "surgery", week, *encode(-m, dag, cer, nefa, None, pkc, jnk),
                near_zero_clamp_m,
            ])
    require(Counter(row[3] for row in records) == {2: 7, 12: 5, 24: 7, 52: 6},
            "Unexpected Gancheva paired records")
    return records


def keyed_rows(book, sheet, variables):
    rows = iter(book[sheet].values)
    header = next(rows)
    require(header[:2] == ("MISTY", "Athlete - 0, DM - 1"), f"Unexpected MISTY ID columns in {sheet}")
    columns = {name: header.index(name) for name in variables}
    records = {}
    for row in rows:
        identifier, group = row[:2]
        require(identifier is not None and identifier not in records and group in (0, 1),
                f"Invalid or duplicate MISTY key in {sheet}")
        records[identifier] = group, {name: row[col] for name, col in columns.items()}
    require(len(records) == 56, f"Unexpected MISTY row count in {sheet}")
    return records


def misty(book):
    biopsy_variables = [k + " " + t for k in ("Total TAG", "Total DAG", "Total Ceramides", "P/T AKT")
                        for t in ("Pre", "Post")]
    fasting_variables = [k + " " + t for k in ("HOMA2", "NEFA") for t in ("PRE", "POST")]
    biopsy = keyed_rows(book, "Table 4", biopsy_variables)
    fasting = keyed_rows(book, "Table 5", fasting_variables)
    require(biopsy.keys() == fasting.keys(), "MISTY biopsy/fasting IDs differ")
    records = []
    for index, (identifier, (group, lipids)) in enumerate(biopsy.items(), 1):
        clinical_group, markers = fasting[identifier]
        require(group == clinical_group, "MISTY biopsy/fasting group codes differ")
        dag, cer, tag, akt = (log_change(lipids[k + " Pre"], lipids[k + " Post"])
                              for k in ("Total DAG", "Total Ceramides", "Total TAG", "P/T AKT"))
        homa, nefa = (log_change(markers[k + " PRE"], markers[k + " POST"]) for k in ("HOMA2", "NEFA"))
        if None in (homa, dag, cer, nefa, tag):
            continue
        label = "training_t2d" if group else "detraining_athletes"
        week = 8 if group else 4
        records.append(["MISTY2024", index, label, week, *encode(homa, dag, cer, nefa, tag, None, akt), 0])
    require(Counter(row[2] for row in records) == {"training_t2d": 10, "detraining_athletes": 10},
            "Unexpected MISTY paired records")
    return records


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true", help="Use and verify already-downloaded workbooks")
    args = parser.parse_args()
    OUTPUT.mkdir(mode=0o700, parents=True, exist_ok=True)
    records = []
    for name, extract in [("gancheva.xlsx", gancheva), ("misty.xlsx", misty)]:
        book = openpyxl.load_workbook(fetch(name, args.offline), data_only=True, read_only=True)
        try:
            records.extend(extract(book))
        finally:
            book.close()
    target = OUTPUT / "pairs.tsv"
    temporary = target.with_suffix(".tmp")
    with temporary.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle, delimiter="\t", lineterminator="\n")
        writer.writerow(HEADER)
        writer.writerows(records)
    temporary.replace(target)
    counts = Counter((study, participant) for study, participant, *_ in records)
    print(f"Prepared {len(records)} observed comparisons from {len(counts)} participants across two studies")


if __name__ == "__main__":
    main()
