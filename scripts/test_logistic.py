"""Verify logistic audit tables, independently refit diabetes models and check transfer scores."""

import csv
from fractions import Fraction
from io import StringIO
import itertools
import math
import re
from pathlib import Path
import subprocess
import unittest

import numpy as np

from mediation_report import unpack


ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT / "docs/logistic-diabetes.csv"
PANEL = ROOT / "data/build/incident-diabetes/diabetes.tsv"
BIN = ROOT / ".lake/build/bin/nutriform"
HEADER = (
    "source", "test", "years", "model", "train_n", "test_n", "events",
    "coefficients", "intercept_bound", "slope_bound", "probability_bound", "auc", "brier",
)
SIZES = {"NHEFS": 978, "NLSY79": 6675}
EVENTS = {
    ("NHEFS", 7): 27, ("NHEFS", 5): 17,
    ("NLSY79", 7): 306, ("NLSY79", 5): 183,
}
COLUMNS = {"constant": 1, "demographics": 3, "bmi": 4, "nonlinearBmi": 5}
ROUNDING = 0.5e-6
FLOAT_TOL = 1e-12


def read_archive():
    with ARCHIVE.open(newline="") as src:
        return list(csv.DictReader(src))


def coefficients(row):
    return np.array([unpack(bits) for bits in row["coefficients"].split("+")])


def probability(logits):
    return np.exp(-np.logaddexp(0, -logits))


def independent_fit(x, y):
    """Newton updates for unit-weight logistic loss with ridge 1 on slopes."""
    penalty = np.eye(x.shape[1])
    penalty[0, 0] = 0
    beta = np.zeros(x.shape[1])
    for _ in range(50):
        p = probability(x @ beta)
        gradient = x.T @ (p - y) + penalty @ beta
        curvature = p * (1 - p)
        hessian = (x.T * curvature) @ x + penalty
        step = np.linalg.solve(hessian, gradient)
        beta -= step
        if np.max(np.abs(step)) <= 1e-13:
            return beta
    raise AssertionError("Independent logistic Newton fit did not converge")


def auc_interval(x, y, beta):
    """Give half credit to identical designs and bound ambiguous floating-point ranks."""
    designs, group = np.unique(x, axis=0, return_inverse=True)
    cases = np.bincount(group[y == 1], minlength=len(designs))
    controls = np.bincount(group[y == 0], minlength=len(designs))
    scores = probability(designs @ beta)
    order = np.argsort(scores)
    sorted_scores = scores[order]
    cumulative = np.r_[0, np.cumsum(controls[order])]
    below = cumulative[np.searchsorted(sorted_scores, scores - FLOAT_TOL, side="left")]
    above = cumulative[np.searchsorted(sorted_scores, scores + FLOAT_TOL, side="right")]
    pairs = cases.sum() * controls.sum()
    return (cases @ (below + controls / 2) / pairs,
            cases @ (above - controls / 2) / pairs)


