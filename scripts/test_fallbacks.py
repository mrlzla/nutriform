"""Regression cases for CLI failures with missing or malformed inputs."""

import os
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
BIN = Path(os.environ.get("NUTRIFORM_TEST_BIN", ROOT / ".lake/build/bin/nutriform")).resolve()
FOOD_TABLE = (
    "@\tn2000\tbase\tg\tTotal sugars\tUSDA\n"
    "us1\tExample fruit\tFruits and Fruit Juices\tfixture\t10\n"
)
PRIOR_DAY_HEADER = (
    "study\tperson\tsession\telapsed\tclock\tpre\ttrend\tcarbs\tobserved\t"
    "sleep_hours\tcontinuity\tsleep_midpoint_minutes_ago\tfitbit_efficiency\t"
    "sleep_rating\tactive_prior_day_minutes\tdim_light_melatonin_onset_minutes_ago"
)
FEEDING_HEADER = (
    "period ei sodium protein_kcal cho_kcal age weight fm ree male met rq hunger fullness "
    "ei11 later week2 bridge w7 w14 fat matsuda base_glucose base_insulin base_crp "
    "glucose insulin crp study person"
).split()


class FallbackTests(unittest.TestCase):
    def setUp(self):
        workspace = tempfile.TemporaryDirectory()
        self.addCleanup(workspace.cleanup)
        self.work = Path(workspace.name)
        self.data = self.work / "data"

    def write(self, name, contents):
        path = self.data / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(contents, encoding="utf-8")
        return path

    def invoke(self, *args):
        return subprocess.run(
            [BIN, *args],
            cwd=self.work,
            env=dict(os.environ, NUTRIFORM_DATA_ROOT=str(self.data)),
            capture_output=True,
            text=True,
            check=False,
        )

    def rejected(self, command, status, *details, partial=False):
        result = self.invoke(*command)
        self.assertEqual(result.returncode, status, result.stderr)
        if not partial:
            self.assertEqual(result.stdout, "")
        for detail in details:
            self.assertIn(str(detail), result.stderr)
        self.assertNotIn("without a diagnostic", result.stderr)
        return result

    def test_invalid_cohort_records_have_locations(self):
        for command, path in [
            (["incident-diabetes"], "incident-diabetes/diabetes.tsv"),
            (["ir", "causal", "crossover"], "causal-crossover/panel.tsv"),
            (["ir", "mediation", "ward"], "mediation-ward/panel.tsv"),
        ]:
            with self.subTest(path=path):
                file = self.write("build/" + path, "WRONG_HEADER\n")
                self.rejected(command, 2, f"{file}:1:", "expected TSV header")

    def test_overlap_in_prepared_personal_panel(self):
        file = self.write("build/sensor-panel/personal.tsv",
            "study\tperson\tsession\tminute\tpre\ttrend\tcarbs\tchange\tpeak\tclock\tactivity\tsleep\tbolus\n"
            "CGMacros\t1\t1\t0\t100\t0\t50\t10\t20\t500\tNA\tNA\tNA\n"
            "CGMacros\t1\t1\t60\t100\t0\t50\t10\t20\t560\tNA\tNA\tNA\n")
        self.rejected(["personal", "glucose"], 2, f"{file}:3:", "120-minute response window")

    def test_unavailable_inputs_use_specific_diagnostics(self):
        # Keep the safety net in Main, but never accept it for a known failure.
        commands = [
            "meal-history", "sensor-panel", "incident-diabetes", "eating-behavior",
            "food export", "food find sugar", "food show missing 1", "food compare missing 1 missing 1",
            "diet optimize 1 1 1 1 1", "diet show missing 1 1", "keto 0 1", "uv -1 4",
            "check missing point 0", "reconcile 0 0", "glucose 1 5 0 5", "hall xx",
        ]
        for prefix, cases in [
            ("ir physiology", "tracer disposal fasting kinetics suppression intervention ward expansion "
             "adipose export-clamp export-peptide pancreas export-surgery calibrate"),
            ("ir causal", "effects joint transport modifiers crossover external placebo pancreas calibrate"),
            ("ir mediation", "sequential calibrate certificates joint bridge transport ward export-clamp"),
            ("logistic-certificates", "artery vascular diabetes"),
            ("personal", "glucose intake intake-certificates mass markers trajectory daily-fit calibrate pairs "
             "context prior-day repeats context-fit certificates"),
            ("personal hierarchy", "glucose glucose-parameters bands coverage calibrate repeats repeat-calibrate "
             "intake intake-certificates"),
            ("diet validate", "risk long-risk feeding-panel"),
            ("diet validate uncertainty", "points intervals adapt events lesions"),
        ]:
            commands.extend(f"{prefix} {case}" for case in cases.split())
        with ThreadPoolExecutor(max_workers=4) as pool:
            jobs = {cmd: pool.submit(self.invoke, *cmd.split()) for cmd in commands}
            for cmd, job in jobs.items():
                with self.subTest(command=cmd):
                    result = job.result()
                    self.assertIn(result.returncode, (1, 2))
                    self.assertTrue(result.stderr.strip(), "silent failure")
                    self.assertNotIn("without a diagnostic", result.stderr)
                    self.assertNotIn("unknown command", result.stderr.lower())

    def test_numeric_argument_names_the_field(self):
        self.rejected(["glucose", "25", "0", "1/0", "10"], 2,
                      "Cap", "positive denominator")

    def test_serving_diagnostics_distinguish_unknown_ids_and_invalid_amounts(self):
        path = self.write("foods/us.tsv", FOOD_TABLE)
        self.rejected(["food", "show", "us123456789", "100"], 1,
                      "us123456789", path, "nutriform food find TEXT")
        self.rejected(["food", "compare", "us1", "25", "us1", "-10"], 1,
                      "Serving size must be positive")
        result = self.invoke("food", "show", "us1", "50", "base")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stderr, "")
        self.assertIn("sugars · Total sugars | 5 g", result.stdout)

    def test_missing_food_table_names_the_expected_path(self):
        self.rejected(["food", "show", "us1", "100"], 2, self.data / "foods/us.tsv",
                      "missing packaged food data", "NUTRIFORM_DATA_ROOT")

    def test_audit_failure_after_output_names_the_line(self):
        payload = "PRIVATE_INVALID_NUTRIENT"
        path = self.write("foods/us.tsv", FOOD_TABLE + f"broken\t{payload}\n")
        result = self.rejected(["food", "export"], 1, f"{path}:3:", "invalid food record",
                               "nutrient amounts and column count", partial=True)
        self.assertIn("Example fruit", result.stdout)
        self.assertNotIn(payload, result.stderr)

    def test_malformed_food_record_differs_from_unknown_id(self):
        path = self.write("foods/us.tsv", FOOD_TABLE.replace("\t10\n", "\tinvalid\n"))
        self.rejected(["food", "show", "us1", "100"], 1,
                      f"{path}:2:", "invalid record for food us1")

    def test_malformed_history_argument_reports_position_without_its_value(self):
        payload = "95=PRIVATE_HISTORY_VALUE"
        result = self.rejected(
            ["personal", "hierarchy", "repeat", "mean", "95=12", payload, "100"],
            2, "Invalid history visit 2", "G0=RESPONSE",
        )
        self.assertNotIn(payload, result.stderr)

    def test_malformed_menu_names_the_file_and_line_without_echoing_it(self):
        payload = "PRIVATE_MENU_CONTENT"
        path = self.write("menus.txt", f"# Local menu\n{payload}\n")
        result = self.rejected(["diet", "list", "--file", path], 1, f"{path}:2:",
                               "invalid menu row", "usID=GRAMS", partial=True)
        self.assertNotIn(payload, result.stderr)

    def test_artery_scenario_reports_unsupported_duration(self):
        self.rejected(["diet", "artery", "121=1=1=1=1"], 2, "at most 120 years per period")

    def test_feeding_fit_failure_identifies_the_endpoint_and_direction(self):
        rows = [FEEDING_HEADER]
        for study, participants in (("UPF", 20), ("LCLF", 16)):
            for person in range(1, participants + 1):
                for period in (1, 2):
                    rows.append([
                        str(period), "2200", "3000", "330", "990", "40", "80", "25", "1600",
                        "0", "NA", "NA", "NA", "NA", "2200", "2200", "2200", "2200", "80",
                        "80", "NA", "3", "100", "10", "NA", "NA", "NA", "NA", study, str(person),
                    ])
        path = self.write("build/feeding/panel.tsv", "\n".join("\t".join(row) for row in rows) + "\n")
        self.rejected(["diet", "validate", "feeding-panel"], 1,
                      path, "UPF → LCLF", "fasting_HOMA", "complete measurements")

    def test_prior_day_without_covered_folds_reports_failure_on_stderr(self):
        self.write("build/sensor-panel/prior-day.tsv",
                   PRIOR_DAY_HEADER + "\nfixture\t1\t1\t600\t600\t100\t0\t50\t20\t"
                   "8\t0.9\t300\t95\t4\t60\tNA\n")
        self.rejected(["personal", "prior-day"], 2, "sleep-continuity")


if __name__ == "__main__":
    unittest.main()
