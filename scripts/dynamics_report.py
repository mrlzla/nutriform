"""Generate an offline reader for daily CSV traces produced by the Lean binary."""

import csv
import io
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"
OUTPUT = ROOT / "data/build/dynamics.html"
# Daily carbohydrate, saturated fat and unsaturated fat in grams. Same expenditure.
DIETS = {
    "Glucose added": ["400", "500/9", "500/9"],
    "Glucose substitution": ["325", "350/9", "350/9"],
    "Saturated fat added": ["250", "1100/9", "500/9"],
    "Unsaturated fat added": ["250", "500/9", "1100/9"],
    "High carbohydrate": ["600", "0", "0"],
    "Reference diet": ["250", "500/9", "500/9"],
}
MODES = ["full", "fixed-insulin", "fixed-target", "no-export", "low-capacity"]


def read_trace(diet, mode):
    cmd = [BIN, "ir", "dynamic", "csv", "14", *diet, "2000", "14", mode]
    data = subprocess.run(cmd, check=True, capture_output=True, text=True).stdout
    rows = list(csv.DictReader(io.StringIO(data)))
    if [int(row["day"]) for row in rows] != list(range(29)):
        raise ValueError(f"Incomplete trajectory for {diet}, {mode}")
    return [
        {k: v if k == "phase" else float(v) for k, v in row.items()}
        for row in rows
    ]


def main():
    report = {
        label: {mode: read_trace(diet, mode) for mode in MODES}
        for label, diet in DIETS.items()
    }
    template = Path(__file__).with_name("dynamics.html").read_text()
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(template.replace("__TRACES__", json.dumps(report, separators=(",", ":"))))
    print(OUTPUT)


if __name__ == "__main__":
    main()
