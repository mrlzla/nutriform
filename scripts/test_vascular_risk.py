"""Smoke tests. The full data regression test is opt-in via locally prepared NHANES files."""
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"
DATA = ROOT / "data/build/nhanes/vascular.tsv"


@unittest.skipUnless(BIN.exists(), "Build nutriform before running CLI tests")
class VascularRiskTests(unittest.TestCase):
    def invoke(self, *args):
        return subprocess.run([BIN, "diet", "validate", *args], cwd=ROOT, text=True,
                              capture_output=True)

    def test_trial_transport(self):
        p = self.invoke("pressure")
        self.assertEqual(p.returncode, 0, p.stderr)
        self.assertIn("0.064667", p.stdout)
        self.assertIn("0.055813", p.stdout)

    def test_bad_file(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "missing.tsv"
            self.assertEqual(self.invoke("risk",path).returncode, 2)
            path.write_text("invalid\n1\n")
            p = self.invoke("risk",path)
            self.assertEqual(p.returncode, 2)
            self.assertFalse(p.stdout)

    @unittest.skipUnless(DATA.exists(), "Prepare NHANES locally to reproduce the scores")
    def test_results(self):
        p = self.invoke("risk")
        self.assertEqual(p.returncode, 0, p.stderr)
        self.assertEqual(p.stdout, (ROOT / "docs/vascular-risk.csv").read_text())
