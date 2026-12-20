"""Numerical cross-checks for the hierarchical forecasts and held-out ledgers."""
from pathlib import Path
import subprocess
import prepare_sensor_panel as sensors
import tempfile
import unittest

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"
FIT = ROOT / "data/curated/studies"
DATA = ROOT / "data/build"
CGM = DATA / "sensor-panel/personal.tsv"
REPEATS = DATA / "repeated/visits.tsv"
INTAKE = DATA / "feeding/personal-intake.tsv"
BIN = ROOT / ".lake/build/bin/nutriform"
STUDIES = list(sensors.STUDIES.values())


def check(x, y, tol=1.2e-6):
    np.testing.assert_allclose(x, y, rtol=0, atol=tol)


def read(name):
    return pd.read_csv(DOC / f"hier-{name}.csv")


def group_means(data, loss):
    return pd.Series(loss, index=data.index).groupby(data.person).mean()


class NumericalChecks(unittest.TestCase):
    def test_inner_search_is_source_only(self):
        scores = read("glucose-parameters")
        self.assertEqual(list(scores.columns[-len(STUDIES):]),STUDIES)
        self.assertEqual(set(scores.test),set(STUDIES) | {"deployment"})
        self.assertEqual({r.__name__ for r in sensors.registered_sources()},set(sensors.STUDIES))
        self.assertEqual(len(scores), 2 * 36 * (len(STUDIES)+1))
        for (excluded, target), rows in scores.groupby(["test", "target"]):
            self.assertEqual(len(rows), 36)
            self.assertEqual(rows.selected.sum(), 1)
            if excluded in STUDIES:
                self.assertTrue(rows[excluded].isna().all())
            columns = [x for x in STUDIES if x != excluded]
            losses = rows[columns]
            self.assertFalse(losses.isna().any().any())
            check(rows.source_mae, losses.mean(axis=1))
            selected = losses[rows.selected].iloc[0]
            check(selected.mean(), losses.mean(axis=1).min())
            check(rows.gap_to_selected, (losses-selected).mean(axis=1))
            check(rows.gap_se, (losses-selected).sem(axis=1))

    def test_matched_intervals(self):
        rows = read("coverage").query("history=='updated'")
        self.assertEqual(len(rows), 24)
        bands = read("bands-results").query("history=='updated' and method=='hierarchical_adaptive'")
        original = pd.read_csv(DOC / "personal-glucose.csv").query(
            "subset=='all' and variant=='selected' and history=='updated'")
        for method, ref, fields in [
                ("previous", original.rename(columns={"test":"study"}), ["personal_coverage","personal_score"]),
                ("adaptive", bands, ["coverage80","mean_interval_score"])]:
            key = ["study", "target"]
            a = rows[rows.method == method].sort_values(key)
            b = ref.sort_values(key)
            self.assertEqual(a[key].values.tolist(), b[key].values.tolist())
            check(a[["coverage80", "interval_score"]], b[fields])
        self.assertTrue((bands.train_people + bands.calibration_people + bands.test_people == 148).all())
        bands = read("bands-results").query("history=='all'")
        self.assertTrue((bands.train_meals + bands.calibration_meals + bands.test_meals == 8092).all())
        self.assertTrue(rows.coverage80.between(0, 1).all())
        self.assertTrue((rows.interval_score >= rows.mean_width).all())

    def test_ward_transfer(self):
        scores = read("intake-scores")
        self.assertTrue((scores.test != scores.train).all())
        self.assertEqual(scores.query("window=='updated'").days.sum(), 971)
        self.assertTrue((scores.interval_score90 >= scores.width90).all())
        for ref in ["running_period", "online_food", "frozen_food"]:
            check(scores[f"{ref}_mae"]-scores.hier_mae, scores[f"gain_vs_{ref}"])
        self.assertTrue((read("intake-parameters").day_sd > 0).all())

    @unittest.skipUnless(CGM.exists(), "Prepare the CGM panel")
    def test_personal_ridge_solutions(self):
        # Directly solve each history's normal equations, independent of
        # Lean's online inverse-matrix updates.
        data = pd.read_table(CGM)
        def design(d):
            return np.c_[np.ones(len(d)), (d.pre-120)/40, d.trend/25, np.log1p(d.carbs/30)]

        for row in read("glucose").query("history=='updated'").itertuples():
            field = "change" if row.target == "mean" else "peak"
            train = data[data.study != row.test]
            d = data[data.study == row.test].reset_index(drop=True)
            sizes = train.groupby(["study","person"]).person.transform("size")
            w = (1/(sizes*train.groupby("study").person.transform("nunique"))).to_numpy()
            w = w / w.mean()
            x = design(train)
            beta = np.linalg.solve((x.T*w)@x + np.diag([0,10,10,10]), (x.T*w)@train[field].to_numpy())
            y = d[field].to_numpy()-design(d)@beta
            angle = d.clock*np.pi/720
            z = np.c_[design(d), np.sin(angle), np.cos(angle), d.activity.fillna(0),
                      (d.sleep.fillna(7)-7)/2, d.bolus.fillna(0)/5]
            z[:,3] -= np.log1p(50/30)
            prior = np.diag([row.intercept_precision]+[row.core_precision]*3+[row.context_precision]*5)
            errors = np.full(len(d), np.nan)
            for idx in d.groupby(["person","session"]).indices.values():
                h = z[idx]
                gram = (h[:,:,None]*h[:,None,:]).cumsum(0)[:-1]+prior
                rhs = (h*y[idx,None]).cumsum(0)[:-1]
                adj = np.linalg.solve(gram, rhs[:,:,None])[:,:,0]
                errors[idx[1:]] = abs(y[idx[1:]] - (adj*h[1:]).sum(axis=1))
            self.assertEqual(np.isfinite(errors).sum(), row.meals)
            check(group_means(d, errors).mean(), row.grouped_mae)

    @unittest.skipUnless(REPEATS.exists(), "Prepare repeated breakfasts")
    def test_response_components_and_jackknife(self):
        df = pd.read_table(REPEATS).sort_values("minute")
        g = df.filter(regex="^g[0-9]+$").to_numpy()
        d = g - g[:, :1]
        df["y"] = (d[:, :-1]+d[:, 1:]).sum(axis=1)/16
        groups = df.groupby(["study", "person", "food"])
        pairs = groups.first().join(groups.nth(1).set_index(["study","person","food"]),
                                     how="inner", rsuffix="_later").reset_index()
        x, y = pairs.g0-100, pairs.y
        u, v = pairs.g0_later-100, pairs.y_later
        m, n, a, b = (x+u)/2, (y+v)/2, u-x, v-y
        moment = pd.DataFrame(np.c_[m,n,m*m,m*n,n*n,a*a,a*b,b*b])
        by_id = moment.groupby([pairs.study,pairs.person]).mean()

        def fit(m):
            slope = m[...,6]/m[...,5]
            noise = (m[...,7]-slope*m[...,6])/2
            center = m[...,1]-slope*m[...,0]
            stable = m[...,4]-2*slope*m[...,3]+slope**2*m[...,2]-center**2-noise/2
            return np.stack([center,slope,stable,noise,stable/(stable+noise)], axis=-1)

        for row in read("repeat-parameters").query("task=='repeat' and target=='mean_rise_mg_dl'").itertuples():
            strata = [v.to_numpy() for s,v in by_id.groupby(level=0) if s != row.test]
            pooled = np.mean([v.mean(0) for v in strata], 0)
            center, slope, stable, noise, weight = fit(pooled)
            check(fit(pooled), [row.center,row.baseline_slope,row.stable_variance_raw,
                                row.noise_variance,row.personal_weight])
            variance = np.zeros(5)
            for values in strata:
                k = len(values)
                leave = fit(pooled + (values.mean(0)-values)/((k-1)*len(strata)))
                variance += leave.var(axis=0)*(k-1)
            check(np.sqrt(variance), [row.center_se,row.baseline_slope_se,row.stable_variance_se,
                                      row.noise_variance_se,row.personal_weight_se])
            err = abs(v - (center + slope*u + weight*(y-center-slope*x)))
            rad = 1.6448536269514722*np.sqrt(noise+stable*(1-weight))
            expected = read("repeats").query("test==@row.test and task=='repeat' and target=='mean_rise_mg_dl'").iloc[0]
            test = pairs[pairs.study == row.test]
            check(group_means(test, err.loc[test.index]).mean(), expected.hier_mae)
            check(group_means(test, err.loc[test.index] <= rad).mean(), expected.hier_coverage)


