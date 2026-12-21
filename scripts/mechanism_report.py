"""Portable aggregate-only comparison of new mechanism experiments."""
import json
from pathlib import Path
from mechanism_audit import ROOT, DOC, read


def build():
    files = {"tests":"mechanism-results","scores":"mechanism-stress",
             "refits":"omega-refits","directions":"mechanism-directions"}
    data = {k:read(DOC/(v+".csv")) for k,v in files.items()}
    text = json.dumps(data,ensure_ascii=False,separators=(",",":")).replace("<","\\u003c")
    return Path(__file__).with_name("mechanism.html").read_text().replace("__DATA__",text)


if __name__=="__main__":
    target = ROOT/"data/build/mechanism.html"
    target.parent.mkdir(parents=True,exist_ok=True)
    target.write_text(build())
    print(target)
