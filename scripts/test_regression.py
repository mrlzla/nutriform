"""Check sequential mediation regression certificates against published and live fits."""

import csv
from collections import defaultdict
from decimal import Decimal
from fractions import Fraction
from math import ceil, log
from io import StringIO
import os
import subprocess
import unittest

import numpy as np
import pandas as pd

from mediation_report import unpack
from prepare_mediation import KEY, schedule, validate_paths
from test_mediation import BIN, DATA, DOC, PANEL, ROOT, arrays, models, prepare

CERTIFICATES = DOC / "regression-certificates.csv"
CERTIFICATE_FIELDS = KEY + [
    "model", "rows", "columns", "coefficient", "fitted_bits", "error_1e18",
]
MODEL_COLUMNS = {"mediator": 0, "reduced": 0, "outcome": 1}
MAX_ERROR_UNITS = 10**10  # 10^-8 in units of 10^-18
FIT_TOLERANCE = 1e-8


def path_key(row):
    return tuple(row[field] for field in KEY)


def exact_ols(design, response):
    """Solve the normal equations directly over fractions, without inverting."""
    columns = list(zip(*design, strict=True))
    equations = [[sum(a*b for a,b in zip(col, other, strict=True))
                  for other in [*columns, response]] for col in columns]
    for j in range(len(columns)):
        pivot = next(i for i in range(j, len(columns)) if equations[i][j])
        equations[j], equations[pivot] = equations[pivot], equations[j]
        equations[j] = [v / equations[j][j] for v in equations[j]]
        for i in range(len(columns)):
            if i != j:
                equations[i] = [v - equations[i][j]*u
                                for v,u in zip(equations[i], equations[j], strict=True)]
    return [eq[-1] for eq in equations]


def exact_fits():
    """Recreate Lean's scalar operations with this host's binary64 log.

    Run against live output only. A different host's math library may
    round the log differently even for identical source data.
    """
    def scalar(text):
        if text == "NA":
            return None
        r = Fraction(text)
        return float(r.numerator) / float(r.denominator)

    plans = {tuple(str(getattr(p,k)) for k in KEY): p.transform for p in schedule().itertuples()}
    samples = defaultdict(list)
    with PANEL.open(newline="") as src:
        for row in csv.DictReader(src, delimiter="\t"):
            key = path_key(row)
            transform = plans[key]
            w,m0,m,y0,y,i0,i = (scalar(row[k]) for k in
                                 ("weight0","m0","m1","y0","y1","insulin0","insulin1"))
            if any(v is None or v <= 0 for v in (w,y0,y)) or m is None:
                continue
            if row["outcome"] == "homa":
                if any(v is None or v <= 0 for v in (i0,i)):
                    continue
                y0,y = y0*i0/405, y*i/405
            x = [1.0, float(row["assigned"]), log(w/80), log(y0)]
            if transform == "log_level":
                if m <= 0:
                    continue
                m = log(m)
            elif transform != "level":
                if m0 is None or m0 <= 0 or (transform == "log_ratio" and m <= 0):
                    continue
                if transform == "weight_change" and abs(m0-w) >= 1e-6:
                    continue
                if transform != "weight_change":
                    x.append(log(m0))
                m = m-m0 if transform in {"change","weight_change"} else log(m/m0)
            samples[key].append((list(map(Fraction.from_float,x)),
                                 Fraction.from_float(m), Fraction.from_float(log(y/y0))))
    fits = {}
    for key, observations in samples.items():
        x,m,y = zip(*observations)
        fits[key] = {"mediator": exact_ols(x,m), "reduced": exact_ols(x,y),
                     "outcome": exact_ols([r+[v] for r,v in zip(x,m,strict=True)],y)}
    return fits


