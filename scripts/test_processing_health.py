"""Independent checks for processing pathways and survey loss calculations."""
import csv
from collections import defaultdict
from pathlib import Path
from statistics import mean
import subprocess
import unittest

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"
DATA = ROOT / "data/build/oil-context/health.tsv"


def release(name):
    return ROOT / f"docs/upf-health-{name}.csv"


def call(*args, expected=0):
    p = subprocess.run([BIN, "diet", *args], cwd=ROOT, capture_output=True, text=True)
    if p.returncode != expected:
        raise AssertionError(p.stderr)
    return p.stdout


class ProcessingHealthTests(unittest.TestCase):
    def test_external(self):
        with release("scores").open() as f, release("rows").open() as g:
            results, ledger = list(csv.DictReader(f)), list(csv.DictReader(g))
        self.assertEqual(len(results), 22)
        for s in results:
            rows = [r for r in ledger if r["module"] == s["module"]]
            fit = {r["study"] for r in rows if r["split"] == "train"}
            test = defaultdict(list)
            for r in rows:
                if r["split"] == "test":
                    self.assertNotIn(r["study"], fit)
                    test[r["study"]].append(r)
            self.assertTrue(fit)
            self.assertEqual(len(test), int(s["n_groups"]))
            for key in ["baseline", "model"]:
                loss = mean(mean(abs(float(r[key]) - float(r["observed"])) for r in rs)
                            for rs in test.values())
                self.assertAlmostEqual(loss, float(s[key + "_mae"]), delta=0.000002)
        def estimate(key, arm):
            return float(next(r["model"] for r in ledger if r["module"] == key and r["arm"] == arm))
        self.assertAlmostEqual(estimate("ApoB by weight", "Nordic"),
                               -3*(11.9*2 + 10.1*5)/(11.9**2 + 10.1**2), places=6)
        self.assertAlmostEqual(estimate("UPF Matsuda check", "UPF minus unprocessed"),
                               -(9.8*4+9.3*.9)/(9.8**2+9.3**2)*180/78.2, places=6)

        self.assertAlmostEqual(estimate("UPDATE CRP from Hall intake", "UPF minus minimally processed"),
                               7.2*(11.9*1.11 + 10.1*1.27)/(11.9**2 + 10.1**2), places=6)

    @unittest.skipUnless(BIN.exists(), "Build nutriform for CLI tests")
    def test_scenarios(self):
        for args, name in [("csv", "scores"), ("rows", "rows")]:
            self.assertEqual(call("validate", "upf-health", args), release(name).read_text())
        self.assertIn("net including snack 150.0000",
                      call("upf", "pathway", "7", "50", "1", "1", "same", "solid", "200", "15"))
        for bad in ["0 800 1 1 same", "10 800 1 1 same drink 125 130", "10 800 1 1 unknown"]:
            call("upf", "pathway", *bad.split(), expected=2)

    @unittest.skipUnless(DATA.exists(), "Prepare the fasting cohort for participant-level checks")
    def test_panel(self):
        d = pd.read_table(DATA)
        self.assertFalse(d.isna().any().any())
        self.assertTrue((d.diabetes == 0).all())
        self.assertEqual(set(d.year), {2005, 2007, 2009})
        y = ((d.cause == 1) & (d.months <= 96)).astype(float).values
        train = (d.year < 2009).values
        w = d.weight.values
        x = np.column_stack([np.ones(len(d)), (d.age-60)/10, d.male, d.current,
                             d.former, d.prior, d.education-3, d.income-2,
                             d.income_missing, (d.kcal-2000)/1000])
        f = np.column_stack([10*d.upf/d.kcal, 10*d.unclassified/d.kcal, d.kcal/d.grams,
                             200*d.fiber/d.kcal, 180*d.sat/d.kcal, 10*d.drinks/d.kcal,
                             10*d.meat/d.kcal])
        h = d.insulin*d.glucose/405
        c = np.column_stack([x, (d.bmi-27)/5, (d.waist-95)/10, (d.sbp-125)/20, d.a1c-5.5])
        labs = np.column_stack([(d.apo-100)/25, np.log(h), np.log1p(d.crp_mg_l)])
        designs = {"core": x, "core+food": np.c_[x, f], "coded": np.c_[x, f[:, :2]],
                   "composition": np.c_[x, f[:, 2:]], "clinical": c, "clinical+blood": np.c_[c, labs],
                   "clinical+food": np.c_[c, f], "all": np.c_[c, labs, f],
                   "all-except-coding": np.c_[c, labs, f[:, 2:]],
                   "all-except-composition": np.c_[c, labs, f[:, :2]]}
        for i, key in enumerate(["ApoB", "HOMA", "CRP"]):
            designs["all-except-"+key] = np.c_[c, np.delete(labs, i, 1), f]
        outcomes = dict(BMI=d.bmi.values, waist_cm=d.waist.values, ApoB_mg_dL=d.apo.values,
                        CRP_mg_L=d.crp_mg_l.values, HOMA_IR=h.values, heart_96m=y)
        for r in pd.read_csv(release("cohort")).itertuples():
            self.assertEqual((r.n_train, r.n_test), (train.sum(), (~train).sum()))
            binary = r.endpoint == "heart_96m"
            if binary:
                self.assertEqual((r.events_train, r.events_test), (y[train].sum(), y[~train].sum()))
            actual = outcomes[r.endpoint]
            for label, expected in [(r.reference, r.baseline_loss), (r.model, r.model_loss)]:
                z = designs[label][train]
                a = w[train]/w[train].mean()
                penalty = np.eye(z.shape[1])*r.ridge
                penalty[0, 0] = 0
                b = np.zeros(z.shape[1])
                for _ in range(50):
                    fitted = 1/(1+np.exp(-z@b)) if binary else z@b
                    v = a*fitted*(1-fitted) if binary else a
                    diff = np.linalg.solve((z.T*v)@z+penalty,
                                           z.T@(a*(actual[train]-fitted))-penalty@b)
                    b += diff
                    if np.max(abs(diff)) < 1e-10:
                        break
                pred = designs[label][~train]@b
                if binary:
                    pred = 1/(1+np.exp(-pred))
                err = abs(pred-actual[~train])
                loss = 1000*err**2 if binary else err
                self.assertAlmostEqual(np.average(loss, weights=w[~train]), expected, delta=1e-6)
        if BIN.exists():
            self.assertEqual(call("validate", "upf-health", "cohort"), release("cohort").read_text())
