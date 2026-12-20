"""Check the shared study designs and, when present, the cached input panels."""
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory
import unittest

import pandas as pd

from prepare_causal_panel import validate_panel
from prepare_intervention_ir import validate_meal_panel
from prepare_mediation import validate_paths
from prepare_pancreas import validate_assays, validate_clamps, validate_oxford
from study_registry import (DIRECTORY, MEDIATION_PATH, adipose_meals, joint_paths,
                            pancreas_assays, read, token, trial_design)


BUILD = DIRECTORY.parent.parent / "build"


class StudyRegistryTests(unittest.TestCase):
    def setUp(self):
        fixture = TemporaryDirectory()
        self.addCleanup(fixture.cleanup)
        self.directory = Path(fixture.name)

    def test_strict_named_schema(self):
        path = self.directory / "fixture.tsv"
        read_example = lambda: read(path.name, {"study": token, "arm": token},
                                   ("study", "arm"), self.directory)
        path.write_bytes(b"study\tarm\r\nBath\tlow\r\n")
        self.assertEqual(read_example(), [{"study": "Bath", "arm": "low"}])
        fixtures = [
            ("study\tgroup\nBath\tlow\n", "expected TSV columns"),
            ("study\tarm\n", "expected at least one data row"),
            ("study\tarm\nBath\tlow\textra\n", ":2: wrong number of columns"),
            ("study\tarm\nBath\t\n", ":2: invalid label"),
            ("study\tarm\nBath\tlow\nBath\tlow\n", ":3: duplicate key"),
        ]
        for body, message in fixtures:
            with self.subTest(message=message):
                path.write_text(body)
                with self.assertRaisesRegex(ValueError, message):
                    read_example()

    def test_trial_order_and_roster_links(self):
        for name in ("trial-arms.tsv", "trial-contrasts.tsv"):
            shutil.copyfile(DIRECTORY / name, self.directory / name)
        arms, contrasts = trial_design(self.directory)
        self.assertEqual(sum(row["people"] for row in arms), 300)
        self.assertEqual([(row["study"], row["week"], row["active"]) for row in contrasts], [
            ("Hall", 2, "low"), ("Bath", 4, "low"), ("Framingham", 20, "low"),
            ("Bath", 12, "low"), ("Bath", 4, "sugar"), ("Bath", 12, "sugar"),
            ("Framingham", 20, "moderate"),
        ])
        path = self.directory / "trial-arms.tsv"
        path.write_text(path.read_text().replace("Bath\t12\tlow\t22\t4", "Bath\t12\tlow\t22\t3"))
        with self.assertRaisesRegex(ValueError, "no matching prior roster"):
            trial_design(self.directory)

    def test_heterogeneity_is_explicit(self):
        for name in ("trial-arms.tsv", "trial-contrasts.tsv"):
            shutil.copyfile(DIRECTORY / name, self.directory / name)
        file = self.directory / "trial-contrasts.tsv"
        header, *rows = file.read_text().splitlines()
        file.write_text("\n".join([header, rows[2], *rows[:2], *rows[3:]]) + "\n")
        _, contrasts = trial_design(self.directory)
        self.assertEqual([d["study"] for d in contrasts if d["heterogeneity"]], ["Hall", "Bath"])
        file.write_text(file.read_text().replace("\t1\n", "\t0\n", 1))
        with self.assertRaisesRegex(ValueError, "heterogeneity"):
            trial_design(self.directory)

    def test_joint_schedule_references_single_mediator_paths(self):
        path = self.directory / "joint-mediation.tsv"
        shutil.copyfile(DIRECTORY / path.name, path)
        separate = pd.read_table(DIRECTORY / "mediation-paths.tsv")
        available = set(separate[list(MEDIATION_PATH)].itertuples(index=False, name=None))
        plans = joint_paths(available, self.directory)
        self.assertEqual(len(plans), 13)
        self.assertEqual(plans[0]["mediators"], ("nefa", "peptide", "insulin"))
        path.write_text(path.read_text().replace("nefa+peptide+insulin", "nefa+unknown+insulin", 1))
        with self.assertRaisesRegex(ValueError, "unregistered mediation pathway"):
            joint_paths(available, self.directory)

    def test_frozen_pancreas_pool_is_fasting_and_entry_only(self):
        path = self.directory / "pancreas-assays.tsv"
        shutil.copyfile(DIRECTORY / path.name, path)
        groups = pancreas_assays(self.directory)
        source = [group for group in groups if group["frozen_source"]]
        self.assertEqual([group["study"] for group in source], ["Bath", "UPF", "LCLF", "Luukkonen"])
        self.assertEqual(sum(group["people"] for group in source), 93)
        self.assertEqual({(group["phase"], group["interval"]) for group in source},
                         {("fasting", "entry-first")})
        path.write_text(path.read_text().replace("entry-second\t43\t0", "entry-second\t43\t1"))
        with self.assertRaisesRegex(ValueError, "invalid calibration"):
            pancreas_assays(self.directory)

    def test_adipose_cohorts_share_ordered_sampling_schedule(self):
        path = self.directory / "adipose-meals.tsv"
        shutil.copyfile(DIRECTORY / path.name, path)
        plan = adipose_meals(self.directory)
        self.assertEqual([row["study"] for row in plan], ["Cold", "Bath"])
        self.assertEqual([row["glycerol_check"] for row in plan], [False, True])
        self.assertEqual(plan[0]["minutes"], (0, 15, 30, 45, 60, 90, 120))
        path.write_text(path.read_text().replace("0+15+30", "0+30+15", 1))
        with self.assertRaisesRegex(ValueError, ":2: invalid meal grid"):
            adipose_meals(self.directory)


class CachedStudyPanels(unittest.TestCase):
    def panel(self, name):
        path = BUILD / name
        if not path.is_file():
            self.skipTest(f"cached input unavailable: {path}")
        return pd.read_table(path)

    def test_trial_panel(self):
        panel = self.panel("causal/panel.tsv")
        validate_panel(panel)
        bad = panel.copy()
        match = (bad.study == "Bath") & (bad.week == 12)
        index = bad[match].index[0]
        bad.loc[index, "person"] = 10000
        with self.assertRaisesRegex(ValueError, "missing matching assignment"):
            validate_panel(bad)

    def test_joint_mediation_panel(self):
        validate_paths(self.panel("mediation/panel.tsv"))

    def test_pancreas_panels(self):
        assays = self.panel("pancreas/assays.tsv")
        validate_assays(assays)
        with self.assertRaisesRegex(ValueError, "expected 50 records, found 49"):
            validate_assays(assays.iloc[1:])
        clamps = self.panel("pancreas/clamps.tsv")
        validate_clamps(clamps)
        bad = clamps.copy()
        bad.loc[bad.index[0], "dose_increment"] = 41
        with self.assertRaisesRegex(ValueError, "unexpected insulin dose increment"):
            validate_clamps(bad)
        validate_oxford(self.panel("pancreas/oxford-stages.tsv"),
                        self.panel("pancreas/oxford-weight.tsv"))

    def test_adipose_panel(self):
        meals = self.panel("intervention-ir/meals.tsv")
        studies = adipose_meals()
        validate_meal_panel(meals, studies)
        with self.assertRaisesRegex(ValueError, "incomplete visits"):
            validate_meal_panel(meals.iloc[1:], studies)


if __name__ == "__main__":
    unittest.main()
