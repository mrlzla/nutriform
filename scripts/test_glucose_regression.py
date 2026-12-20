"""Independent checks for personal glucose ridge regression certificates."""

from collections import Counter
import csv
from decimal import Decimal
from fractions import Fraction
from io import StringIO
from math import ceil, log
import os
import subprocess
import unittest

import numpy as np
import pandas as pd

from mediation_report import unpack
from prepare_sensor_panel import STUDIES
from test_personal import BIN, DATA, DOC, FITS, ROOT, fit

PANEL = DATA / "sensor-panel/personal.tsv"
CERTIFICATES = DOC / "glucose-regression-certificates.csv"
FIELDS = ["excluded", "target", "rows", "coefficient", "fitted_bits", "error_1e18"]
SOURCES = tuple(STUDIES.values())
EXCLUSIONS = (*SOURCES, "deployment")
TARGETS = {"mean": "change", "peak": "peak"}
COEFFICIENTS = ("constant", "pre", "trend", "carbs")
MAX_ERROR_UNITS = 10**10  # 10^-8 in units of 10^-18
FIT_TOLERANCE = 1e-8


def training_sizes(study_sizes):
    total = sum(study_sizes.values())
    return {excluded: total - study_sizes.get(excluded, 0) for excluded in EXCLUSIONS}


def binary64_decimal(value):
    rational = Fraction(value)
    return float(rational.numerator) / float(rational.denominator)


def exact_observations():
    # Decode the six-decimal source values as Lean does before taking host libm logs.
    observations = []
    with PANEL.open(newline="", encoding="utf-8") as file:
        for row in csv.DictReader(file, delimiter="\t"):
            pre, trend, carbs = (binary64_decimal(row[field]) for field in ("pre", "trend", "carbs"))
            x = tuple(map(Fraction.from_float, (1.0, (pre - 120) / 40, trend / 25, log(1 + carbs / 30))))
            y = tuple(Fraction.from_float(binary64_decimal(row[field])) for field in TARGETS.values())
            products = tuple(tuple(a * b for b in (*x, *y)) for a in x)
            observations.append((row["study"], row["person"], products))
    return observations


def exact_ridge(observations, excluded):
    train = [row for row in observations if row[0] != excluded]
    meal_counts = Counter((study, person) for study, person, _ in train)
    people_counts = Counter(study for study, _ in meal_counts)
    raw_weights = [1.0 / (meal_counts[study, person] * people_counts[study])
                   for study, person, _ in train]
    total = 0.0
    # Lean Array.sum accumulates from the right, with one binary64 rounding per addition.
    for weight in reversed(raw_weights):
        total = weight + total
    scale = len(train) / total

    width = len(COEFFICIENTS)
    augmented_width = width + len(TARGETS)
    equations = [[Fraction(0) for _ in range(augmented_width)] for _ in range(width)]
    for j in range(1, width):
        equations[j][j] = Fraction(10)
    for (_, _, products), raw_weight in zip(train, raw_weights, strict=True):
        weight = Fraction.from_float(scale * raw_weight)
        for i in range(width):
            for j in range(i, augmented_width):
                equations[i][j] += weight * products[i][j]
    for i in range(width):
        for j in range(i):
            equations[i][j] = equations[j][i]

    # Positive weights and three penalized slopes give nonzero pivots for the
    # unpenalized intercept and all slopes. Solve both responses at once.
    for j in range(width):
        pivot = equations[j][j]
        equations[j] = [value / pivot for value in equations[j]]
        for i in range(width):
            if i != j:
                factor = equations[i][j]
                equations[i] = [
                    value - factor * row_value
                    for value, row_value in zip(equations[i], equations[j], strict=True)
                ]
    return {target: [row[j] for row in equations] for j, target in enumerate(TARGETS, width)}


