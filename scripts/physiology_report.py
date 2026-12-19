"""Build a self-contained viewer from aggregate, excluded-study results."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLES = {
    "oral": "suppression-transfer", "timing": "suppression-kinetics",
    "labs": "suppression-fasting", "tracer": "tracer-suppression",
    "disposal": "tracer-disposal", "clamp": "clamp-transfer",
    "peptide": "challenge-dynamics-scores", "late": "challenge-dynamics-time-holdout",
}


def build():
    data = {}
    for key, name in TABLES.items():
        with (ROOT / f"docs/{name}.csv").open(newline="") as src:
            data[key] = list(csv.DictReader(src))
    payload = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("<","\\u003c")
    return Path(__file__).with_name("physiology.html").read_text().replace("__DATA__", payload)


if __name__ == "__main__":
    path = ROOT / "data/build/physiology.html"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(build())
    print(path)
