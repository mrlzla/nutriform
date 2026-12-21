"""Package the omega–event audit from public aggregate files only."""
from pathlib import Path
import json
from omega_event_stress import DOC, ROOT, DATA, FAMILIES, read


def build():
    source = {k:[] for k in FAMILIES.values()}
    for key in ["epa-events","la-diet-events"]:
        for r in read(DATA/f"{key}.tsv"):
            source[FAMILIES[r["endpoint"]]].append(r)
    source["trials"] = [dict(cohort=r["trial"]+" · "+r["group"],effect=r["ratio"],lo=r["lo"],
                             hi=r["hi"],source="https://pmc-oa-opendata.s3.amazonaws.com/PMC4836695.1/ramc027623.ww1_default.pdf#page=34")
                        for r in read(DATA/"la-randomized-events.tsv")]
    payload = {"source":source,
               "scores":read(DOC/"omega-event-stress.csv"),
               "trial":read(DOC/"omega-trial-stress.csv"),
               "feeding":[r for r in read(DOC/"mechanism-directions.csv") if r["question"]=="higher-LA-lower-EPA"],
               "survey":[r for r in read(DOC/"omega-joint.csv") if r["sample"]=="day1" and r["target"]=="death54"]}
    data = json.dumps(payload,ensure_ascii=False,separators=(",",":")).replace("<","\\u003c")
    return Path(__file__).with_name("omega_heart.html").read_text().replace("__DATA__",data)


if __name__=="__main__":
    path = ROOT/"data/build/omega-heart.html"
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(build())
    print(path)
