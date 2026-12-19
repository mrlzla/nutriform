"""Build the offline explorer from the versioned aggregate outputs only."""
from pathlib import Path
import csv
import json
import re

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"


def collect():
    data = {}
    for file in ("meal-history", "meal-offsets", "long-risk"):
        with (DOC / (file+".csv")).open() as f:
            data[file] = list(csv.DictReader(f))
    parts = (DOC/"eating-behavior.txt").read_text().strip().split("\n\n")
    data["behavior"] = list(csv.DictReader(parts[0].splitlines()))
    tests = []
    for group in (DOC/"sensor-panel.txt").read_text().strip().split("\n\n")[1:]:
        title, header, *records = group.splitlines()
        for row in records:
            tests.append([title, *row.split(" | ")])
    data["sensor"] = tests
    diabetes = []
    for group in (DOC/"incident-diabetes.txt").read_text().strip().split("\n\n")[1:]:
        title, *lines = group.splitlines()
        if title.startswith("Calendar-year"):
            year = title.split()[-1]
            continue
        if "→" in title:
            study, n, cases, observed = re.fullmatch(
                r"(.+) \| n=(\d+), cases=(\d+), observed=([0-9.]+)%",title).groups()
            diabetes.append([year,study,n,cases,observed,[line.split(" | ") for line in lines[1:5]]])
    data["diabetes"] = diabetes
    if len(diabetes)!=6 or len(data["sensor"])<14 or len(data["behavior"])!=61:
        raise ValueError("Check aggregate report schemas")
    return data


def main():
    raw = json.dumps(collect(),ensure_ascii=False,separators=(",",":")).replace("<",r"\u003c")
    html = Path(__file__).with_name("prospective.html").read_text()
    out = ROOT/"data/build/prospective.html"
    out.parent.mkdir(parents=True,exist_ok=True)
    out.write_text(html.replace("/*DATA*/",raw))
    print(out)


if __name__ == "__main__":
    main()
