"""Regression tests for diagnostics that should work in a source checkout."""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"
MEALS = (ROOT / "examples/synthetic-meals.tsv").read_text()


class CommandTests(unittest.TestCase):
    def test_invalid_bound_has_no_verdict(self):
        p = subprocess.run([BIN, "hall", "-5"], capture_output=True, text=True)
        self.assertEqual(p.returncode, 1)
        self.assertEqual(p.stdout, "")
        self.assertIn("nonnegative", p.stderr)

    def test_data_root_and_caller_paths(self):
        with tempfile.TemporaryDirectory() as work:
            Path(work, "input.tsv").write_text(MEALS)
            for args in (["personal"], ["personal", "hierarchy"]):
                cmd = [BIN, *args, "forecast", "input.tsv"]
                ok = subprocess.run(cmd, cwd=work, text=True, capture_output=True)
                self.assertEqual(ok.returncode, 0, ok.stderr)
                env = dict(os.environ, NUTRIFORM_DATA_ROOT=work)
                missing = subprocess.run(cmd, cwd=work, env=env, text=True, capture_output=True)
                self.assertEqual(missing.returncode, 2)
                self.assertIn("NUTRIFORM_DATA_ROOT", missing.stderr)

    def test_bad_packaged_model(self):
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work) / "curated/studies"
            folder.mkdir(parents=True)
            for args, name in [(["personal"], "personal-glucose.tsv"),
                               (["personal", "hierarchy"], "hier-bands.tsv")]:
                path = folder / name
                path.write_text("invalid\nx\ny\n")
                p = subprocess.run([BIN, *args, "forecast", "input.tsv"], cwd=work,
                                   env=dict(os.environ, NUTRIFORM_DATA_ROOT=work),
                                   text=True, capture_output=True)
                self.assertEqual(p.returncode, 1)
                self.assertIn(f"{path}:1:", p.stderr)
                self.assertFalse(p.stdout)

    def test_forecast_diagnostics(self):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "meals.tsv"
            for args in (["personal"], ["personal", "hierarchy"]):
                for before, after, line, why in [
                    ("\t18\t36", "\t-1000000\t36", 2, "glucose"),
                    ("\t18\t36", "\t18\t900", 2, "glucose"),
                    ("\t40\t480", "\t5000\t480", 2, "carbs"),
                    ("\n270\t", "\n\n270\t", 3, "blank"),
                    ("\n0\t105", "\n300\t105", 3, "chronological"),
                    ("\n270\t", "\n119\t", 3, "120 minutes"),
                    ("\t18\t36", "\tNA\tNA", 2, "final"),
                ]:
                    with self.subTest(args=args, case=why):
                        self.assertIn(before, MEALS)
                        path.write_text(MEALS.replace(before, after, 1))
                        p = subprocess.run([BIN, *args, "forecast", path],
                                           cwd=ROOT, capture_output=True, text=True)
                        self.assertEqual(p.returncode, 2)
                        self.assertEqual(p.stdout, "")
                        self.assertIn(f"{path}:{line}:", p.stderr)
                        self.assertIn(why, p.stderr)
