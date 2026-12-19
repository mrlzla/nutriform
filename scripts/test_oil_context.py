"""Audit national trends and survey-weighted estimates independently of Lean."""
from pathlib import Path
import csv
import subprocess
import unittest

try:
    import numpy as np
    import pandas as pd
    from scipy.special import expit
    from scipy.optimize import minimize
except ImportError:
    np = None

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"
BIN = ROOT / ".lake/build/bin/nutriform"
DATA = ROOT / "data/build/oil-context"


def cli(*args):
    return subprocess.check_output([BIN,"diet","validate","oil-context",*args],text=True,cwd=ROOT)


def matrices(d, model):
    age = (d.age-60)/10
    x = [np.ones(len(d)),age,age**2,d.male,d.education-3,d.income-2,d.income_missing,
         d.current,d.former,(d.bmi-27)/5,d.diabetes,d.prior,(d.kcal-2000)/1000]
    scale = 2000/d.kcal
    if model != "base":
        x.append(d.oil*scale/10)
    if model in ["joint","full","source"]:
        x += [10*d.upf/d.kcal,10*d.unclassified/d.kcal]
    if model in ["full","source"]:
        x += [d.sat*180/d.kcal,d.fiber*scale/10,d.sodium*scale/1000,d.sugar*scale/50,
              10*d.drinks/d.kcal,10*d.meat/d.kcal]
    if model == "source":
        x.append(d.labeled_oil*scale/10)
    y = (d.cause.eq(1)&d.months.le(96)).to_numpy().astype(float)
    return np.column_stack(x),y,d.weight.to_numpy()/d.weight.mean()


def estimate(x,y,w,ridge):
    penalty = np.full(x.shape[1],ridge,dtype=float)
    penalty[0] = 0
    def objective(b):
        z = x@b
        return (w@(np.logaddexp(0,z)-y*z)+penalty@(b*b)/2,
                x.T@(w*(expit(z)-y))+b*penalty)
    opt = minimize(objective,np.zeros(len(penalty)),method="BFGS",jac=True,tol=1e-10)
    if np.max(np.abs(opt.jac))>1.e-3:
        raise AssertionError("Independent fit failed to converge")
    return opt.x


class OilContextTests(unittest.TestCase):
    @unittest.skipUnless(BIN.exists(),"Build NutriForm first")
    def test_decades(self):
        with (ROOT/"data/curated/studies/us-heart-disease.csv").open() as f:
            records = {int(r["year"]):float(r["age_adjusted_deaths_per_100000"])
                       for r in csv.DictReader(f)}
        self.assertEqual(len(records),91)
        self.assertEqual(max(records,key=records.get),1950)
        lines = cli("history").splitlines()
        for line in lines[1:10]:
            period,_,rate = line.split(" | ")
            y = int(period[:4])
            ys = range(y,1920 if y==1909 else y+10)
            self.assertAlmostEqual(float(rate),sum(records[k] for k in ys)/len(ys))
        self.assertIn("243.1",cli("trials"))

    @unittest.skipUnless(BIN.exists() and (DATA/"two.tsv").exists(),"Prepare both recall panels")
    def test_exports(self):
        for opt,suffix in [((),"one"), (("two",),"two"), (("matched",),"matched")]:
            for mode in ("sample","predictions","odds"):
                extension = "txt" if mode=="sample" else "csv"
                expected = DOC/f"oil-{mode}-{suffix}.{extension}"
                self.assertEqual(cli(mode,*opt),expected.read_text())

    @unittest.skipUnless(np is not None and (DATA/"two.tsv").exists(),"Requires public data and SciPy")
    def test_weighted_refits_and_clusters(self):
        for file,suffix in [("cohort","one"),("matched","matched"),("two","two")]:
            d = pd.read_table(DATA/(file+".tsv"))
            if suffix=="matched":
                cols = ["year","stratum","psu","weight","months","cause","age","male"]
                other = pd.read_table(DATA/"two.tsv")
                pd.testing.assert_frame_equal(d[cols].sort_values(cols,ignore_index=True),
                                              other[cols].sort_values(cols,ignore_index=True))
            odds = pd.read_csv(DOC/f"oil-odds-{suffix}.csv")
            forecasts = pd.read_csv(DOC/f"oil-predictions-{suffix}.csv")
            for model in ["oil","joint","full","source"]:
                x,y,w = matrices(d,model)
                beta = estimate(x,y,w,1e-6)
                prob = expit(x@beta)
                penalty = np.diag([0]+[1e-6]*(len(beta)-1))
                info = (x.T*(prob*(1-prob)*w))@x + penalty
                influence = (x*(y-prob)[:,None]-penalty@beta/len(d))*w[:,None] @ np.linalg.inv(info)
                u = pd.DataFrame(influence).groupby([d.year,d.stratum,d.psu]).sum()
                v = u.groupby(level=[0,1]).var().mul(u.groupby(level=[0,1]).size(),axis=0).sum()
                reported = odds[(odds["sample"]=="pooledHeart")&(odds.model==model)]
                np.testing.assert_allclose(beta[13:],reported.log_odds,atol=2e-6)
                np.testing.assert_allclose(np.sqrt(v.to_numpy()[13:]),reported.se,atol=2e-6)
                fit = d[d.year<2009]
                test = d[d.year==2009]
                b = estimate(*matrices(fit,model),ridge=1.0)
                x,y,w = matrices(test,model)
                pred = expit(x@b)
                ref = forecasts[(forecasts.endpoint=="heart")&(forecasts.model==model)].iloc[0]
                self.assertLess(abs(1000*np.average((y-pred)**2,weights=w)-ref.brier_x1000),2e-6)
                self.assertLess(abs(100*np.average(pred,weights=w)-ref.predicted_pct),2e-6)