@unittest.skipUnless(BIN.exists(), "Build nutriform first")
class ReplayTests(unittest.TestCase):
    def cli(self, *args, valid=True):
        p = subprocess.run([BIN, "personal","hierarchy", *args], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(p.returncode == 0, valid, p.stderr)
        return p.stdout

    def test_forecast(self):
        self.assertIn("0.781782", self.cli("repeat","mean","100=25","105"))
        self.assertIn("0.877528", self.cli("repeat","mean","100=25","102=16","105"))
        self.cli("repeat","peak","100=-3","105",valid=False)
        path = ROOT / "examples/synthetic-meals.tsv"
        self.assertIn("22.776220", self.cli("forecast",path))
        with tempfile.TemporaryDirectory() as tmp:
            f = Path(tmp)/"meals.tsv"
            head, first, second, pending = path.read_text().splitlines()
            def meal(i):
                text = pending if i==10 else [first,second][i%2]
                return str(i*150)+"\t"+text.split("\t",1)[1]
            f.write_text("\n".join([head]+[meal(i) for i in range(11)]))
            self.assertEqual(self.cli("forecast",f).count("past errors"), 2)
            f.write_text("\n".join([head,first,first,pending]))
            self.cli("forecast",f,valid=False)

    def verify(self, pairs):
        for command, path in pairs:
            with self.subTest(command=command):
                self.assertEqual(self.cli(command), path.read_text())

    @unittest.skipUnless(CGM.exists(), "Prepare CGM panel")
    def test_cgm(self):
        self.verify([("glucose",DOC/"hier-glucose.csv"), ("glucose-parameters",DOC/"hier-glucose-parameters.csv"),
                     ("bands",DOC/"hier-bands-results.csv"), ("coverage",DOC/"hier-coverage.csv"),
                     ("calibrate",FIT/"hier-bands.tsv")])

    @unittest.skipUnless(REPEATS.exists() and INTAKE.exists(), "Prepare challenges and intake")
    def test_repeats_and_intake(self):
        self.verify([("repeats",DOC/"hier-repeats.csv"), ("repeat-parameters",DOC/"hier-repeat-parameters.csv"),
                     ("repeat-calibrate",FIT/"hier-repeat.tsv"), ("intake",DOC/"hier-intake-scores.csv"),
                     ("intake-parameters",DOC/"hier-intake-parameters.csv")])


if __name__ == "__main__":
    unittest.main()
