"""Audit published summaries. These checks do not use fitted biological predictions."""
import csv
from fractions import Fraction as Q
from pathlib import Path

import numpy as np
from scipy.stats import t

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT/"docs"
BUILD = ROOT/"data/build"
TABLE = ROOT/"data/curated/studies/edinburgh-table2.tsv"
PANEL = BUILD/"mediation-extra/edinburgh.tsv"


def read(path):
    with path.open(newline="") as src:
        return list(csv.DictReader(src, delimiter="\t" if path.suffix==".tsv" else ","))


def write(rows):
    import io
    out = io.StringIO()
    writer = csv.DictWriter(out, fieldnames=list(rows[0]), lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    return out.getvalue()


def cell(s):
    """Closed rounding interval, including ties on either side."""
    half = Q(1,2*10**len(s.partition(".")[2]))
    return Q(s)-half, Q(s)+half


def disjoint(a,b):
    return max(a[0],b[0]) > min(a[1],b[1])


def changes(r):
    a,b,d,l,h = [cell(r[k]) for k in ("pre","post","change","lo","hi")]
    if l[0]>h[1]:
        raise ValueError("Reversed interval")
    return {
        "change_conflict":int(disjoint(d,(b[0]-a[1],b[1]-a[0]))),
        "estimate_outside_ci":int(disjoint(d,(l[0],h[1]))),
        "symmetric_ci_conflict":int(disjoint(d,((l[0]+h[0])/2,(l[1]+h[1])/2))),
    }


def homa1_min(g,i):
    # For paired observations, E[GI] >= mean(G)mean(I) - (n-1)/n s_G s_I.
    # Take the smaller HOMA1 under conversion factors 6 and 6.945.
    n = int(g["n"])
    if n < 2 or g["n"] != i["n"]:
        raise ValueError("Different denominators")
    gx,ix = cell(g["pre"])[0],cell(i["pre"])[0]
    gs,ins = cell(g["pre_sd"])[1],cell(i["pre_sd"])[1]
    if min(gx,ix,gs,ins)<0:
        raise ValueError("Positive values required")
    return max(Q(0),gx*ix-Q(n-1,n)*gs*ins)/(Q("22.5")*Q("6.945"))


def within():
    rows = read(TABLE)
    lookup = {(r["arm"],r["endpoint"]):r for r in rows}
    if len(lookup)!=len(rows):
        raise ValueError("Duplicate arm and outcome")
    results = []
    for r in rows:
        arm = r["arm"]
        floor, flag = "", ""
        if r["endpoint"]=="reported_index":
            g,i = lookup[arm,"glucose"],lookup[arm,"insulin"]
            if g["n"]!=r["n"]:
                raise ValueError("Index and inputs have different denominators")
            low = homa1_min(g,i)
            floor,flag = f"{float(low):.4f}", int(cell(r["pre"])[1]<low)
        results.append({"arm":arm,"endpoint":r["endpoint"],**changes(r),
                        "baseline_homa1_lower_bound":floor,"baseline_homa1_conflict":flag})
    return results


def pooled():
    """Recheck the existing Lean export using exact intervals at printed precision."""
    arms = read(DOC/"causal-lipids-wang.csv")
    published = read(DOC/"causal-lipids-wang-audit.csv")
    if len({r["endpoint"] for r in arms})!=len(arms):
        raise ValueError("Duplicate endpoint")
    results = []
    for r,p in zip(arms,published,strict=True):
        if (p["endpoint"],p["unit"])!=(r["endpoint"],r["unit"]):
            raise ValueError("Endpoint or unit mismatch")
        if p["pooled_n"]=="NA":
            continue
        n,m = int(r["low_calorie_n"]),int(r["low_carbohydrate_n"])
        if min(n,m)<1 or n+m!=int(p["pooled_n"]):
            raise ValueError("Cannot match arm and pooled denominators")
        for visit in ("baseline","followup"):
            a,b = cell(r["low_calorie_"+visit]),cell(r["low_carbohydrate_"+visit])
            bounds = tuple((n*x+m*y)/(n+m) for x,y in zip(a,b))
            reported = p["published_pooled_"+visit]
            mismatch = disjoint(bounds,cell(reported))
            if p[visit+"_check"]!=("discordant" if mismatch else "compatible"):
                raise ValueError("Lean and interval checks disagree")
            results.append({"endpoint":p["endpoint"],"visit":visit,"n":n+m,
                            "pooled":reported,"arm_lo":f"{float(bounds[0]):.6f}",
                            "arm_hi":f"{float(bounds[1]):.6f}","conflict":int(mismatch)})
    return results


def paired():
    """Separate sensitivity analysis. The article may have used another interval method."""
    arms = {"control":"CON","carb_before_exercise":"CHO-EX","exercise_before_carb":"EX-CHO"}
    participants = read(PANEL)
    results = []
    for r in read(TABLE):
        field = r["endpoint"]
        if field not in ("glucose","insulin","nefa"):
            continue
        scale = 6 if field=="insulin" else 1
        data = np.array([[float(d[field+"_0"]),float(d[field+"_6"])] for d in participants
                         if arms[d["arm"]]==r["arm"]])*scale
        n = len(data)
        if n!=int(r["n"]) or not np.isfinite(data).all():
            raise ValueError("Incomplete paired sample")
        delta = data[:,1]-data[:,0]
        width = t.ppf(.975,n-1)*delta.std(ddof=1)/np.sqrt(n)
        results.append({"arm":r["arm"],"endpoint":field,"n":n,
                        "published_change":r["change"],"published_lo":r["lo"],"published_hi":r["hi"],
                        "paired_change":f"{delta.mean():.5f}","t_lo":f"{delta.mean()-width:.5f}",
                        "t_hi":f"{delta.mean()+width:.5f}"})
    return results


if __name__=="__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--paired",action="store_true",help="also replay the prepared Edinburgh panel")
    args = parser.parse_args()
    BUILD.mkdir(parents=True,exist_ok=True)
    jobs = {"within":within,"pooled":pooled}
    if args.paired:
        jobs["paired"] = paired
    for name, run in jobs.items():
        path = BUILD/f"paper-{name}.csv"
        path.write_text(write(run()))
        print(path)
