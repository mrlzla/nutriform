"""Assemble checked study summaries. Leave every previous holdout out of the refit."""
import csv
from collections import defaultdict
from io import StringIO
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT/"docs"
DATA = ROOT/"data/curated/studies"
ARCHIVE = DATA/"expanded.tsv"
SOURCES = ("diets","lipids","prevention")
COLS = "family cohort role unit effect se precision".split()


def read(p):
    with p.open(newline="") as src:
        return list(csv.DictReader(src, delimiter="\t" if p.suffix==".tsv" else ","))


def require(ok, msg):
    if not ok:
        raise ValueError(msg)


def num(v):
    x = float(v)
    require(math.isfinite(x),"Nonfinite summary")
    return x


def legacy_se(c):
    # Reconstruct matching crude estimates only. No HR-to-RR conversion.
    if c in ("Finnish-DPS","DPP"):
        a,b = (27,59) if c=="Finnish-DPS" else (155,313)
        return math.sqrt(1/a+1/b),"poisson"
    if c in ("Vail","Florida"):
        a,b,n = (110,10,199) if c=="Vail" else (9,0,54)
        return 100*math.sqrt(((a+b)/n-((a-b)/n)**2)/(n-1)),"paired-score"
    if c in ("Oslo","Sydney"):
        a,n,b,m = (79,206,94,206) if c=="Oslo" else (36,221,24,237)
        return math.sqrt(1/a-1/n+1/b-1/m),"binomial" if c=="Oslo" else "rounded-count"
    if c=="RISCK":
        return math.hypot(5.3+12.7,10.7+5.8)/3.92,"arm-width"
    return None,"unavailable"


def assemble(extra=None):
    rows, seen, units, links = [],set(),{},set()

    def add(f,c,role,unit,effect,lo,hi,se,reason):
        require(c.casefold() not in seen and c and c.isascii() and all(x not in c for x in ",|\n\t"),
                f"Repeated or malformed cohort {c}")
        seen.add(c.casefold())
        ratio = unit in ("RR","rate ratio","ratio of means")
        require(units.setdefault(f,unit)==unit and (not ratio or effect>0),f"Scale mismatch {c}")
        if lo is not None or hi is not None:
            require(lo is not None and hi is not None and lo<=effect<=hi and hi>lo and
                    (not ratio or lo>0) and se is None, f"Bad uncertainty {c}")
            se = ((math.log(hi)-math.log(lo)) if ratio else (hi-lo))/3.92
            reason = "contrast-width"
        require(se is None or se>0 and math.isfinite(se),f"Bad SE {c}")
        rows.append([f,c,role,unit,f"{effect:.9f}","NA" if se is None else f"{se:.9f}",reason])

    indexed = {r["cohort"]:r for r in read(DOC/"evidence-inventory.csv")
               if r["fixed_record_role"] in ("training","test")}
    for r in read(DOC/"claim-holdouts.csv"):
        if r["split"]!="rotate":
            continue
        c = r["excluded_cohort"]
        old = indexed[c]
        require(old["evidence_id"]==r["evidence_id"] and old["transfer_family"]==r["family"],
                "Cohort mapping changed")
        links.add(old["source"])
        factor = 1/.0259 if old["unit"]=="mmol/L" and r["unit"]=="mg/dL" else 1
        require(abs(num(old["estimate"])*factor-num(r["observed"]))<1.1e-6,f"Contrast changed {c}")
        lo,hi = [num(old[k])*factor if old[k] else None for k in ("ci_lower","ci_upper")]
        if c=="DIETFITS":
            lo,hi = -.21,1.60
        se,label = legacy_se(c)
        add(r["family"],c,old["fixed_record_role"],r["unit"],num(r["observed"]),lo,hi,se,label)
    require(len(seen)==len(indexed)==27 and len(units)==11,"Unexpected original split")
    new = defaultdict(list)
    checks = {(r["cohort"],r["field"]):r for r in read(DOC/"source-reconciliation.csv")}
    if extra is None:
        extra = [r for s in SOURCES for r in read(DATA/f"reliability-{s}.tsv")]
    for r in extra:
        f,c = r["family"],r["cohort"]
        require(f in units and 1900<=int(r["year"])<=2100 and r["population"] and r["locator"]
                and r["derivation"] and r["source"].startswith("https://") and r["source"] not in links,
                f"Review identity and provenance of {c}")
        links.add(r["source"])
        for field in ("effect","lo","hi","se"):
            if (c,field) in checks:
                check = checks[c,field]
                require(check["status"]=="match" and abs(num(r[field])-num(check["extracted"]))<=1.1e-6,
                        f"Reconciliation required for {c} {field}")
        new[f].append(r)
    for f,group in sorted(new.items()):
        group.sort(key=lambda r:(int(r["year"]),r["cohort"]))
        for r in group:
            role = "newtest" if r is group[-1] else "added"
            lo,hi,se = [num(r[k]) if r[k]!="NA" else None for k in ("lo","hi","se")]
            add(f,r["cohort"],role,units[f],num(r["effect"]),lo,hi,se,
                "derived-se" if se is not None else "unavailable")
    buf = StringIO()
    w = csv.writer(buf,delimiter="\t",lineterminator="\n")
    w.writerow(COLS)
    w.writerows(rows)
    return buf.getvalue()


if __name__=="__main__":
    path = ROOT/"data/build/expanded.tsv"
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(assemble())
    print(path)
    if not ARCHIVE.exists() or ARCHIVE.read_text()!=path.read_text():
        raise SystemExit("Review the candidate and reconcile source changes before admitting it.")
