"""Independent transport and clustered interval checks using the ignored panel."""
import csv
from pathlib import Path
import subprocess
import unittest

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"
BIN = ROOT / ".lake/build/bin/nutriform"
DATA = ROOT / "data/build/feeding/panel.tsv"


def fit(x, y, ids, penalty):
    _, index, n = np.unique(ids, return_inverse=True, return_counts=True)
    wt = 1/n[index]
    wt /= wt.mean()
    lam = penalty*np.eye(x.shape[1])
    lam[0, 0] = 0.
    return np.linalg.solve((x.T*wt)@x+lam, x.T@(wt*y))


def evaluate(df, spec, model):
    d = df
    if spec.first_only:
        d = d[d.period == 1]
    if spec.model == "activity_RQ":
        d = d.dropna(subset=["met", "rq"])
    if spec.model == "appetite":
        d = d.dropna(subset=["hunger", "fullness"])
    if spec.outcome == "period_fat_kg":
        d = d.dropna(subset=["fat"])
    outcome = spec.outcome
    if outcome == "fasting_HOMA":
        d = d.dropna(subset=["insulin", "glucose", "base_insulin", "base_glucose"])
    if outcome == "hsCRP_mg_L":
        d = d.dropna(subset=["base_crp", "crp"])
    if spec.model == "entry_assay" and outcome != "hsCRP_mg_L" or spec.model == "both_assays":
        d = d.dropna(subset=["base_insulin", "base_glucose"])
    if spec.model == "both_assays":
        d = d.dropna(subset=["base_crp"])
    insulin = d.base_insulin*d.base_glucose/405
    start = d.ei11 if outcome == "days12_14_kcal_day" else d.ei
    y = {"period_fat_kg": d.fat, "week2_kcal_day": d.week2,
         "weight_d14_minus_d7_kg": d.w14-d.w7, "Matsuda": d.matsuda,
         "days12_14_kcal_day": d.later, "hsCRP_mg_L": d.crp,
         "fasting_HOMA": d.glucose*d.insulin/405}[outcome].to_numpy()
    idx = d.person.to_numpy()
    source = d.study.eq(spec.train).to_numpy()
    test = np.logical_not(source)
    train_people = np.unique(idx[source])
    held = np.unique(idx[test])
    hist = np.column_stack([np.ones(len(d)), d.period-1.5, (start-2500)/500, d.w7])
    individual = np.c_[hist, (d.age-30)/10, d.male-.5, (d.weight-80)/15,
                       (d.fm-25)/10, (d.ree-1500)/250]
    food = np.c_[individual, (d.sodium-4500)/1000, (d.protein_kcal/d.ei-.15)/.05,
                 (d.cho_kcal/d.ei-.45)/.2]
    def predict(use):
        if model == "simple":
            if outcome in ["week2_kcal_day", "days12_14_kcal_day"]:
                return start.to_numpy()
            if outcome == "fasting_HOMA":
                return insulin.to_numpy()
            if outcome == "hsCRP_mg_L":
                return d.base_crp.to_numpy()
            if outcome == "Matsuda":
                return np.full(len(d), np.mean([y[use & (idx == i)].mean() for i in np.unique(idx[use])]))
            return np.zeros(len(d))
        x = {"history": hist, "person": individual, "composition": food,
             "entry_assay": np.c_[individual, np.log1p(d.base_crp) if outcome == "hsCRP_mg_L" else np.log(insulin)],
             "both_assays": np.c_[individual, np.log(insulin), np.log1p(d.base_crp)],
             "appetite": np.c_[food, (d.hunger-40)/20, (d.fullness-60)/20],
             "activity_RQ": np.c_[food, (d.met-1.5)/.05, (d.rq-.85)/.1]}.get(model, food)
        if model == "intake_to_weight":
            calories = food @ fit(food[use], d.bridge.to_numpy()[use], idx[use], spec.ridge)
            augmented = np.c_[food, (d.bridge-d.ei)/500]
            beta = fit(augmented[use], y[use], idx[use], spec.ridge)
            return np.c_[food, (calories-d.ei)/500] @ beta
        return x @ fit(x[use], y[use], idx[use], spec.ridge)

    error = predict(source)[test]-y[test]
    lows, highs = [], []
    for i in train_people:
        estimate = predict(source & (idx != i))
        radius = abs(estimate-y)[source & (idx == i)].max()
        lows.append(estimate[test]-radius)
        highs.append(estimate[test]+radius)
    k = (len(train_people)+1)//10
    lo = np.sort(lows, axis=0)[k-1]
    hi = np.sort(highs, axis=0)[-k]
    miss = np.maximum(0, np.maximum(lo-y[test], y[test]-hi))
    def grouped(z):
        return np.array([z[idx[test] == i].mean() for i in held])
    return dict(loss=grouped(abs(error)), bias=grouped(error).mean(),
                covered=(grouped(miss) == 0).sum(), width=grouped(hi-lo).mean(),
                interval_score=grouped(hi-lo+10*miss).mean(), n=len(held), periods=int(test.sum()))


