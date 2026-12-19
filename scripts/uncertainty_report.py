"""Package Lean's aggregate CSVs as a standalone offline CT comparison."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data/build/uncertainty.html"


def main():
    exports = {}
    for panel in ["points", "intervals", "adapt"]:
        with (ROOT / f"docs/uncertainty-{panel}.csv").open() as f:
            exports[panel] = list(csv.DictReader(f))
    js = json.dumps(exports, separators=(",", ":")).replace("<", r"\u003c")
    html = Path(__file__).with_name("uncertainty.html").read_text()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(html.replace("/*DATA*/", js))
    print(OUT)


if __name__ == "__main__":
    main()
