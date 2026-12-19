"""Smoke tests on exported results. All estimates come from the Lean executable."""
from pathlib import Path
import csv
import io
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"


@unittest.skipUnless(BIN.exists(), "Build nutriform before running CLI tests")
class MechanismChecks(unittest.TestCase):
    def command(self, *args, status=0):
        proc = subprocess.run([BIN, "ir", *args], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(proc.returncode, status, proc.stderr)
        return proc.stdout

    def test_scenario_export(self):
        raw = self.command("validate", "mechanisms", "csv")
        rows = list(csv.DictReader(io.StringIO(raw)))
        self.assertEqual(len(rows), 150)
        keys = {(r["study"], r["arm"], r["model"], r["assumed_rho"]) for r in rows}
        self.assertEqual(len(keys), len(rows))
        for row in rows:
            self.assertNotIn(None, row)
            self.assertGreater(float(row["conditional_se"]), 0)
            self.assertLess(float(row["minus_1.96se"]), float(row["predicted"]))
            self.assertLess(float(row["predicted"]), float(row["plus_1.96se"]))
        doses = {r["study"]: r["predicted"] for r in rows if r["model"] == "dose curves"}
        self.assertEqual(doses, {"Le": "77.2711", "Patterson": "65.8290"})

    def test_course_energy(self):
        for product, mode in (("pomace", "replace"), ("hfcs55", "add"), ("fructose", "replace")):
            table = self.command("kinetics", product, "125", mode, "4", "0.5")
            days = [row for row in table.splitlines() if row[0].isdigit()]
            self.assertEqual(len(days), 4)
            self.assertTrue(all(row.endswith(" | 0") for row in days))

    def test_invalid_scenarios(self):
        for opts in (("1.2",), ("-1",), ("0", "-2"), ("1", "1", "1")):
            self.command("kinetics", "pomace", "20", "replace", "1", *opts, status=2)
        self.command("kinetics", "oj", "251", "replace", "1", status=2)
        self.command("validate", "mechanisms", "typo", status=2)

    def test_contrasts(self):
        report = self.command("validate", "mechanisms")
        for text in ("Hohenheim", "Patterson", "Le adults", "jackknife", "Guzman", "Silva",
                     "0.1870", "0.1417", "0.2993"):
            self.assertIn(text, report)