class FeedingPanelTests(unittest.TestCase):
    @unittest.skipUnless(DATA.exists(), "Prepare pinned public trial inputs first")
    def test_paired_cross_study(self):
        data = pd.read_table(DATA)
        self.assertEqual(len(data), 72)
        self.assertEqual(data.groupby(["study","person"]).size().tolist(), [2]*36)
        self.assertEqual(data.groupby("study").fat.count().to_dict(), {"UPF":39, "LCLF":32})
        out = pd.read_csv(DOC/"feeding-panel.csv")
        self.assertEqual(len(out), 82)
        for s in out.itertuples():
            self.assertNotEqual(s.train, s.test)
            a, b = [evaluate(data, s, label) for label in [s.reference, s.model]]
            self.assertEqual((b["n"], b["periods"]), (s.n_test, s.periods_test))
            for prefix, res in [("base_", a), ("", b)]:
                for key in ["covered", "width", "interval_score"]:
                    self.assertAlmostEqual(getattr(s, prefix+key), res[key], delta=2e-6)
            gains = a["loss"]-b["loss"]
            self.assertAlmostEqual(s.model_mae, b["loss"].mean(), delta=1e-6)
            self.assertAlmostEqual(s.bias, b["bias"], delta=1e-6)
            self.assertAlmostEqual(s.gain, gains.mean(), delta=1e-6)
            self.assertAlmostEqual(s.gain_se, gains.std(ddof=1)/np.sqrt(s.n_test), delta=1e-6)
            self.assertEqual(s.people_better, (gains>0).sum())

    def test_independent_genotype_folds(self):
        df = pd.read_csv(DOC/"feeding-genotype.csv")
        self.assertEqual(df.excluded.nunique(), 8)
        for name in df.excluded:
            train = df[df.excluded != name]
            obs = df[df.excluded == name].iloc[0]
            self.assertAlmostEqual(obs.predicted, np.average(train.observed_kg_per_allele,
                weights=(train.high-train.low)**-2), places=6)

    def test_study_exclusion(self):
        with (DOC/"panel-rows.csv").open() as f:
            rows = list(csv.DictReader(f))
        for key in set(r["module"] for r in rows):
            fit, test = [{r["study"] for r in rows if r["module"] == key and r["split"] == kind}
                         for kind in ["train","test"]]
            self.assertTrue(fit and test and fit.isdisjoint(test))
        exercise = pd.read_csv(DOC/"training-response.csv").query('kind == "transport"')
        self.assertEqual(len(exercise), 12)
        self.assertTrue((exercise.train != exercise.test).all())

    @unittest.skipUnless(BIN.exists(), "Build the CLI before verifying exports")
    def test_release(self):
        outputs = {"csv":"panel-scores", "rows":"panel-rows", "appetite":"panel-appetite",
                   "exercise-csv":"training-response", "genotype":"feeding-genotype"}
        if DATA.exists():
            outputs.update({"feeding":"feeding-panel", "fluid":"feeding-fluid"})
        for key, name in outputs.items():
            value = subprocess.check_output([BIN, "diet", "validate", "longitudinal-panel", key],
                                            text=True, cwd=ROOT)
            self.assertEqual((DOC/(name+".csv")).read_text(), value)

    @unittest.skipUnless(BIN.exists(), "Build the CLI before checking scenarios")
    def test_compartments(self):
        cmd = [BIN,"diet","compartments","7","2400","300","3500","25","2400","300","3500"]
        self.assertIn("Scale 0.0000", subprocess.check_output(cmd,text=True,cwd=ROOT))
        cmd[-2] = "800"
        self.assertEqual(subprocess.run(cmd,cwd=ROOT,capture_output=True).returncode, 2)
