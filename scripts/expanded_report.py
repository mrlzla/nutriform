"""Package the frozen cohort ledger and all Lean forecasts for offline reading."""
import json
from pathlib import Path
from prepare_expanded import ARCHIVE, DOC, ROOT, DATA, SOURCES, read, require


def build():
    meta = {r["cohort"]:(r["source"],r["scope"],r["locator"])
            for r in read(DOC/"evidence-inventory.csv") if r["fixed_record_role"] in ("training","test")}
    for name in SOURCES:
        for r in read(DATA/f"reliability-{name}.tsv"):
            meta[r["cohort"]] = (r["source"],r["population"],r["locator"])
    cohorts = read(ARCHIVE)
    for r in cohorts:
        r["url"],r["scope"],r["locator"] = meta[r["cohort"]]
        require(r["url"].startswith("https://"),"Unsafe citation")
    data = {key:read(DOC/f"expanded-{key}.csv") for key in ["survival","selection","missing","predictions"]}
    data["cohorts"] = cohorts
    payload = json.dumps(data,ensure_ascii=False,separators=(",",":")).replace("<","\\u003c")
    return Path(__file__).with_name("expanded.html").read_text().replace("__DATA__",payload)


if __name__=="__main__":
    path = ROOT/"data/build/expanded.html"
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(build())
    print(path)
