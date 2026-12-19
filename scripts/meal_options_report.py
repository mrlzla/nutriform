"""Package synthetic Lean forecasts and aggregate validation data. No participant input."""
import argparse
import csv
import io
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"
BIN = ROOT / ".lake/build/bin/nutriform"
TIMES = [480,720,1080]
SLEEP = [5,7,8]
ACTIVITY = [0,10,20,30]
LABELS = ["Rice", "Rice + chicken", "Rice + chicken + olive oil", "Rice + black beans"]


def read(key):
    with (DOC / f"context-{key}.csv").open() as source:
        return list(csv.DictReader(source))


def refresh():
    # Feed the already scaled nutrient totals from the Lean catalog example
    # to the same executable for every scenario, avoiding repeated file scans.
    with (ROOT / "examples/meal-options.tsv").open() as source:
        rows = list(csv.reader(source,delimiter="\t"))
    output = rows[:7]
    meals = read("example")[:4]
    for i,meal in enumerate(meals):
        for t in TIMES:
            for a in ACTIVITY:
                for s in SLEEP:
                    key = f"option_{i}_{t}_{a}_{s}"
                    amounts = [meal[k+"_g"] for k in ("carbs","protein","fat","fiber")]
                    output.append([key,2400+t,t,100,2,"NA",*amounts,a,s,t+300,"NA","NA","NA"])
    with TemporaryDirectory() as folder:
        path = Path(folder)/"synthetic.tsv"
        with path.open("w",newline="") as out:
            csv.writer(out,delimiter="\t",lineterminator="\n").writerows(output)
        csv_text = subprocess.check_output([BIN,"personal","compare",path],cwd=ROOT,text=True)
    records = list(csv.DictReader(io.StringIO(csv_text)))
    if len(records) != len(output)-7 or not all(r["history"]=="6" for r in records):
        raise ValueError("Invalid synthetic scenario count")
    for idx,source in enumerate(meals):
        row = next(r for r in records if r["case"] == f"option_{idx}_480_0_8")
        if any(row[k]!=source[k] for k in source if k!="case"):
            raise ValueError("The generated grid does not match the direct recipe calculations")
    (DOC/"context-grid.csv").write_text(csv_text)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--refresh",action="store_true",help="Recompute the synthetic grid in Lean")
    if parser.parse_args().refresh:
        refresh()
    data = {k:read(k) for k in ["grid","pairs","scores","processing","exercise"]}
    data["labels"],data["activity"],data["sleep"],data["times"] = LABELS,ACTIVITY,SLEEP,TIMES
    if len(data["grid"]) != len(LABELS)*len(ACTIVITY)*len(SLEEP)*len(TIMES):
        raise ValueError("Unexpected grid size")
    html = Path(__file__).with_name("meal_options.html").read_text()
    raw = json.dumps(data,ensure_ascii=False,separators=(",",":")).replace("<",r"\u003c")
    out = ROOT / "data/build/meal-options.html"
    out.parent.mkdir(exist_ok=True,parents=True)
    out.write_text(html.replace("/*DATA*/",raw))
    print(out)


if __name__=="__main__":
    main()