class GlucoseRegressionCertificates(unittest.TestCase):
    def read_certificates(self, file, rows):
        expected = {
            (excluded, target, i)
            for excluded in EXCLUSIONS
            for target in TARGETS
            for i in range(len(COEFFICIENTS))
        }
        reader = csv.DictReader(file)
        self.assertEqual(reader.fieldnames, FIELDS)
        fitted = {}
        for line, row in enumerate(reader, 2):
            self.assertNotIn(None, row, f"Extra fields on line {line}")
            for field in ["rows", "coefficient", "fitted_bits", "error_1e18"]:
                value = row[field]
                self.assertTrue(value and value.isascii() and value.isdecimal(), (line, field, value))
            excluded = row["excluded"]
            key = excluded, row["target"], int(row["coefficient"])
            self.assertIn(key, expected)
            self.assertNotIn(key, fitted)
            self.assertEqual(int(row["rows"]), rows[excluded], key)
            self.assertLess(int(row["fitted_bits"]), 2**64, key)
            units = int(row["error_1e18"])
            self.assertLessEqual(units, MAX_ERROR_UNITS, key)
            fitted[key] = unpack(row["fitted_bits"]), units
        self.assertEqual(fitted.keys(), expected)
        return fitted

    def test_archived_certificates(self):
        # The published first and updated windows partition each held-out cohort.
        coverage = pd.read_csv(DOC / "personal-glucose.csv").query(
            "subset == 'all' and variant == 'selected' and history in ['first', 'updated']"
        )
        counts = coverage.groupby(["target", "test"]).meals.sum()
        study_sizes = counts.loc["mean"].to_dict()
        self.assertEqual(study_sizes.keys(), set(SOURCES))
        self.assertEqual(counts.loc["peak"].to_dict(), study_sizes)
        with CERTIFICATES.open(newline="", encoding="utf-8") as file:
            archived = self.read_certificates(file, training_sizes(study_sizes))

        with (FITS / "personal-glucose.tsv").open(newline="", encoding="utf-8") as file:
            deployed = {row["target"]: row for row in csv.DictReader(file, delimiter="\t")}
        self.assertEqual(deployed.keys(), TARGETS.keys())
        for target, row in deployed.items():
            for i, field in enumerate(COEFFICIENTS):
                value, _ = archived["deployment", target, i]
                reported = Decimal(row[field])
                self.assertLessEqual(abs(reported - Decimal.from_float(value)),
                                     Decimal("0.0000005"), (target, field))

    @unittest.skipUnless(PANEL.exists() and BIN.exists(), "Prepare the CGM panel and build nutriform")
    def test_live_certificates(self):
        data = pd.read_table(PANEL)
        sizes = data.study.value_counts().to_dict()
        self.assertEqual(sizes.keys(), set(SOURCES))
        rows = training_sizes(sizes)
        result = subprocess.run(
            [BIN, "personal", "certificates"], cwd=ROOT, text=True, capture_output=True,
            env=dict(os.environ, NUTRIFORM_DATA_ROOT=str(DATA.parent)),
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        live = self.read_certificates(StringIO(result.stdout), rows)
        with CERTIFICATES.open(newline="", encoding="utf-8") as file:
            archived = self.read_certificates(file, rows)

        observations = exact_observations()
        for excluded in EXCLUSIONS:
            train = data[data.study != excluded]
            exact = exact_ridge(observations, excluded)
            for target, outcome in TARGETS.items():
                with self.subTest(excluded=excluded, target=target):
                    keys = [(excluded, target, i) for i in range(len(COEFFICIENTS))]
                    reference = fit(train, outcome)
                    for certificates in (live, archived):
                        coefficients = [certificates[key][0] for key in keys]
                        np.testing.assert_allclose(coefficients, reference, atol=FIT_TOLERANCE, rtol=0)
                    for key, optimum in zip(keys, exact[target], strict=True):
                        value, units = live[key]
                        error = abs(Fraction.from_float(value) - optimum)
                        self.assertEqual(units, ceil(error * 10**18), key)
