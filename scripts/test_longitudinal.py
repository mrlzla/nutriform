"""Check the Lean longitudinal report, distinct sample counts and validation limits."""
import csv
import io
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"


@unittest.skipUnless(BIN.exists(), "Build nutriform before running CLI tests")
class FollowupTests(unittest.TestCase):
    def command(self, *args, status=0):
        proc = subprocess.run([BIN, "ir", "validate", "longitudinal", *args],
                              cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(proc.returncode, status, proc.stderr)
        return proc.stdout

    def test_external_scores(self):
        rows = list(csv.DictReader(io.StringIO(self.command("csv"))))
        self.assertEqual(len(rows), 5)
        self.assertTrue(all(None not in row for row in rows))
        primary, curvature, dense, glucose, flag = rows
        self.assertEqual((primary["train_n"], primary["test_n"]), ("190", "15"))
        self.assertAlmostEqual(float(primary["test_auc"]), 0.4296571537, places=8)
        self.assertAlmostEqual(float(primary["test_plus_peak"]), 0.4294196962, places=8)
        self.assertLess(float(primary["test_constant"]), float(primary["test_plus_peak"]))
        self.assertGreater(float(primary["loo_plus_peak"]), float(primary["loo_auc"]))
        self.assertTrue(float(primary["omit_min_gain"]) < 0 < float(primary["omit_max_gain"]))
        self.assertEqual(curvature["specification"], "quadratic AUC")
        self.assertEqual(dense["peak_coefficient_per_10mgdl"], primary["peak_coefficient_per_10mgdl"])
        self.assertLess(float(dense["paired_gain"]), 0)
        self.assertEqual(glucose["train_n"], "192")
        self.assertEqual((flag["train_events"], flag["test_events"]), ("4", "0"))
        self.assertEqual(flag["loss"], "Brier")

    def test_limits(self):
        text = self.command()
        for label in ["case-free", "Botnia", "0.02398", "OPERA", "35/142",
                      "at fixed glucose AUC remains undetermined", "untested", "1.28 per SD"]:
            self.assertIn(label, text)
        self.command("unknown", status=2)
