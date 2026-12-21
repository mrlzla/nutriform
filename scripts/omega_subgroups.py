"""Descriptive fixed-effect contrasts of historical trial groups, with omission checks."""
from itertools import product
from math import exp, log, sqrt

from omega_event_stress import DATA, ROOT, read, render


def aggregate(trials):
    w = [(3.92/log(float(t["hi"])/float(t["lo"])))**2 for t in trials]
    theta = sum(a*log(float(t["ratio"])) for a,t in zip(w,trials,strict=True))/sum(w)
    return theta,1/sum(w)


def sensitivity():
    trials = read(DATA/"la-randomized-events.tsv")
    scenarios = [("fig-J",[]),("fig-D",["DART","STARS","Oslo"])]
    scenarios += [("omit-"+t["trial"],[t["trial"]]) for t in trials]
    for label,omitted in scenarios:
        rows = [t for t in trials if t["trial"] not in omitted]
        a = [r for r in rows if r["group"]=="LA"]
        b = [r for r in rows if r["group"]!="LA"]
        x,s = aggregate(a)
        y,u = aggregate(b)
        for pct in [0,5,10,15,20]:
            # DART is an unchanged null in the printed Figure J effects.
            p = pct/100
            joint = 0.
            for flips in product([0,1],repeat=len(rows)):
                signs = [(1-2*f)*log(float(t["ratio"])) for t,f in zip(rows,flips)]
                inc = sum(z>0 and t in a for t,z in zip(rows,signs))
                dec = sum(z<0 and t in b for t,z in zip(rows,signs))
                k = sum(flips)
                if 2*inc>len(a) and 2*dec>len(b):
                    joint += p**k*(1-p)**(len(rows)-k)
            yield dict(panel=label,only=len(a),mixed=len(b),pct=pct,
                       only_ratio=f"{exp(x):.6f}",only_lo=f"{exp(x-1.96*sqrt(s)):.6f}",
                       only_hi=f"{exp(x+1.96*sqrt(s)):.6f}",mixed_ratio=f"{exp(y):.6f}",
                       mixed_lo=f"{exp(y-1.96*sqrt(u)):.6f}",mixed_hi=f"{exp(y+1.96*sqrt(u)):.6f}",
                       probability_both_majorities=f"{joint:.8f}")


if __name__=="__main__":
    path = ROOT/"data/build/omega-subgroups.csv"
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(render(sensitivity()))
    print(path)
