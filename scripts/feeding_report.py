"""Build a self-contained study explorer using only aggregate Lean exports."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data/build/feeding.html"


def main():
    exports = {}
    for key in ["feeding-panel", "feeding-fluid", "panel-scores", "panel-appetite",
                "feeding-genotype", "training-response"]:
        with (ROOT / f"docs/{key}.csv").open() as source:
            exports[key] = list(csv.DictReader(source))
    shell = Path(__file__).with_name("feeding.html").read_text()
    packed = json.dumps(exports, ensure_ascii=False, separators=(",", ":")).replace("<",r"\u003c")
    OUT.parent.mkdir(exist_ok=True, parents=True)
    OUT.write_text(shell.replace("/*DATA*/", packed))
    print(OUT)


if __name__ == "__main__":
    main()
