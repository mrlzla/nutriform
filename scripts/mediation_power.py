"""Planning sample sizes for the three independent replication candidates.

Each total assumes that the matching Bath estimates are the true effects, with
the same allocation, covariates and residual variance. Those estimates are
imprecise, so a total indicates scale only. Uses only the public screen table.
"""
from pathlib import Path
import numpy as np
import pandas as pd
from scipy.stats import nct, t

ROOT = Path(__file__).resolve().parents[1]
SCREEN = ROOT/"docs/mediation-screen.csv"
PLAN = ROOT/"data/curated/studies/mediation-replication.tsv"
KEY = ["contrast","day_m","day_y","mediator","outcome"]
ALPHA = 0.05/3   # Holm's smallest threshold for three tests, applied to each
TARGET = 0.8     # power of the joint test, both coefficients significant
LIMIT = 100000


def power(t_obs, n_obs, columns, total):
    """Two-sided t-test power when the noncentrality grows with √total."""
    df = total - columns
    ncp = abs(t_obs)*np.sqrt(total/n_obs)
    crit = t.isf(ALPHA/2, df)
    # SciPy's lower noncentral t tail can be NaN. Use the mirrored upper tail.
    p = nct.sf(crit, df, ncp) + nct.sf(crit, df, -ncp)
    if not np.isfinite(p):
        raise ValueError(f"Nonfinite power at df={df}, ncp={ncp}")
    return p


def plan():
    screen = pd.read_csv(SCREEN)
    rows = []
    for c in pd.read_table(PLAN).to_dict("records"):
        match = screen[(screen[KEY] == pd.Series({k: c[k] for k in KEY})).all(axis=1)]
        if len(match) != 1:
            raise ValueError(f"Expected one existing path for {c}")
        r = match.iloc[0]
        k = int(r.n - r.df_a)
        ta, tb = t.isf(r.p_a/2, r.df_a), t.isf(r.p_b/2, r.df_b)
        total = k + 3
        # The two coefficient estimates are asymptotically independent.
        while power(ta, r.n, k, total)*power(tb, r.n, k+1, total) < TARGET:
            total += 1
            if total > LIMIT:
                raise ValueError(f"No feasible size below {LIMIT} for {c}")
        rows.append({"study": r.study, "mediator": c["mediator"], "outcome": c["outcome"],
                     "existing_n": int(r.n), "t_assignment": round(float(ta), 2),
                     "t_mediator": round(float(tb), 2), "total_needed": total})
    return pd.DataFrame(rows)


if __name__ == "__main__":
    print(plan().to_string(index=False))
