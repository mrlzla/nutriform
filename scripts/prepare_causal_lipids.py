#!/usr/bin/env python3
"""Extract the published two-week Wang diet arm means and pooled checks."""

import argparse
import csv
import hashlib
import io
import re
import zipfile
from decimal import Decimal
from pathlib import Path
from urllib.request import urlopen
from xml.etree import ElementTree as ET


OUTPUT = Path(__file__).resolve().parents[1] / "data/build/causal-lipids"
SOURCES = {
    "wang-s2.docx": (
        "https://journals.plos.org/plosone/article/file?id=10.1371/journal.pone.0345338.s003&type=supplementary",
        "4ab7264bb1374f9e12c72d99d7517ab307d9be9edc4cee4ffeac293a312be883",
    ),
    "wang.xml": (
        "https://pmc-oa-opendata.s3.amazonaws.com/PMC13472412.1/PMC13472412.1.xml",
        "37e47902c103592c68ce704ced5ac82f7d0eb33e0d74b4927b41577b35d14d4a",
    ),
}
WORD = {"w": "http://schemas.openxmlformats.org/wordprocessingml/2006/main"}
ENDPOINTS = [
    ("hepatic_triglycerides", "percent", "Hepatic triglycerides (%)", "Hepatic triglycerides (%)c"),
    ("fasting_glucose", "mmol/L", "Blood glucose (mmol/l)", "Blood glucose (mmol/l)c"),
    ("fasting_insulin", "uU/mL", "Serum insulin (µU/ml)a", "Serum insulin (µU/ml)ac"),
    ("homa_ir", "index", "HOMA IR (AU)a", "HOMA-IRac"),
    ("body_weight", "kg", "Body weight (kg)", "Body weight (kg)"),
    ("fat_mass", "kg", "Fat mass (kg)", "Fat mass (kg)"),
    ("visceral_fat_score", "score", "Visceral fat score (AU)", None),
]
HEADER = (
    "endpoint", "unit", "low_calorie_n", "low_carbohydrate_n", "low_calorie_baseline_tenths",
    "low_calorie_followup_tenths", "low_carbohydrate_baseline_tenths", "low_carbohydrate_followup_tenths",
    "interaction_p_thousandths", "pooled_n", "pooled_baseline_tenths", "pooled_followup_tenths",
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def fetch(name, offline):
    url, digest = SOURCES[name]
    path = OUTPUT / name
    if path.exists() or offline:
        data = path.read_bytes()
    else:
        with urlopen(url, timeout=30) as response:
            data = response.read()
    require(hashlib.sha256(data).hexdigest() == digest, f"Unexpected source bytes for {name}")
    if not path.exists():
        path.write_bytes(data)
    return data


def text(node):
    return " ".join("".join(node.itertext()).split())


def mean_tenths(cell):
    match = re.fullmatch(r"(\d+\.\d) ± \d+(?:\.\d+)?[*†]*", cell)
    if match is None:
        raise ValueError(f"Expected a mean ± SD with a one-decimal mean, got {cell!r}")
    return int(Decimal(match[1]) * 10)


def arm_table(blob):
    with zipfile.ZipFile(io.BytesIO(blob)) as archive:
        doc = ET.fromstring(archive.read("word/document.xml"))
    rows = [[text(cell) for cell in row.findall("w:tc", WORD)] for row in doc.findall(".//w:tr", WORD)]
    require(rows[0][1:8:2] == ["Low Calorie Diet(n=23)", "Low Carbohydrate Diet(n=24)",
                                      "Time main effect", "Time * group interaction"], "Unexpected S2 arm header")
    require([rows[1][col] for col in (1, 2, 4, 5)] == ["Pre", "Post", "Pre", "Post"], "Unexpected S2 visit order")
    footnote = " ".join(text(p) for p in doc.findall("./w:body/w:p", WORD))
    samples = re.search(r"Data are means ± SD\. a Sample size: low-calorie group = (\d+), and low-carbohydrate group = (\d+)", footnote)
    require(samples is not None, "Missing S2 mean convention or sample sizes")
    return {row[0]: row for row in rows[2:]}, samples.groups()


def pooled_table(blob):
    doc = ET.fromstring(blob)
    table = next(t for t in doc.findall(".//table-wrap") if t.findtext("label") == "Table 2")
    heading = [text(cell) for cell in table.find("./alternatives/table/thead/tr")]
    require(heading[:3] == ["Mean ± SD", "Pre(n = 47)", "Post(n = 47)"], "Unexpected pooled table header")
    require(text(table.find("table-wrap-foot")).startswith("aSample size is 41."), "Missing pooled subset count")
    rows = [[text(cell) for cell in row] for row in table.findall("./alternatives/table/tbody/tr")]
    return {row[0]: row for row in rows}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true", help="Use and verify cached source files")
    args = parser.parse_args()
    OUTPUT.mkdir(parents=True, exist_ok=True)
    arms, assay_counts = arm_table(fetch("wang-s2.docx", args.offline))
    pooled = pooled_table(fetch("wang.xml", args.offline))
    records = []
    for key, unit, arm_label, pooled_label in ENDPOINTS:
        row = arms[arm_label]
        counts = assay_counts if arm_label.endswith("a") else (23, 24)
        means = [mean_tenths(row[col]) for col in (1, 2, 4, 5)]
        require(re.fullmatch(r"0\.\d{3}", row[9]), f"Unexpected interaction p value for {key}")
        p_value = int(Decimal(row[9]) * 1000)
        pooled_cells = ("NA", "NA", "NA")
        if pooled_label is not None:
            pooled_row = pooled[pooled_label]
            pooled_cells = (41 if pooled_label.endswith("ac") else 47,
                            mean_tenths(pooled_row[1]), mean_tenths(pooled_row[2]))
        records.append((key, unit, *counts, *means, p_value, *pooled_cells))
    with (OUTPUT / "wang.tsv").open("w", encoding="utf-8", newline="") as out:
        writer = csv.writer(out, delimiter="\t", lineterminator="\n")
        writer.writerow(HEADER)
        writer.writerows(records)


if __name__ == "__main__":
    main()
