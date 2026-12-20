"""Recompute the aggregate release from local public-use panels independently of Lean."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
import unittest

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"
DATA = ROOT / "data/build"
DOC = ROOT / "docs"


def ridge(x, y, w, penalty, logistic=False):
    w = np.asarray(w)/np.mean(w)
    penalty = np.eye(x.shape[1])*penalty
    penalty[0,0] = 0
    b = np.zeros(x.shape[1])
    for _ in range(50):
        p = 1/(1+np.exp(-x @ b)) if logistic else x @ b
        v = w*p*(1-p) if logistic else w
        step = np.linalg.solve((x.T*v) @ x + penalty, x.T @ ((y-p)*w) - penalty @ b)
        b += step
        if abs(step).max() < 1e-10:
            return b
    raise AssertionError("independent fit did not converge")


def meal_pass(train, test):
    # All prior corrections exclude the current and all subsequent responses.
    size = train.groupby(["study","person"]).person.transform("size")
    count = train.groupby("study").person.transform("nunique")
    def design(d):
        return np.c_[np.ones(len(d)), (d.pre-120)/40, d.trend/25, np.log1p(d.carbs/30)]
    beta = ridge(design(train), train.change.to_numpy(), 1/(size*count), 10)
    r = test.copy()
    r["res"] = r.change - design(r) @ beta
    g = r.groupby(["person","session"])
    r["n"] = g.cumcount()
    r["past"] = g.res.cumsum() - r.res
    return r


def person_error(d, k):
    error = d.res if k == "frozen" else d.res-d.past/(d.n+k)
    return error.abs().groupby(d.person).mean()


class ProspectiveTests(unittest.TestCase):
    def test_summary(self):
        d = pd.read_csv(DOC/"meal-history.csv")
        self.assertEqual(len(d), 40)
        frozen = d[d.history == "all_first"]
        self.assertTrue((frozen.frozen_mae == frozen.personal_mae).all())
        self.assertEqual(d[d.history == "all_updated"].meals.sum(), 7939)
        self.assertEqual(len(pd.read_csv(DOC/"long-risk.csv")), 14)

    @unittest.skipUnless((DATA/"sensor-panel/history.tsv").exists(), "Prepare meal histories")
    def test_history(self):
        raw = pd.read_table(DATA/"sensor-panel/history.tsv")
        steps = raw.groupby(["study","person","session"]).minute.diff()
        self.assertGreaterEqual(steps.min(), 120)
        out = pd.read_csv(DOC/"meal-history.csv")
        offsets = pd.read_csv(DOC/"meal-offsets.csv").set_index("test")
        for mode,source in [("all",raw), ("1_to_200g",raw[raw.carbs.between(1,200)])]:
            for test in sorted(source.study.unique()):
                d = source[source.study != test]
                choices = ["frozen",50,15,7,3,1,0]
                scores = []
                for inner in sorted(d.study.unique()):
                    r = meal_pass(d[d.study != inner], d[d.study == inner])
                    scores.append([person_error(r[r.n>0], k).mean() for k in choices])
                k = choices[np.argmin(np.mean(scores,axis=0))]
                r = meal_pass(d, source[source.study == test])
                s = out[(out.test == test) & (out.history == mode+"_updated")].iloc[0]
                self.assertEqual(str(s.prior_meals), str(k))
                r2 = r[r.n>0]
                gains = person_error(r2,"frozen")-person_error(r2,k)
                self.assertAlmostEqual(gains.mean(), s.gain, delta=1e-6)
                self.assertAlmostEqual(gains.sem(), s.gain_se, delta=1e-6)
                self.assertAlmostEqual(person_error(r2,k).mean(),s.personal_mae,delta=1e-6)
                if mode=="all":
                    first = r[r.n<3].groupby("person").res.mean()
                    later = r[r.n>=3]
                    shift = (first.sum()-first)/(len(first)-1)
                    error = (later.res-later.person.map(shift)).abs().groupby(later.person).mean()
                    self.assertAlmostEqual(error.mean(),offsets.loc[test,"other_people_mae"],delta=1e-6)

    @unittest.skipUnless((DATA/"longrisk/cohort.tsv").exists(), "Prepare NHANES")
    def test_mortality(self):
        d = pd.read_table(DATA/"longrisk/cohort.tsv")
        train = (d.year == 1988).to_numpy()
        self.assertEqual((len(d), train.sum(), (d.wt2>0).sum()), (24427,10693,12426))
        age = (d.age-55)/10
        basic = np.c_[np.ones(len(d)),age,age**2,d.male,d.smoker]
        clinical = np.c_[basic,d.diabetes,(d.bmi-27)/5,(d.bp-125)/20,
                         (d.tc-200)/40,(d.hdl-50)/15,d.a1c-5.5]
        def diet(extra):
            e = d.kcal + d["kcal"+extra]
            return np.c_[clinical,(e/2-2000)/1000,(d.saturated+d["saturated"+extra])*180/e,
                         (d.fiber+d["fiber"+extra])*200/e,(d.sodium+d["sodium"+extra])*2/e]
        one,two = diet(""),diet("2")
        scores = pd.read_csv(DOC/"long-risk.csv")
        for months,upper in [(96,2009),(120,2007),(168,2003)]:
            y = ((d.months <= months) & d.cause.isin([1,5])).astype(float).to_numpy()
            models = [ridge(x[train],y[train],d.wt[train],10,True) for x in [basic,clinical,one]]
            preds = [1/(1+np.exp(-x @ b)) for x,b in zip([basic,clinical,one,two],models+[models[-1]])]
            mid = d.year.isin([2003,2005])
            if months <= 120:
                beta = models[1].copy()
                for _ in range(12):
                    p = 1/(1+np.exp(-clinical[mid] @ beta))
                    beta[0] += np.average(y[mid]-p,weights=d.wt[mid])/np.average(p*(1-p),weights=d.wt[mid])
                preds.append(1/(1+np.exp(-clinical @ beta)))
            for row in scores[scores.months == months].itertuples():
                test = d.year.between(2003,upper)
                j,k = {"clinical-vs-basic":(0,1), "diet-vs-clinical":(1,2),
                       "two-vs-one-recall":(2,3), "two-vs-clinical":(1,3),
                       "adjusted-vs-frozen":(1,4)}[row.comparison]
                if k == 4:
                    test &= d.year > 2005
                if k == 3:
                    test &= d.wt2 > 0
                w = d.wt2[test] if k == 3 else d.wt[test]
                self.assertEqual((test.sum(),y[test].sum()),(row.test_n,row.events))
                for index,value in [(j,row.reference_brier1000),(k,row.model_brier1000)]:
                    loss = np.average((preds[index][test]-y[test])**2, weights=w)
                    self.assertAlmostEqual(loss*1000,value,delta=2e-6)

    @unittest.skipUnless((DATA/"incident-diabetes/diabetes.tsv").exists(), "Prepare diabetes files")
    def test_diabetes(self):
        d = pd.read_table(DATA/"incident-diabetes/diabetes.tsv")
        self.assertEqual(len(d),12525)
        d = d[d.age.between(40,44)]
        y = d.diagnosis_year_offset.between(1,7).astype(float).to_numpy()
        x = np.c_[np.ones(len(d)),(d.age-42)/10,d.male,(d.bmi_micro/1e6-25)/5]
        release = (DOC/"incident-diabetes.txt").read_text()
        for cohort in ["NHEFS","NLSY79"]:
            train = d.cohort == cohort
            test = np.logical_not(train)
            b = ridge(x[train], y[train], np.ones(train.sum()),1,True)
            p = 1/(1+np.exp(-x[test] @ b))
            self.assertIn(f"{100*p.mean():.6f} | {1000*np.mean((y[test]-p)**2):.6f}",release)

    @unittest.skipUnless(BIN.exists(), "Build the CLI before verifying exports")
    def test_exports(self):
        inputs = [
            ("longrisk/cohort.tsv", "diet validate long-risk", "long-risk.csv"),
            ("eating/ward.tsv", "eating-behavior", "eating-behavior.txt"),
            ("sensor-panel/history.tsv", "meal-history offsets", "meal-offsets.csv"),
            ("sensor-panel/history.tsv", "meal-history", "meal-history.csv"),
            ("sensor-panel/panel.tsv", "sensor-panel", "sensor-panel.txt"),
            ("incident-diabetes/diabetes.tsv", "incident-diabetes", "incident-diabetes.txt")]
        # The reports only read data. Run the three longest verifications
        # concurrently so exact checks do not serialize the entire suite.
        with ThreadPoolExecutor(max_workers=3) as pool:
            jobs = [(artifact, pool.submit(subprocess.run, [BIN, *command.split()],
                                           cwd=ROOT, text=True, capture_output=True))
                    for file, command, artifact in inputs if (DATA / file).exists()]
            for artifact, job in jobs:
                with self.subTest(artifact=artifact):
                    result = job.result()
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(result.stdout, (DOC / artifact).read_text())