class LogisticCertificates(unittest.TestCase):
    def check_archive(self, rows):
        expected = set(itertools.product(
            [("NHEFS", "NLSY79"), ("NLSY79", "NHEFS")], (5, 7), COLUMNS,
        ))
        seen = set()
        for row in rows:
            source, test = row["source"], row["test"]
            years, model = int(row["years"]), row["model"]
            key = ((source, test), years, model)
            with self.subTest(key=key):
                self.assertEqual(tuple(row), HEADER)
                self.assertIn(key, expected)
                self.assertNotIn(key, seen)
                seen.add(key)
                self.assertEqual(
                    tuple(int(row[k]) for k in ("train_n", "test_n", "events")),
                    (SIZES[source], SIZES[test], EVENTS[test, years]),
                )
                beta = coefficients(row)
                self.assertEqual(beta.size, COLUMNS[model])
                for name, limit in (("intercept_bound", Fraction(1, 10**8)),
                                    ("slope_bound", Fraction(1, 10**8)),
                                    ("probability_bound", Fraction(1, 10**7))):
                    bound = Fraction(row[name])
                    self.assertLessEqual(0, bound)
                    self.assertLessEqual(bound, limit)
                for name in ("auc", "brier"):
                    self.assertRegex(row[name], r"^(?:0|1)\.\d{6}$")
                    self.assertLessEqual(Fraction(row[name]), 1)
                if model == "constant":
                    n, events = SIZES[source], EVENTS[source, years]
                    log_odds = math.log(events / (n - events))
                    self.assertLessEqual(
                        abs(beta[0] - log_odds),
                        float(Fraction(row["intercept_bound"])) + FLOAT_TOL,
                    )
                    self.assertEqual(Fraction(row["auc"]), Fraction(1, 2))
                    rate = EVENTS[test, years] / SIZES[test]
                    p = probability(beta[0])
                    brier = rate * (1 - p)**2 + (1 - rate) * p**2
                    self.assertAlmostEqual(brier, float(row["brier"]), delta=ROUNDING + FLOAT_TOL)
        self.assertEqual(seen, expected)

    def test_archive(self):
        self.check_archive(read_archive())

    @unittest.skipUnless(PANEL.exists(), "Prepare the incident-diabetes public surveys")
    def test_independent_refits(self):
        self.check_refits(read_archive())

    def check_refits(self, rows):
        raw = np.genfromtxt(PANEL, names=True, delimiter="\t", dtype=None, encoding="utf-8")
        data = raw[(40 <= raw["age"]) & (raw["age"] <= 44)]
        bmi = data["bmi_micro"] / 1e6
        design = np.column_stack((
            np.ones(len(data)), (data["age"] - 42) / 10, data["male"],
            (bmi - 25) / 5, np.maximum((bmi - 30) / 5, 0),
        ))
        for row in rows:
            years = int(row["years"])
            model = row["model"]
            with self.subTest(source=row["source"], test=row["test"], years=years, model=model):
                event = (0 < data["diagnosis_year_offset"]) & (data["diagnosis_year_offset"] <= years)
                x = design[:, :COLUMNS[model]]
                train = data["cohort"] == row["source"]
                test = data["cohort"] == row["test"]
                x_test, y_test = x[test], event[test]
                self.assertEqual(
                    (train.sum(), test.sum(), y_test.sum()),
                    tuple(int(row[k]) for k in ("train_n", "test_n", "events")),
                )
                refit = independent_fit(x[train], event[train])
                beta = coefficients(row)
                error = np.abs(refit - beta)
                for actual, bound in ((error[0], row["intercept_bound"]),
                                      (error[1:].max(initial=0), row["slope_bound"])):
                    self.assertLessEqual(actual, float(Fraction(bound)) + FLOAT_TOL)

                p_refit = probability(x_test @ refit)
                p = probability(x_test @ beta)
                self.assertLessEqual(
                    np.max(np.abs(p_refit - p)),
                    float(Fraction(row["probability_bound"])) + FLOAT_TOL,
                )
                brier = np.mean((y_test - p)**2)
                self.assertAlmostEqual(brier, float(row["brier"]), delta=ROUNDING + FLOAT_TOL)
                low, high = auc_interval(x_test, y_test, beta)
                self.assertGreaterEqual(float(row["auc"]) + ROUNDING, low - FLOAT_TOL)
                self.assertLessEqual(float(row["auc"]) - ROUNDING, high + FLOAT_TOL)

    @unittest.skipUnless(PANEL.exists() and BIN.exists(), "Prepare diabetes panels and build NutriForm")
    def test_live_certificates(self):
        result = subprocess.run([BIN, "logistic-certificates", "diabetes"],
                                cwd=ROOT, text=True, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        rows = list(csv.DictReader(StringIO(result.stdout)))
        self.check_archive(rows)
        self.check_refits(rows)


class ExternalRiskChecks(unittest.TestCase):
    def check_results(self, panel, rows):
        if panel == "vascular":
            with (ROOT / "docs/vascular-risk.csv").open() as file:
                reference = {r["model"]: r for r in csv.DictReader(file) if r["experiment"] == "heart"}
            expected = {("NHANES_2007_10", k) for k in ("basic", "apo", "context", "interactions")}
            sizes = {"basic": 4, "apo": 5, "context": 9, "interactions": 13}
        else:
            report = (ROOT / "docs/artery-participants.txt").read_text()
            expected = set(itertools.product(("CAC_pro", "PLA_pro"), ("lipid", "both", "interaction", "coupled")))
            sizes = {"lipid": 2, "both": 3, "interaction": 4, "coupled": 9}
        self.assertEqual(len(rows), len(expected))
        self.assertEqual({(r["source"], r["model"]) for r in rows}, expected)
        for r in rows:
            model = r["model"]
            with self.subTest(panel=panel, source=r["source"], model=model):
                beta = coefficients(r)
                self.assertEqual(len(beta), sizes[model])
                self.assertTrue(np.isfinite(beta).all())
                for field, den in [("intercept_bound", 10**8), ("slope_bound", 10**8),
                                   ("probability_bound", 10**7)]:
                    self.assertTrue(0 < Fraction(r[field]) <= Fraction(1, den))
                if panel == "vascular":
                    ref = reference[model]
                    self.assertEqual(r["test"], "NHANES_2011_14")
                    self.assertEqual((r["train_n"], r["test_n"], r["events"]),
                                     (ref["n_train"], ref["n_test"], ref["events_test"]))
                    self.assertEqual(r["auc"], ref["auc"])
                    self.assertAlmostEqual(float(r["brier"]), float(ref["brier_x1000"])/1000,
                                           delta=0.501e-6)
                else:
                    block = report.split("Beijing " + r["source"] + ",")[1]
                    match = re.search(rf"^{model} CV .*?external ASCVD C ([\d.]+) \((\d+) pairs\)",
                                      block, re.M)
                    self.assertEqual((r["concordance"], r["pairs"]), match.groups())
                    self.assertEqual(int(r["test_n"]), 1391)

    def test_risk_archives(self):
        for panel in ("vascular", "artery"):
            with (ROOT / f"docs/logistic-{panel}.csv").open() as file:
                self.check_results(panel, list(csv.DictReader(file)))

    def replay(self, panel):
        result = subprocess.run([BIN, "logistic-certificates", panel], cwd=ROOT,
                                text=True, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.check_results(panel, list(csv.DictReader(StringIO(result.stdout))))

    @unittest.skipUnless((ROOT / "data/build/nhanes/vascular.tsv").exists() and BIN.exists(),
                         "Prepare the NHANES panel and build NutriForm")
    def test_vascular(self):
        self.replay("vascular")

    @unittest.skipUnless(all((ROOT / f"data/build/artery/{name}.tsv").exists()
                             for name in ("events", "CAC_pro", "PLA_pro")) and BIN.exists(),
                         "Prepare the artery panels and build NutriForm")
    def test_artery(self):
        self.replay("artery")


if __name__ == "__main__":
    unittest.main()
