"""Package published aggregate predictions as an offline explorer."""
import csv
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]


def main():
    exports = {}
    counts = {"glucose":72, "intake":14, "mass":32, "trajectory":8, "markers":30}
    for topic, n in counts.items():
        with (ROOT / f"docs/personal-{topic}.csv").open() as source:
            rows = list(csv.DictReader(source))
        if len(rows) != n or any(not r["test"] or r.get("train") == r["test"] for r in rows):
            raise ValueError(f"Check holdouts and schema for {topic}")
        exports[topic] = rows
    data = json.dumps(exports, ensure_ascii=False, separators=(",",":")).replace("<",r"\u003c")
    html = Path(__file__).with_name("personal.html").read_text()
    out = ROOT/"data/build/personal.html"
    out.parent.mkdir(parents=True,exist_ok=True)
    out.write_text(html.replace("/*DATA*/",data))
    print(out)


if __name__=="__main__":
    main()
