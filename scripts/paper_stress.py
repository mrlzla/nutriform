"""Hypothetical reporting errors and their downstream consequences. Never alter source data."""
from itertools import product
from math import isclose

import numpy as np
from scipy.stats import t

from paper_consistency import BUILD, DOC, PANEL, read, write


def simulate_tables(seed=20261220):
    """10,000 synthetic summary rows per scenario, using real paired observations."""
    rng = np.random.default_rng(seed)
    participants = read(PANEL)
    groups = sorted({r["arm"] for r in participants})
    designs = list(product(groups, ["glucose","insulin","nefa"]))
    size = 10000
    choice = rng.integers(len(designs),size=size)
    values = np.empty((size,5))
    for j,(group,field) in enumerate(designs):
        # Work in units of the last printed digit. Insulin is reported in pmol/L.
        factor = 6 if field=="insulin" else 100
        x = np.array([[float(r[field+"_0"]),float(r[field+"_6"])] for r in participants
                      if r["arm"]==group])*factor
        n = len(x)
        pairs = x[rng.integers(n,size=((choice==j).sum(),n))]
        delta = pairs[:,:,1]-pairs[:,:,0]
        d = delta.mean(axis=1)
        w = t.ppf(.975,n-1)*delta.std(axis=1,ddof=1)/np.sqrt(n)
        values[choice==j] = np.column_stack((pairs.mean(axis=1),d,d-w,d+w))
    if not np.isfinite(values).all():
        raise ValueError("Nonfinite participant data")
    order = rng.permutation(size)
    cols = rng.integers(0,5,size=size)
    sign = rng.choice([-1,1],size=size)
    results = []
    for percent in (5,10):
        count = size*percent//100
        idx = order[:count]
        for kind in ("symmetric","asymmetric"):
            base = values.copy()
            if kind=="asymmetric":
                # Benign midpoint violation, with no change to the point estimate.
                # This is a geometry challenge, not a coverage claim.
                base[:,3:] += ((base[:,4]-base[:,3])/8)[:,None]
            printed = np.rint(base).astype(np.int64)
            for error in ("one_digit","ten_digits","whole_row_x10"):
                edited = printed.copy()
                if error=="whole_row_x10":
                    edited[idx] = np.rint(10*base[idx]).astype(np.int64)
                else:
                    edited[idx,cols[idx]] += sign[idx]*(1 if error=="one_digit" else 10)
                if (edited[idx]==printed[idx]).all(axis=1).any():
                    raise ValueError("Unchanged injection")
                core, midpoint = flags(edited)
                for name, flag in [("basic",core),("plus_midpoint",core|midpoint)]:
                    tp = int(flag[idx].sum())
                    fp = int(flag.sum())-tp
                    results.append(dict(interval=kind,percent=percent,alteration=error,screen=name,
                                        rows=size,altered=count,detected=tp,missed=count-tp,
                                        clean_flagged=fp,clean_unflagged=size-count-fp))
    return results


def flags(rows):
    # Same rounding tests as paper_consistency.changes for equally precise columns.
    a,b,d,l,h = rows.T
    core = ((2*abs(b-a-d)>3) | (l>h+1) | (d<l-1) | (d>h+1))
    return core, abs(2*d-l-h)>2


def calibration():
    """Recover the fixed train/test split from the Lean exports, keeping units separate."""
    raw = read(DOC/"claim-holdouts.csv")
    fixed = [r for r in raw if r["split"]=="fixed"]
    train = sorted({k for r in fixed for k in r["training_cohorts"].split(" / ")})
    test = {r["excluded_cohort"] for r in fixed}
    if set(train)&test or (len(train),len(test),len(fixed))!=(13,14,14):
        raise ValueError("Unexpected overlap or split")
    # Rotating rows expose observed training estimates. Never use rotating predictions.
    src = {r["excluded_cohort"]:r for r in raw if r["split"]=="rotate"
           and r["excluded_cohort"] in train}
    masks = np.array(list(product([False,True],repeat=len(train))))
    mismatches = np.zeros(len(masks),int)
    correct = np.zeros(len(masks),int)
    families = {}
    detail = []
    for r in fixed:
        family, unit = r["family"],r["unit"]
        names = r["training_cohorts"].split(" / ")
        null = float(r["null"])
        observed = float(r["observed"])
        total = np.zeros(len(masks))
        for name in names:
            ref = src[name]
            if (ref["family"],ref["unit"],float(ref["null"]))!=(family,unit,null):
                raise ValueError("Incompatible outcome")
            v = float(ref["observed"])
            # Reverse treatment and comparator. Ratios invert, differences change sign.
            flipped = 1/v if null==1 else -v
            total += np.where(masks[:,train.index(name)],flipped,v)
        average = total/len(names)
        cautious = (total+null)/(len(names)+1)
        for key,x in [("average",average),("cautious",cautious)]:
            if not isclose(x[0],float(r[key]),abs_tol=1.1e-6):
                raise ValueError("Baseline forecast differs from Lean")
        direction = np.sign(cautious-null)
        mismatches += direction!=direction[0]
        correct += direction==np.sign(observed-null)
        errors = families.setdefault(family,np.zeros((3,len(masks))))
        errors[0] += abs(observed-null)
        errors[1] += abs(observed-average)
        errors[2] += abs(observed-cautious)
        detail.append(dict(family=family,training=r["training_cohorts"],excluded=r["excluded_cohort"],
                           unit=unit,null=null,forecast=r["cautious"],observed=r["observed"],
                           opposite_direction=int(direction[0]*np.sign(observed-null)<0),
                           single_source=int(len(names)==1)))
    wins = np.array([e[2]<np.minimum(e[0],e[1]) for e in families.values()])
    # Exact expectation over all 8192 source reversal patterns, with independent errors.
    k = masks.sum(axis=1)
    results = []
    for p in (0.,.05,.10):
        weights = p**k*(1-p)**(len(train)-k)
        if not isclose(weights.sum(),1):
            raise ValueError("Invalid scenario weights")
        def expected(x):
            return round(float(weights@x),6)
        results.append(dict(source_error_probability=p,patterns=len(masks),
                            probability_any_reversal=expected(k>0),
                            probability_any_direction_change=expected(mismatches>0),
                            expected_directions_changed_of_14=expected(mismatches),
                            expected_correct_directions_of_14=expected(correct),
                            expected_families_beating_both_of_11=expected(wins.sum(axis=0)),
                            probability_losing_any_original_win=expected((~wins[wins[:,0]]).any(axis=0))))
    return detail,results


if __name__=="__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--paired",action="store_true",help="simulate rows using the Edinburgh panel")
    args = parser.parse_args()
    BUILD.mkdir(parents=True,exist_ok=True)
    data = dict(zip(["transfer","reversals"],calibration()))
    if args.paired:
        data["injections"] = simulate_tables()
    for name,values in data.items():
        path = BUILD/f"paper-{name}.csv"
        path.write_text(write(values))
        print(path)
