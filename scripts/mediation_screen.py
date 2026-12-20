"""Independent SciPy replication of `nutriform ir mediation screen`, the
retrospective multiplicity audit. No outcome or path selection by p-value."""
from pathlib import Path
import numpy as np
import pandas as pd
from scipy.stats import false_discovery_control, t

from prepare_mediation import KEY, OUT, schedule, validate_paths

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT / "docs/mediation-screen.csv"
FAMILY_SIZE = 94


def component(x, y, j):
    """OLS partial t test and HC3 t sensitivity for the same coefficient."""
    n, k = x.shape
    if n <= k or np.linalg.matrix_rank(x) != k:
        raise ValueError("Non-estimable component")
    q, r = np.linalg.qr(x, mode="reduced")
    projection = np.linalg.solve(r, q.T)
    beta = projection @ y
    residual = y - x @ beta
    leverage = (q*q).sum(axis=1)
    if np.any(leverage >= 1-1e-12):
        raise ValueError("Cannot compute deleted residual")
    se = np.linalg.norm(projection[j]) * np.linalg.norm(residual) / np.sqrt(n-k)
    hc3 = np.linalg.norm(projection[j] * residual / (1-leverage))
    if not (se > 0 and hc3 > 0):
        raise ValueError("Undefined coefficient standard error")
    p, robust = 2*t.sf(abs(beta[j])/np.array([se,hc3]), n-k)
    return beta[j], p, robust, n-k


def design(d, transform):
    # Reconstruct the frozen model on the identical path-specific complete cases.
    y0, y1 = d.y0, d.y1
    if d.outcome.iloc[0] == "homa":
        y0, y1 = y0*d.insulin0/405, y1*d.insulin1/405
    x = [np.ones(len(d)), d.assigned, np.log(d.weight0/80), np.log(y0)]
    with np.errstate(divide="ignore", invalid="ignore"):
        if transform == "level":
            m = d.m1
        elif transform == "log_level":
            m = np.log(d.m1)
        elif transform in ("change", "weight_change"):
            m = d.m1-d.m0
        elif transform == "log_ratio":
            m = np.log(d.m1/d.m0)
        else:
            raise ValueError(f"Unknown transform {transform}")
        if transform in ("change", "log_ratio"):
            x.append(np.log(d.m0))
        data = np.column_stack([*x, m, np.log(y1/y0)])
    data = data[np.isfinite(data).all(axis=1)]
    return data[:, :-2], data[:, -2], data[:, -1]


def adjust(p):
    p = np.asarray(p, dtype=float)
    if p.shape != (FAMILY_SIZE,) or not np.isfinite(p).all() or ((p<0) | (p>1)).any():
        raise ValueError("Expected 94 finite p-values in [0,1]")
    return {method: false_discovery_control(p, method=method) for method in ("by","bh")}


def screen(panel):
    validate_paths(panel)
    plan = schedule()
    reference = pd.read_csv(ROOT / "docs/mediation-sequential.csv").set_index(KEY)
    if (not reference.index.is_unique or len(plan) != FAMILY_SIZE or len(reference) != FAMILY_SIZE or
            panel.duplicated(KEY+["person"]).any()):
        raise ValueError("Family or participant roster changed")
    groups = panel.groupby(KEY)
    output = []
    for path in plan.to_dict("records"):
        key = tuple(path[k] for k in KEY)
        d = groups.get_group(key)
        ref = reference.loc[key]
        x, m, y = design(d, path["transform"])
        n = len(y)
        if (x[:,1].sum(), n-x[:,1].sum()) != (ref.used_active, ref.used_reference):
            raise ValueError(f"Complete-case mismatch at {key}")
        a, pa, ra, dfa = component(x, m, 1)
        b, pb, rb, dfb = component(np.column_stack([x,m]), y, -1)
        if not np.allclose([a,b,a*b], [ref.a,ref.b,ref.indirect], rtol=0, atol=5.1e-7):
            raise ValueError(f"Disagreement with Lean estimates at {key}")
        active, control = m[x[:,1] == 1], m[x[:,1] == 0]
        disjoint = max(active.min(), control.min()) > min(active.max(), control.max())
        if disjoint != (ref.overlap == 0) or abs(abs(ref.rho_zero)-0.30) < 1e-6:
            raise ValueError(f"Check precision of support or tipping flag at {key}")
        output.append({**dict(zip(KEY,key)), "n":n, "roster":len(d),
                       "no_overlap":int(disjoint),
                       "tips_below_030":int(abs(ref.rho_zero) < 0.30),
                       "timing_flag":int(path["study"]=="Bath" and path["mediator"].startswith("cgm_")),
                       "df_a":dfa,"df_b":dfb,"p_a":pa,"p_b":pb,"p_joint":max(pa,pb),
                       "hc3_p_a":ra,"hc3_p_b":rb,"hc3_p_joint":max(ra,rb)})
    results = pd.DataFrame(output)
    for prefix in ("","hc3_"):
        for method, adjusted in adjust(results[prefix+"p_joint"]).items():
            results[prefix+method+"_adjusted"] = adjusted
    return results


if __name__ == "__main__":
    result = screen(pd.read_table(OUT/"panel.tsv"))
    result.to_csv(ROOT/"data/build/mediation-screen.csv", index=False, float_format="%.12g")
    for col in ("p_joint","by_adjusted","bh_adjusted","hc3_p_joint","hc3_by_adjusted","hc3_bh_adjusted"):
        print(col, "at 0.05", int((result[col] <= .05).sum()), "minimum", result[col].min())
