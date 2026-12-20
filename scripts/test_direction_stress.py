"""Cross-check the direction vote and exact reversal probabilities."""

import csv
from fractions import Fraction
from math import comb
from pathlib import Path
import subprocess
import sys
import unittest

from direction_stress import SOURCE, split_cohorts, summarize


ROOT = Path(__file__).resolve().parents[1]
RESULTS = ROOT / "docs" / "direction-stress.csv"


class DirectionStressTests(unittest.TestCase):
    def test_fixed_and_rotated_ledger(self):
        with SOURCE.open(newline="") as source:
            rows = list(csv.DictReader(source))
        families = {family: (training, excluded) for family, training, excluded in split_cohorts(rows)}
        self.assertEqual(len(families), 11)
        self.assertEqual(sum(len(training) for training, _ in families.values()), 13)
        self.assertEqual(sum(len(excluded) for _, excluded in families.values()), 14)
        self.assertEqual(families, {
            "sugar": ([-1], [1]),
            "fat-type": ([-1], [-1]),
            "lifestyle": ([-1], [-1, -1]),
            "walking": ([-1], [-1]),
            "sleep": ([1], [-1]),
            "heart": ([-1], [1]),
            "spf": ([1], [1]),
            "meat": ([-1], [-1, -1]),
            "plants": ([-1, -1], [-1, -1]),
            "macros": ([1, 1], [1]),
            "keto": ([1], [1]),
        })
        rotation = next(row for row in rows if row["split"] == "rotate")
        with self.assertRaisesRegex(ValueError, "duplicate rotate cohort"):
            list(split_cohorts(rows + [rotation]))
        rows[0] = dict(rows[0], training_cohorts="Kuzma-B")
        with self.assertRaisesRegex(ValueError, "Invalid fixed training set"):
            list(split_cohorts(rows))

    def test_independent_probability_formulas(self):
        with RESULTS.open(newline="") as source:
            rows = list(csv.DictReader(source))
        scenarios = {(row["family"], int(row["flip_percent"])) for row in rows}
        self.assertEqual(len(rows), len(scenarios))
        self.assertEqual(len(scenarios), 55)
        self.assertEqual({percent for _, percent in scenarios}, {0, 5, 10, 15, 20})
        for row in rows:
            with self.subTest(family=row["family"], percent=row["flip_percent"]):
                n = int(row["n_cohorts"])
                p = Fraction(row["flip_percent"]) / 100
                q = 1 - p
                higher, lower, tie = (Fraction(row[f"p_{label}"]) for label in ("higher", "lower", "tie"))
                self.assertEqual(higher + lower + tie, 1)
                baseline = row["baseline_direction"]
                if row["family"] in {"sugar", "sleep", "heart"}:
                    self.assertEqual(n, 2)
                    self.assertEqual(baseline, "tie")
                    self.assertEqual(row["baseline_disagreement"], "1")
                    self.assertEqual((higher, lower, tie), (p * q, p * q, p**2 + q**2))
                    self.assertEqual(row["p_preserve_baseline"], "")
                    self.assertEqual(row["min_flips_to_lose_majority"], "")
                    self.assertEqual((row["loo_higher"], row["loo_lower"], row["loo_tie"]), ("1", "1", "0"))
                    continue

                self.assertIn(baseline, {"higher", "lower"})
                self.assertEqual(row["baseline_disagreement"], "0")
                self.assertEqual(row[f"{baseline}_votes"], str(n))
                self.assertEqual(row[f"loo_{baseline}"], str(n))
                self.assertEqual(row["fixed_training_direction"], baseline)
                self.assertEqual(row["fixed_excluded_direction"], baseline)
                self.assertEqual(row["min_flips_to_lose_majority"], str((n + 1) // 2))
                expected = sum(comb(n, k) * p**k * q**(n - k) for k in range((n + 1) // 2))
                self.assertEqual(Fraction(row["p_preserve_baseline"]), expected)
                self.assertEqual(Fraction(row[f"p_{baseline}"]), expected)
                expected_tie = comb(n, n // 2) * (p * q)**(n // 2) if n % 2 == 0 else 0
                self.assertEqual(tie, expected_tie)

    def test_neutral_vote_and_disagreement_with_majority(self):
        neutral = list(summarize("neutral", [1], [0]))[-1]
        self.assertEqual(neutral["baseline_direction"], "tie")
        self.assertEqual(neutral["null_votes"], 1)
        self.assertEqual(Fraction(neutral["p_tie"]), 1)

        mixed = list(summarize("mixed", [1], [1, -1]))[-1]
        self.assertEqual(mixed["baseline_direction"], "higher")
        self.assertEqual(mixed["baseline_disagreement"], 1)
        self.assertEqual((mixed["loo_higher"], mixed["loo_lower"], mixed["loo_tie"]), (1, 0, 2))
        self.assertEqual(mixed["min_flips_to_lose_majority"], 1)
        self.assertEqual(Fraction(mixed["p_preserve_baseline"]), Fraction(88, 125))

    def test_reproduce_export(self):
        output = subprocess.check_output([sys.executable, "-B", ROOT / "scripts" / "direction_stress.py"])
        self.assertEqual(output, RESULTS.read_bytes())


if __name__ == "__main__":
    unittest.main()
