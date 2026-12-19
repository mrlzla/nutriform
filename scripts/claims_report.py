"""Package the aggregate Lean exports into a self-contained offline explorer."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data/build/claims.html"


def main():
    exports = {"topics":json.loads((ROOT / "docs/claims.json").read_text())}
    for key in ["holdouts","scores"]:
        with (ROOT / f"docs/claim-{key}.csv").open() as f:
            exports[key] = list(csv.DictReader(f))
    html = Path(__file__).with_name("claims.html").read_text()
    OUT.parent.mkdir(parents=True,exist_ok=True)
    data = json.dumps(exports,ensure_ascii=False,separators=(",",":")).replace("<",r"\u003c")
    OUT.write_text(html.replace("/*DATA*/",data))
    print(OUT)


if __name__ == "__main__":
    main()
