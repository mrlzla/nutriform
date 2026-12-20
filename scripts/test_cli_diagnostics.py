"""Exercise actionable CLI errors without downloading or fitting public cohorts."""

import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"
STUDIES = ROOT / "data/curated/studies"


class DiagnosticsTests(unittest.TestCase):
    def setUp(self):
        workspace = tempfile.TemporaryDirectory()
        self.addCleanup(workspace.cleanup)
        self.work = Path(workspace.name)
        self.data = self.work / "test-data"

    def write(self, path, content):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")
        return path

    def model(self, name, content=None):
        if content is None:
            content = (STUDIES / name).read_text(encoding="utf-8")
        return self.write(self.data / "curated/studies" / name, content)

    def rejected(self, command, status, *details):
        result = subprocess.run(
            [BIN, *command],
            cwd=self.work,
            env=dict(os.environ, NUTRIFORM_DATA_ROOT=str(self.data)),
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(result.returncode, status, result.stderr)
        self.assertEqual(result.stdout, "")
        for detail in details:
            self.assertIn(str(detail), result.stderr)

    def test_scenario_argument_errors(self):
        cases = [
            (["ir", "causal", "contrast", "homa", "oops"], "cohort baseline mean 'oops'"),
            (["ir", "causal", "contrast", "lpir", "101"], "between 0 and 100"),
            (["personal", "experiment", "plan", "two", "mean"], "block count 'two'"),
            (["personal", "repeats", "predict", "peak", "-1", "95", "100"], "nonnegative"),
            (["personal", "hierarchy", "repeat", "mean", "95=12", "601"], "601"),
            (["diet", "upf", "pathway", "0", "600", "1.5", "2", "harder"], "1–56 days"),
            (["diet", "upf", "pathway", "7", "600", "1.5", "2", "harder",
              "drink", "120", "5"], "15–120 minutes"),
        ]
        for command, detail in cases:
            with self.subTest(command=command):
                self.rejected(command, 2, detail)

    def test_local_experiment_reports_the_invalid_visit(self):
        sample = (ROOT / "examples/paired-meals.tsv").read_text(encoding="utf-8").splitlines()
        sample[2] = sample[2].replace("\tB\t", "\tC\t")
        path = self.write(self.work / "paired meals.tsv", "\n".join(sample) + "\n")
        self.rejected(["personal", "experiment", "analyze", path], 2,
                      f"{path}:3:", "invalid visit")

    def test_invalid_cohort_headers(self):
        cases = [
            (["diet", "validate", "risk"], "build/nhanes/vascular.tsv", "vascular cohort"),
            (["diet", "validate", "oil-context", "sample"], "build/oil-context/cohort.tsv", "oil-context cohort"),
            (["diet", "validate", "upf-health", "cohort"], "build/oil-context/health.tsv", "processing-health panel"),
            (["diet", "validate", "feeding-panel"], "build/feeding/panel.tsv", "feeding panel"),
        ]
        for command, filename, detail in cases:
            with self.subTest(command=command):
                path = self.write(self.data / filename, "bad header\n")
                self.rejected(command, 2, f"{path}:1:", detail)

    def test_malformed_calibration_records(self):
        path = self.model("repeat-model.tsv", "mean_rise_mg_dl\tbroken\n")
        self.rejected(["personal", "repeats", "predict", "mean", "10", "95", "100"], 1,
                      f"{path}:1:", "invalid repeat coefficients")
        path = self.model("personal-days.tsv", "UPF\tbroken\nLCLF\tbroken\n")
        self.rejected(["personal", "daily", "1600", "25", ROOT / "examples/synthetic-days.tsv"], 1,
                      f"{path}:1:", "invalid UPF daily coefficients")
        sample = (STUDIES / "hier-repeat.tsv").read_text(encoding="utf-8").splitlines()
        sample[1] = "mean_rise_mg_dl\t0\t0\t0\t-1"
        path = self.model("hier-repeat.tsv", "\n".join(sample) + "\n")
        self.rejected(["personal", "hierarchy", "repeat", "mean", "95=10", "100"], 1,
                      f"{path}:2:", "noise variance")
        sample = (STUDIES / "intervention-ir.tsv").read_text(encoding="utf-8").splitlines()
        sample[1] = "UPF\thoma1_ir\thistory\tbroken"
        path = self.model("intervention-ir.tsv", "\n".join(sample) + "\n")
        self.rejected(["ir", "physiology", "followup", ROOT / "examples/synthetic-intervention.tsv"], 2,
                      f"{path}:2:", "invalid coefficients")
        self.model("personal-glucose.tsv")
        sample = (STUDIES / "meal-context.tsv").read_text(encoding="utf-8").splitlines()
        sample[0] = "mean\tcombinations\tbroken"
        path = self.model("meal-context.tsv", "\n".join(sample) + "\n")
        self.rejected(["personal", "compare", ROOT / "examples/meal-options.tsv"], 1,
                      f"{path}:1:", "numeric combinations coefficients")


if __name__ == "__main__":
    unittest.main()
