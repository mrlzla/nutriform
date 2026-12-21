"""Reconstruct Figure J grouping, refit every exclusion and vary training labels."""
from itertools import product
import numpy as np
from omega_event_stress import DATA, DOC, ROOT, read, render


def stress():
    rows = read(DATA/"la-randomized-events.tsv")
    y = np.log([float(r["ratio"]) for r in rows])
    se = np.array([np.log(float(r["hi"])/float(r["lo"]))/3.92 for r in rows])
    weights = se**-2
    g = np.array([r["group"] for r in rows])
    equal = 1-np.eye(len(rows))
    group = equal*(g[:,None]==g)
    designs = {}
    for key,mat in (("mean",equal),("precision",equal*weights),("group",group),
                    ("group_precision",group*weights)):
        designs[key] = mat/mat.sum(axis=1,keepdims=True)
    ref = read(DOC/"omega-trials.csv")
    cases = np.array(list(product([0,1],repeat=len(rows))))
    results = (1-2*cases)*y
    fits = {k:results@x.T for k,x in designs.items()}
    for i,(r,t) in enumerate(zip(ref,rows,strict=True)):
        if r["trial"]!=t["trial"] or r["group"]!=t["group"]:
            raise ValueError("Check trial keys")
        for key,mat in (("training",equal),("matched",group)):
            if r[key].split("|")!=[d["trial"] for j,d in enumerate(rows) if mat[i,j]]:
                raise ValueError("Misassigned trial")
        np.testing.assert_allclose([float(r["log_observed"])]+[float(r["log_"+k]) for k in fits],
                                   [y[i]]+[v[0,i] for v in fits.values()],rtol=0,atol=5.1e-7)
    loss = {k:np.abs(v-y).mean(axis=1) for k,v in fits.items()}
    count = cases.sum(axis=1)
    for pct in (0,5,10,15,20):
        p = pct/100
        mass = p**count*(1-p)**(len(rows)-count)
        only = g=="LA"
        other = ~only
        def pooled(which):
            return np.average(results[:,which],axis=1,weights=weights[which])
        inc = 2*(results[:,only]>0).sum(axis=1)>only.sum()
        dec = 2*(results[:,other]<0).sum(axis=1)>other.sum()
        yield dict(pct=pct,mae_null=f"{np.mean(abs(y)):.8f}",
                   **{"mae_"+k:f"{mass@v:.8f}" for k,v in loss.items()},
                   p_group_beats_null=f"{mass@(loss['group']<np.mean(abs(y))):.8f}",
                   p_group_beats_mean=f"{mass@(loss['group']<loss['mean']):.8f}",
                   p_only_higher_majority=f"{mass@inc:.8f}",
                   p_mixed_lower_majority=f"{mass@dec:.8f}",
                   p_both_directions=f"{mass@(inc&dec):.8f}",
                   p_only_larger_log_effect=f"{mass@(pooled(only)>pooled(other)):.8f}")


if __name__=="__main__":
    path = ROOT/"data/build/omega-trial-stress.csv"
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(render(stress()))
    print(path)
