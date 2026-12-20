"""Assemble the offline explorer using only audited aggregates from the release."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT/"docs"


def table(name):
    with (DOC/(name+".csv")).open(newline="") as src:
        return list(csv.DictReader(src))


def build():
    data = {
        "questions":json.loads((DOC/"claims.json").read_text()),
        "votes":table("reliability-directions"),
        "loss":table("reliability-stress"),
        "sources":[r for r in table("evidence-inventory") if r["fixed_record_role"] in ("training","test")],
    }
    data["questions"] = [{"title":t["title"],"limit":t["limit"],
                           "families":[r[0] for r in t["tests"]]} for t in data["questions"]]
    payload = json.dumps(data,ensure_ascii=False,separators=(",",":")).replace("<","\\u003c")
    return Path(__file__).with_name("reliability.html").read_text().replace("__DATA__",payload)


if __name__=="__main__":
    path = ROOT/"data/build/reliability.html"
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(build())
    print(path)
