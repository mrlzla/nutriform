"""Independent checks for personal forecasts and research-only local replay."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
import unittest

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"
BIN = ROOT / ".lake/build/bin/nutriform"
DATA = ROOT / "data/build"
FITS = ROOT / "data/curated/studies"


def cli(*args, expected=0):
    proc = subprocess.run([BIN, "personal", *args], cwd=ROOT, capture_output=True, text=True)
    if proc.returncode != expected:
        raise AssertionError((args, proc.returncode, proc.stderr))
    return proc.stdout


def matrix(d):
    return np.c_[np.ones(len(d)), (d.pre-120)/40, d.trend/25, np.log1p(d.carbs/30)]


def fit(d, y):
    x = matrix(d)
    w = 1/(d.groupby(["study","person"]).person.transform("size") *
           d.groupby("study").person.transform("nunique"))
    w = w.to_numpy()/w.mean()
    return np.linalg.solve((x.T*w)@x + np.diag([0,10,10,10]), (x.T*w)@d[y].to_numpy())


def predictions(d, population, y, rule):
    forecast = matrix(d)@population
    res = d[y].to_numpy()-forecast
    z = matrix(d)
    z[:,3] -= np.log1p(50/30)
    if rule.context:
        angle = d.clock*np.pi/720
        z = np.c_[z, np.sin(angle), np.cos(angle), d.activity.fillna(0),
                  (d.sleep.fillna(7)-7)/2, d.bolus.fillna(0)/5]
    prior = float(rule.prior)
    penalty = np.diag([max(1.,prior)]+[rule.penalty]*(z.shape[1]-1))
    correction, offset, past = [np.zeros(len(d)) for _ in range(3)]
    elapsed = d.minute.to_numpy()
    keys = d.groupby(["person","session"])
    for idx in keys.indices.values():
        np.testing.assert_array_less(119, np.diff(elapsed[idx]))
        # Solve the regularized normal equations directly at each prefix.
        # With drift, independently propagate the inverse information matrix.
        x = z[idx]
        r = res[idx]
        offset[idx] = (r.cumsum()-r)/(np.arange(len(idx))+prior)
        if not rule.decay:
            xx = (x[:,:,None]*x[:,None,:])
            xy = x*r[:,None]
            a = xx.cumsum(axis=0)-xx+penalty
            b = xy.cumsum(axis=0)-xy
            beta = np.linalg.solve(a,b[:,:,None])[:,:,0]
            correction[idx] = (x*beta).sum(axis=1)
        else:
            gram, rhs = penalty.copy(), np.zeros(z.shape[1])
            for i,j in enumerate(idx):
                if i:
                    rho = .5**((elapsed[j]-elapsed[idx[i-1]])/10080)
                    mu = rho*np.linalg.solve(gram,rhs)
                    gram = np.linalg.inv(rho**2*np.linalg.inv(gram)+(1-rho**2)*np.linalg.inv(penalty))
                    rhs = gram@mu
                correction[j] = z[j]@np.linalg.solve(gram,rhs)
                gram += np.outer(z[j],z[j])
                rhs += z[j]*res[j]
        err = abs(correction[idx]-r)
        past[idx] = err.cumsum()-err
    return pd.DataFrame(dict(person=d.person, n=keys.cumcount(), old=abs(offset-res),
                             err=abs(correction-res), bias=correction-res, past=past))


class PersonalTests(unittest.TestCase):
    def test_matched_comparators(self):
        new = pd.read_csv(DOC/"personal-glucose.csv")
        old = pd.read_csv(DOC/"meal-history.csv")
        self.assertEqual(len(new),72)
        for r in new.query("target == 'mean' and variant == 'selected'").itertuples():
            ref = old[(old.test==r.test) & (old.history==r.subset+"_"+r.history)].iloc[0]
            self.assertEqual((r.people,r.meals,r.offset_mae,r.frozen_mae),
                             (ref.people,ref.meals,ref.personal_mae,ref.frozen_mae))
        trajectory = pd.read_csv(DOC/"personal-trajectory.csv")
        weight = pd.read_csv(DOC/"personal-mass.csv")
        for r in trajectory.itertuples():
            task = "day7_to_day14" if r.horizon == "day7_to_14" else r.horizon
            ref = weight[(weight.test==r.test)&(weight.task==task)&(weight.reference=="persistence")].iloc[0]
            self.assertEqual((r.period_mae,r.persistence_mae,r.forecasts),
                             (ref.personalized_mae_kg,ref.reference_mae_kg,ref.forecasts))
        for mode in ["mass","markers","intake","trajectory"]:
            df = pd.read_csv(DOC/f"personal-{mode}.csv")
            self.assertTrue((df.train != df.test).all())

    @unittest.skipUnless((DATA/"sensor-panel/personal.tsv").exists(),"Prepare public CGM timelines")
    def test_prefix_fits(self):
        data = pd.read_table(DATA/"sensor-panel/personal.tsv")
        scores = pd.read_csv(DOC/"personal-glucose.csv")
        self.assertEqual(len(data),8092)
        for (excluded,target,subset,variant),spec in scores.groupby(["test","target","subset","variant"]):
            d = data if subset=="all" else data[data.carbs.between(1,200)]
            y = "change" if target=="mean" else "peak"
            train = d[d.study != excluded]
            test = d[d.study == excluded]
            beta = fit(train,y)
            rule = spec[spec.history=="updated"].iloc[0]
            out = predictions(test,beta,y,rule)
            if variant=="selected":
                errors, weights = [], []
                for inner in train.study.unique():
                    b = fit(train[train.study != inner],y)
                    a = predictions(train[train.study==inner],b,y,rule).query("n>0")
                    errors.extend(a.err)
                    weights.extend(1/(a.person.nunique()*a.groupby("person").n.transform("size")))
                source_mae = np.average(errors,weights=weights)
                order = np.argsort(errors)
                cdf = np.array(weights)[order].cumsum()/sum(weights)
                radius = np.array(errors)[order][np.searchsorted(cdf,.8)]
                self.assertAlmostEqual(radius, rule.radius80,delta=1e-6)
                out["width"] = radius*(10*source_mae+out.past)/((10+out.n)*source_mae)
                out["hit"] = out.err <= out.width
                out["penalty"] = 2*out.width+10*np.maximum(0,out.err-out.width)
            for s in spec.itertuples():
                intervals = dict(first=(0,0), updated=(1,np.inf), one_to_three=(1,3),
                                 four_to_nine=(4,9),ten_plus=(10,np.inf))
                a = out[out.n.between(*intervals[s.history])].groupby("person").mean()
                for actual, expected in [(a.err.mean(),s.personal_mae), (a.old.mean(),s.offset_mae),
                                         ((a.old-a.err).sem(),s.gain_se), (a.bias.mean(),s.bias)]:
                    self.assertAlmostEqual(actual, expected, delta=1e-6)
                if pd.notna(s.personal_score):
                    self.assertAlmostEqual(a.hit.mean(),s.personal_coverage,delta=1e-6)
                    self.assertAlmostEqual(a.penalty.mean(),s.personal_score,delta=2e-6)

    @unittest.skipUnless(BIN.exists(), "Build nutriform before running CLI tests")
    def test_local_replay(self):
        example = ROOT/"examples/synthetic-meals.tsv"
        result = cli("forecast",example)
        self.assertIn("23.777897",result)
        self.assertIn("51.773812",result)
        self.assertIn("Previous diet mean",cli("daily","1550","23",ROOT/"examples/synthetic-days.tsv"))
        with TemporaryDirectory() as folder:
            f = Path(folder)/"record.tsv"
            f.write_text(example.read_text().replace("270\t100","119\t100"))
            cli("forecast",f,expected=2)
            f.write_text(example.read_text().replace("18\t36","42\t36"))
            cli("forecast",f,expected=2)
            f.write_text(example.read_text().replace("NA\tNA\n","21\t35\n"))
            cli("forecast",f,expected=2)

    @unittest.skipUnless(BIN.exists(), "Build nutriform to check releases")
    def test_releases(self):
        sources = {"glucose":"sensor-panel/personal.tsv","markers":"feeding/panel.tsv",
                   "intake":"feeding/personal-intake.tsv","mass":"feeding/personal_mass.tsv"}
        for mode,source in sources.items():
            if (DATA/source).exists():
                self.assertEqual(cli(mode),(DOC/f"personal-{mode}.csv").read_text())
        if (DATA/sources["intake"]).exists() and (DATA/sources["mass"]).exists():
            self.assertEqual(cli("trajectory"),(DOC/"personal-trajectory.csv").read_text())
            self.assertEqual(cli("daily-fit"),(FITS/"personal-days.tsv").read_text())
        if (DATA/sources["glucose"]).exists():
            self.assertEqual(cli("calibrate"),(FITS/"personal-glucose.tsv").read_text())