class RegressionCertificates(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        plan = schedule()
        cls.design_widths = {
            tuple(str(getattr(row, field)) for field in KEY):
                4 if row.transform in {"level", "log_level", "weight_change"} else 5
            for row in plan.itertuples(index=False)
        }
        with (DOC / "mediation-sequential.csv").open(newline="", encoding="utf-8") as file:
            cls.published = {path_key(row): row for row in csv.DictReader(file)}

    def read_certificates(self, file):
        self.assertEqual(len(self.design_widths), 94)
        self.assertEqual(self.published.keys(), self.design_widths.keys())
        expected = {}
        for path, width in self.design_widths.items():
            row = self.published[path]
            rows = int(row["used_active"]) + int(row["used_reference"])
            for model, extra in MODEL_COLUMNS.items():
                columns = width + extra
                for coefficient in range(columns):
                    expected[path, model, coefficient] = rows, columns

        reader = csv.DictReader(file)
        self.assertEqual(reader.fieldnames, CERTIFICATE_FIELDS)
        fitted = {}
        for line, row in enumerate(reader, 2):
            self.assertNotIn(None, row, f"Extra fields on line {line}")
            for field in ["rows", "columns", "coefficient", "fitted_bits", "error_1e18"]:
                value = row[field]
                self.assertTrue(value and value.isascii() and value.isdecimal(), (line, field, value))
            index = path_key(row), row["model"], int(row["coefficient"])
            self.assertIn(index, expected)
            self.assertNotIn(index, fitted)
            self.assertEqual((int(row["rows"]), int(row["columns"])), expected[index], index)
            self.assertLess(int(row["fitted_bits"]), 2**64, index)
            self.assertLessEqual(int(row["error_1e18"]), MAX_ERROR_UNITS, index)
            fitted[index] = unpack(row["fitted_bits"])

        self.assertEqual(fitted.keys(), expected.keys())
        return {
            path: {
                model: np.array([fitted[path, model, j] for j in range(width + extra)])
                for model, extra in MODEL_COLUMNS.items()
            }
            for path, width in self.design_widths.items()
        }

    def test_archived_certificates(self):
        with CERTIFICATES.open(newline="", encoding="utf-8") as file:
            archived = self.read_certificates(file)
        for path, fitted in archived.items():
            with self.subTest(path=path):
                mediator, reduced, outcome = (fitted[model] for model in MODEL_COLUMNS)
                beta = outcome[-1]
                np.testing.assert_allclose(outcome[:-1], reduced - beta * mediator,
                                           atol=2e-15, rtol=2e-15)
                coefficients = {
                    "a": float(mediator[1]),
                    "b": float(beta),
                    "total": float(reduced[1]),
                    "direct": float(outcome[1]),
                    "indirect": float(mediator[1]) * float(beta),
                }
                for column, coefficient in coefficients.items():
                    reported = Decimal(self.published[path][column])
                    error = abs(reported - Decimal.from_float(coefficient))
                    self.assertLessEqual(error, Decimal("0.0000005"), column)

    @unittest.skipUnless(PANEL.exists() and BIN.exists(), "Prepare the mediation panel and build nutriform")
    def test_live_certificates(self):
        result = subprocess.run(
            [BIN, "ir", "mediation", "certificates"], cwd=ROOT, text=True, capture_output=True,
            env=dict(os.environ, NUTRIFORM_DATA_ROOT=str(DATA.parent)),
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        live = self.read_certificates(StringIO(result.stdout))
        with CERTIFICATES.open(newline="", encoding="utf-8") as file:
            archived = self.read_certificates(file)

        exact = exact_fits()
        for row in csv.DictReader(StringIO(result.stdout)):
            index = path_key(row), row["model"], int(row["coefficient"])
            best = exact[index[0]][index[1]][index[2]]
            fitted = Fraction.from_float(unpack(row["fitted_bits"]))
            self.assertEqual(ceil(abs(fitted-best)*10**18), int(row["error_1e18"]), index)

        raw = pd.read_table(PANEL)
        validate_paths(raw)
        samples = {tuple(map(str, key)): group for key, group in prepare(raw).groupby(KEY)}
        self.assertEqual(samples.keys(), live.keys())
        for path, group in samples.items():
            x, m, y = arrays(group)
            published = self.published[path]
            with self.subTest(path=path):
                self.assertEqual(x.shape[1], self.design_widths[path])
                self.assertEqual(x[:, 1].sum(), int(published["used_active"]))
                self.assertEqual(len(y) - x[:, 1].sum(), int(published["used_reference"]))
            mediator, outcome, reduced = models(x, m, y)
            for model, reference in [("mediator", mediator), ("reduced", reduced), ("outcome", outcome)]:
                with self.subTest(path=path, model=model):
                    # NumPy's transforms and LAPACK may round differently from Lean's Float operations.
                    np.testing.assert_allclose(live[path][model], reference, atol=FIT_TOLERANCE, rtol=0)
                    np.testing.assert_allclose(live[path][model], archived[path][model],
                                               atol=FIT_TOLERANCE, rtol=0)
