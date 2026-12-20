"""Build a self-contained explorer containing only aggregate trial results."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLES = ["effects","joint","transport","external","heterogeneity","crossover","prediabetes","pancreas"]


def build():
    data = {}
    for key in TABLES:
        with (ROOT / f"docs/causal-{key}.csv").open(newline="") as src:
            data[key] = list(csv.DictReader(src))
    payload = json.dumps(data,ensure_ascii=False,separators=(",",":")).replace("<","\\u003c")
    return Path(__file__).with_name("causal.html").read_text().replace("__DATA__", payload)


if __name__ == "__main__":
    path = ROOT / "data/build/causal.html"
    path.parent.mkdir(exist_ok=True,parents=True)
    path.write_text(build())
    print(path)
