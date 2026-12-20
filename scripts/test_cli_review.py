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

    def test_history_trailing_blank_rows(self):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "history.tsv"
            for args in (["personal"], ["personal", "hierarchy"]):
                cmd = [BIN, *args, "forecast", path]
                path.write_text(MEALS)
                expected = subprocess.run(cmd, check=True, capture_output=True)
                for ending in ("\n", "\n \t\n\n", "\r\n\r\n"):
                    path.write_text(MEALS + ending)
                    result = subprocess.run(cmd, capture_output=True, check=True)
                    self.assertEqual(result.stdout, expected.stdout)
                    self.assertEqual(result.stderr, expected.stderr)
                path.write_text(MEALS.splitlines()[0] + "\n\n")
                missing = subprocess.run(cmd, text=True, capture_output=True)
                self.assertEqual(missing.returncode, 2)
                self.assertIn(f"{path}:2: missing pending meal", missing.stderr)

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

    def test_prepared_table_diagnostics(self):
        cases = [
            ("meal-history", "sensor-panel/history.tsv",
             "study person session minute pre trend carbs change"),
            ("personal glucose", "sensor-panel/personal.tsv",
             "study person session minute pre trend carbs change peak clock activity sleep bolus"),
            ("personal hierarchy intake", "feeding/personal-intake.tsv",
             "study person day ree kcal protein_share carb_share fiber_per_1000 density hunger fullness"),
            ("personal repeats", "repeated/visits.tsv",
             "study person food minute g0 g15 g30 g45 g60 g75 g90 g105 g120"),
            ("ir physiology tracer", "clamp-ir/suppression.tsv",
             "study person dose egp_suppression_pct"),
            ("ir physiology export-peptide", "challenge-dynamics/curves.tsv",
             "study person minute glucose c_peptide"),
            ("ir physiology kinetics", "physiology/hall.tsv",
             "person g0 g30 g120 sspg insulin0 fasting_g fasting_i gap_days"),
            ("ir physiology intervention", "intervention-ir/panel.tsv",
             "study person base_g base_i base_f base_c prior_g prior_i prior_f prior_c "
             "prior_g120 fat_kg fat_change_kg weight_change_kg carb_share liver later_g later_i later_g120 later_f"),
        ]
        with tempfile.TemporaryDirectory() as work:
            root = Path(work) / "build"
            (root / "stanford-ir").mkdir(parents=True)
            (root / "stanford-ir/ogtt.tsv").touch()
            env = dict(os.environ, NUTRIFORM_DATA_ROOT=work)
            for cmd, name, columns in cases:
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                header = columns.replace(" ", "\t")
                for data, reason in [
                    ("wrong\n", ":1: expected TSV header"),
                    (header + "\n", ":2: expected at least one observation"),
                    (header + "\nSENSITIVE\n", ":2: expected "),
                ]:
                    with self.subTest(cmd=cmd, reason=reason):
                        path.write_text(data)
                        p = subprocess.run([BIN, *cmd.split()], env=env, capture_output=True, text=True)
                        self.assertEqual(p.returncode, 2, p.stderr)
                        self.assertEqual(p.stdout, "")
                        self.assertIn(f"{path}{reason}", p.stderr)
                        self.assertNotIn("SENSITIVE", p.stderr)
