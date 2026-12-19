"""Package published aggregate exports into a self-contained offline explorer."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"


def build():
    datasets = {}
    for key in ["repeats", "third", "peers", "noise", "sequence", "prior-day"]:
        with (DOC / f"challenge-{key}.csv").open(newline="") as src:
            datasets[key] = list(csv.DictReader(src))
    parts = (DOC / "challenge-digestion.txt").read_text().strip().split("\n\n")
    datasets["gastric"] = list(csv.DictReader(parts[1].splitlines()))
    datasets["summary"] = list(csv.DictReader(parts[2].splitlines()))
    encoded = json.dumps(datasets, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    return Path(__file__).with_name("repeated.html").read_text().replace("__DATA__", encoded)


if __name__ == "__main__":
    path = ROOT / "data/build/repeated.html"
    path.parent.mkdir(exist_ok=True, parents=True)
    path.write_text(build())
    print(path)
