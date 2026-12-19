"""Package the aggregate Lean export for offline inspection. No fitting here."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data/build/serial-plaque.html"


def main():
    with (ROOT / "docs/serial-plaque-predictions.csv").open() as source:
        rows = list(csv.DictReader(source))
    template = Path(__file__).with_name("serial_plaque.html").read_text()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(template.replace("/*DATA*/", json.dumps(rows).replace("<", r"\u003c")))
    print(OUT)


if __name__ == "__main__":
    main()
