"""Interface and regression tests on the Lean meal experiments."""
import csv
import io
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"


@unittest.skipUnless(BIN.exists(), "Build nutriform before running CLI tests")
class MealTests(unittest.TestCase):
    def command(self, *args, status=0):
        p = subprocess.run([BIN, "ir", *args], cwd=ROOT, text=True, capture_output=True)
        self.assertEqual(p.returncode, status, p.stderr)
        return p.stdout

    def test_scoring(self):
        rows = list(csv.DictReader(io.StringIO(self.command("validate", "meals", "csv"))))
        keys = {(r["suite"], r["study"], r["arm"]) for r in rows}
        self.assertEqual(len(keys), 92)
        self.assertEqual(len(keys), len(rows))
        self.assertTrue(all(None not in row for row in rows))
        self.assertTrue(all(r["prediction"] == r["baseline"] for r in rows
                            if r["suite"].endswith("_prior")))
        self.assertEqual(sum(r["suite"] == "individual" for r in rows), 12)
        self.assertEqual(sum(r["suite"] == "liver_both" for r in rows), 3)

    def test_delayed_course(self):
        for product, offset, fraction in (("oj", "0", "0.5"), ("hfcs55", "120", "0"),
                                          ("pomace", "330", "1")):
            out = self.command("meals", product, "100", "3", offset, fraction)
            rows = [r for r in out.splitlines() if r[0].isdigit()]
            self.assertEqual(len(rows), 3)
            self.assertTrue(all(r.endswith(" | 0") for r in rows))

    def test_invalid_inputs(self):
        for delay in ("11", "360", "-1"):
            self.command("meals", "oj", "50", "2", delay, status=2)
        self.command("meals", "oj", "200", "10", "0", "2", status=2)
        self.command("meals", "combine", "-2", "5", "10", status=2)
        self.command("validate", "meals", "bad", status=2)

    def test_meal_readouts(self):
        self.assertIn("-2.2130", self.command("meals", "combine", "0.3", "10", "8.3"))
        self.assertIn("93.98", self.command("meals", "response", "80"))
