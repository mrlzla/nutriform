"""Audit missing opposing cohorts and sensitivity to combining different area definitions."""
import csv
from collections import defaultdict
from fractions import Fraction
from io import StringIO
from pathlib import Path

from prepare_expanded import ARCHIVE, DOC, DATA, read, require


def preserve(votes, pct, missing):
    # Positive counts relative to the original majority. Missing results are
    # fixed opposite votes. Only published signs get independently reversed.
    d = 1 if votes.count(1)*2>len(votes) else -1 if votes.count(-1)*2>len(votes) else 0
    if not d:
        return None
    distribution = [1]
    for v in votes:
        a = (100-pct if v==d else pct if v==-d else 0)
        new = [0]*(len(distribution)+1)
        for k,mass in enumerate(distribution):
            new[k] += mass*(100-a)
            new[k+1] += mass*a
        distribution = new
    return Fraction(sum(distribution[(len(votes)+missing)//2+1:]),100**len(votes))


def render():
    groups = defaultdict(list)
    kinds = {"Dunstan":"Positive-only","Dempsey":"Net"}
    for row in read(DATA/"reliability-prevention.tsv"):
        if row["family"]=="walking":
            label = row["derivation"].split()[0]
            require(label in ("Net","Positive-only","Unspecified"),"Unreviewed iAUC definition")
            kinds[row["cohort"]] = label
    for row in read(ARCHIVE):
        z = int(row["unit"] in ("rate ratio","RR","ratio of means"))
        v = float(row["effect"])-z
        vote = int(v>0)-int(v<0)
        groups[row["family"]].append(vote)
        if row["family"]=="walking":
            groups["walking-"+kinds[row["cohort"]]].append(vote)
    refs = {(r["family"],int(r["pct"])):r for r in read(DOC/"expanded-survival.csv")}
    out = StringIO()
    w = csv.writer(out,lineterminator="\n")
    w.writerow(["family","cohorts","pct","retained","one_missing_opposite","two_missing_opposite"])
    for family,votes in groups.items():
        for pct in range(0,21,5):
            prob = [preserve(votes,pct,m) for m in range(3)]
            if not family.startswith("walking-"):
                base = refs.pop((family,pct))["retained"]
                require(base=="NA" if prob[0] is None else abs(float(base)-float(prob[0]))<5.1e-10,
                        f"Different majority probability for {family}")
            w.writerow([family,len(votes),pct,*["NA" if x is None else f"{float(x):.9f}" for x in prob]])
    require(not refs,"Missing directions")
    return out.getvalue()


if __name__=="__main__":
    print(render(),end="")
