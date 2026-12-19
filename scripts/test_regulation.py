"""Integration checks for Lean curve analysis and the regulation scenarios."""
from pathlib import Path
import csv
import io
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"


@unittest.skipUnless(BIN.exists(), "Build nutriform before running CLI tests")
class RegulationTests(unittest.TestCase):
    def command(self, *args, status=0):
        p = subprocess.run([BIN, "ir", *args], cwd=ROOT, text=True, capture_output=True)
        self.assertEqual(p.returncode, status, p.stderr)
        return p.stdout

    def test_curves(self):
        msg = self.command("curve", "mg", "100", "0=100", "30=120", "60=80")
        self.assertIn("signed incremental 300.00", msg)
        self.assertIn("positive incremental 450.00", msg)
        self.assertIn("45.00 min", msg)
        self.command("curve", "mg", "100", "0=110", "0=130", status=2)

    def test_panel_alignment(self):
        raw = self.command("validate", "regulation", "samples")
        rows = list(csv.DictReader(io.StringIO(raw)))
        self.assertEqual(len(rows), 71)
        self.assertEqual(sum(bool(r["insulin_net"]) for r in rows), 68)
        self.assertEqual(sum(bool(r["insulin_net"] and r["active_glp1_net"]) for r in rows), 64)
        self.assertEqual(len({(r["person"], r["dose_g"]) for r in rows}), 71)
        a, b = [r for r in rows if r["person"] in ("9", "24") and r["dose_g"] == "75"]
        self.assertEqual(a["peak"], b["peak"])
        self.assertEqual((a["positive"], b["positive"]), ("88.5000", "301.5000"))

    def test_report(self):
        text = self.command("validate", "regulation")
        for marker in ("6/12", "2328.51", "2397.61", "Lausanne", "HFCS", "GIP", "8.3552"):
            self.assertIn(marker, text)
        rows = list(csv.DictReader(io.StringIO(self.command("validate", "regulation", "csv"))))
        self.assertEqual(len(rows), 54)
        self.assertEqual(len({(r["suite"], r["study"], r["arm"]) for r in rows}), len(rows))

    def test_scenarios(self):
        for product, path, clock in [("oj","combined","aligned"), ("hfcs55","energy","flat"),
                                     ("sucrose","glp","inverted"), ("glucose","ghrelin","aligned")]:
            raw = self.command("regulate", product, "100", "3", "50", path, clock)
            days = [r for r in raw.splitlines() if r[0].isdigit()]
            self.assertEqual(len(days), 3)
            self.assertTrue(all(r.endswith(" | 0") for r in days))
        self.command("regulate", "oj", "50", "1", "360", status=2)
        self.command("regulate", "oj", "50", "1", "60", "unknown", status=2)
