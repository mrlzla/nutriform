"""Offline mediation viewer. Only aggregate outputs enter this file."""
from pathlib import Path
import csv
import json

ROOT = Path(__file__).resolve().parents[1]
TABLES = ["sequential","joint","transport","bridge","ward","clamp"]


def build():
    data = {}
    for key in TABLES:
        with (ROOT / f"docs/mediation-{key}.csv").open(newline="") as src:
            data[key] = list(csv.DictReader(src))
    payload = json.dumps(data,ensure_ascii=False,separators=(",",":")).replace("<","\\u003c")
    return Path(__file__).with_name("mediation.html").read_text().replace("__DATA__",payload)


if __name__=="__main__":
    path = ROOT / "data/build/mediation.html"
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(build())
    print(path)
