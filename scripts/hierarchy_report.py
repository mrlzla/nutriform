"""Build the offline comparison from aggregate Lean outputs only."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def build():
    data = {}
    for key in ["coverage", "glucose", "repeats", "repeat-parameters", "intake-scores"]:
        with (ROOT / f"docs/hier-{key}.csv").open(newline="") as src:
            data[key] = list(csv.DictReader(src))
    payload = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    return Path(__file__).with_name("hierarchy.html").read_text().replace("__DATA__", payload)


if __name__ == "__main__":
    path = ROOT / "data/build/hierarchy.html"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(build())
    print(path)
