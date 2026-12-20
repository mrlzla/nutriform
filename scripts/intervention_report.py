"""Package published aggregate insulin-resistance comparisons offline."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLES = {
    "forward":"intervention-ir", "ward":"intervention-ward", "expansion":"adipose-expansion",
    "adipose":"adipose-long", "ectopic":"ectopic-transfer", "lipids":"lipid-signals",
    "pancreas":"pancreas-clamps", "surgery":"surgery-ir",
}


def build():
    data = {}
    for key,name in TABLES.items():
        with (ROOT / f"docs/{name}.csv").open(newline="") as src:
            data[key] = list(csv.DictReader(src))
    payload = json.dumps(data,ensure_ascii=False,separators=(",",":")).replace("<","\\u003c")
    return Path(__file__).with_name("intervention.html").read_text().replace("__DATA__",payload)


if __name__=="__main__":
    path = ROOT / "data/build/intervention.html"
    path.parent.mkdir(exist_ok=True,parents=True)
    path.write_text(build())
    print(path)
