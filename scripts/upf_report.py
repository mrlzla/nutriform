"""Package the Lean validation exports locally. No calculations on participant data."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data/build/upf.html"


def main():
    exports = {}
    for key in ["scores", "rows", "cohort"]:
        exports[key] = []
        for source in (["upf-health"] if key == "cohort" else ["upf", "upf-health", "adaptation"]):
            with (ROOT / f"docs/{source}-{key}.csv").open() as f:
                exports[key].extend(csv.DictReader(f))
    with (ROOT / "docs/adaptation-comparators.csv").open() as f:
        exports["alternatives"] = list(csv.DictReader(f))
    exports["details"] = (ROOT / "docs/upf-exposures.txt").read_text()
    html = Path(__file__).with_name("upf.html").read_text()
    data = json.dumps(exports,ensure_ascii=False,separators=(",",":")).replace("<",r"\u003c")
    OUT.parent.mkdir(parents=True,exist_ok=True)
    OUT.write_text(html.replace("/*DATA*/",data))
    print(OUT)


if __name__=="__main__":
    main()
