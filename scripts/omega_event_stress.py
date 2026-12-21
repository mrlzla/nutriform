"""Independent check of log-risk comparisons and exact, parent-clustered reversal stress."""
from collections import defaultdict
import csv
from io import StringIO
from itertools import product
from pathlib import Path
import math
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT/"docs"
DATA = ROOT/"data/curated/studies"
PANEL = ROOT/"data/build/omega-joint/panel.tsv"
FAMILIES = {"chd_incidence":"la-incidence","chd_death":"la-death",
            "chd_total":"epa-total","chd_fatal":"epa-fatal"}


def read(path):
    with path.open(newline="") as src:
        return list(csv.DictReader(src, delimiter="\t" if path.suffix==".tsv" else ","))


def render(records):
    buf = StringIO()
    rows = list(records)
    writer = csv.DictWriter(buf,fieldnames=list(rows[0]),lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    return buf.getvalue()


def grouped():
    grouped_rows = defaultdict(lambda:defaultdict(list))
    for file in ("la-diet-events","epa-events"):
        for r in read(DATA/f"{file}.tsv"):
            c = r["cohort"]
            if file=="la-diet-events":
                c = c.rsplit("-",1)[0]
            elif c.split()[0] in ("ULSAM","NSHDS","NHS"):
                c = c.split()[0]
            y,l,h = (float(r[k]) for k in ("effect","lo","hi"))
            grouped_rows[FAMILIES[r["endpoint"]]][c].append(
                (math.log(y), math.log(h/l)/3.92 if l>0 else None))
    return grouped_rows


def score():
    reference = {(r["family"],r["excluded"]):r for r in read(DOC/"omega-events.csv")}
    for label,groups in grouped().items():
        names = list(groups)
        n = len(groups)
        y = np.array([np.mean([a for a,_ in g]) for g in groups.values()])
        # A parent with an unbounded interval contributes to the sign and mean
        # but is omitted from the inverse-variance sensitivity.
        w = np.array([0 if any(b is None for _,b in g) else np.mean([b for _,b in g])**-2
                      for g in groups.values()])
        leave = 1-np.eye(n)
        precision = leave*w
        precision /= precision.sum(axis=1,keepdims=True)
        predictions = np.column_stack([y,leave@y/(n-1),leave@y/n,precision@y])
        for i,c in enumerate(names):
            r = reference.pop((label,c))
            expected = [r[k] for k in ("log_observed","log_mean","log_cautious","log_precision")]
            np.testing.assert_allclose(predictions[i],list(map(float,expected)),atol=5.1e-7,rtol=0)
            if set(r["training"].split("|"))!=set(names)-{c} or int(r["strata"])!=len(groups[c]):
                raise ValueError(f"Check holdout {label} {c}")
            if set(r["precision_training"].split("|"))!={v for j,v in enumerate(names) if j!=i and w[j]>0}:
                raise ValueError(f"Check precision sensitivity {label} {c}")

        masks = np.array(list(product((0,1),repeat=n)))
        altered = (1-2*masks)*y
        shifts = masks.sum(axis=1)
        # Diagonal zeros ensure the held-out effect is never in the predictor.
        # All rotations use the same parent mask. Targets remain unaltered.
        guesses = {"mean":altered@leave.T/(n-1),"cautious":altered@leave.T/n,
                   "precision":altered@precision.T}
        losses = {name:np.abs(values-y).mean(axis=1) for name,values in guesses.items()}
        null = np.abs(y).mean()
        below = (altered<0).sum(axis=1)
        above = (altered>0).sum(axis=1)
        for pct in (0,5,10,15,20):
            p = pct/100
            prob = p**shifts*(1-p)**(n-shifts)
            if not np.isclose(prob.sum(),1):
                raise ValueError("Incomplete enumeration")
            less = prob@(2*below>n)
            more = prob@(2*above>n)
            # Directional threshold is separate from predictive performance.
            robust = "lower" if 2*(below[0]-1)>n-1 and less>=.9 else (
                "higher" if 2*(above[0]-1)>n-1 and more>=.9 else "none")
            yield dict(family=label,pct=pct,cohorts=n,rr_below_one=below[0],
                       rr_equal_one=n-below[0]-above[0],rr_above_one=above[0],
                       p_majority_lower=f"{less:.9f}",p_majority_higher=f"{more:.9f}",
                       p_no_majority=f"{max(0.,1-less-more):.9f}",stable=robust,
                       null_mae=f"{null:.8f}",
                       **{name+"_mae":f"{prob@values:.8f}" for name,values in losses.items()},
                       p_cautious_beats_null=f"{prob@(losses['cautious']<null-1e-10):.9f}")
    if reference:
        raise ValueError("Unexpected rows in Lean output")


if __name__=="__main__":
    path = ROOT/"data/build/omega-event-stress.csv"
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(render(score()))
    print(path)
