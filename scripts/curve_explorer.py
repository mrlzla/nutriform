"""Package Lean-calculated measurements for offline visual comparison."""
import csv
import io
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data/build"


def main():
    command = [ROOT / ".lake/build/bin/nutriform", "ir", "validate", "regulation", "samples"]
    raw = subprocess.check_output(command, cwd=ROOT, text=True)
    records = list(csv.DictReader(io.StringIO(raw)))
    if len(records) != 71 or len({(r["person"], r["dose_g"]) for r in records}) != 71:
        raise ValueError("Incomplete glucose curve export")
    template = Path(__file__).with_name("curves.html").read_text()
    OUT.mkdir(exist_ok=True, parents=True)
    (OUT / "glucose-curves.csv").write_text(raw)
    (OUT / "glucose-curves.html").write_text(
        template.replace("__DATA__", json.dumps(records, separators=(",", ":"))))


if __name__ == "__main__":
    main()
