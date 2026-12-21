import csv
import unittest

import pandas as pd

from physiology_audit import PANEL, REPORT, food_checks, render, summarize


class PhysiologyAudit(unittest.TestCase):
    def test_accounting_separates_composition_bounds_and_atwater_assumptions(self):
        frame = pd.DataFrame(dict(mass=[200, 200], water=[120, 201], edwater=[70, 50],
                                  ei=[300, 300.75], protein_kcal=[50, 50], cho_kcal=[190, 190],
                                  fat_kcal=[60, 60], protgram=[12, 12], chogram=[40, 40], fatgram=[7, 7]))
        checks = {name: (evidence, list(residual), rule, tolerance)
                  for name, evidence, _, residual, rule, tolerance in food_checks(frame)}
        self.assertEqual(checks["water_within_total_mass"], ("composition_bound", [80, -1], "below", .01))
        self.assertEqual(checks["dry_mass_reported_macros"][1], [21, -60])
        self.assertEqual(checks["macro_energy_sum"], ("food_accounting", [0, .75], "absolute", 1))
        self.assertEqual(checks["energy_from_reported_macros_atwater"],
                         ("atwater_screen", [29, 29.75], "absolute", 1))

    def test_participant_weighting_missingness_and_flag_tolerance(self):
        row = summarize("trial", "diet", "day", "test", "screen", "g/day", [1, 1, 2, 3],
                        [-1, -.02, 2, float("nan")], "below", .02)
        self.assertEqual((row["available"], row["used"], row["n_people"], row["flags"]), (4, 3, 2, 1))
        self.assertEqual((row["mean"], row["se_people"]), ("0.745", "1.255"))
        energy = summarize("trial", "diet", "day", "balance", "independent", "kcal/day", [1], [-30])
        self.assertEqual(energy["flags"], "")

    def test_packaged_aggregates(self):
        with REPORT.open(newline="") as handle:
            records = {(r["study"], r["diet"], r["check"]): r for r in csv.DictReader(handle)}
        self.assertEqual(len(records), 54)
        self.assertEqual(records["UPF", "PROC", "dry_mass_atwater_macro_equivalents"]["flags"], "37")
        self.assertEqual(records["LCLF", "LF", "chamber_balance"]["used"], "30")
        self.assertEqual(records["UPF", "UNPROC", "period_closure_gap"]["mean"], "381.906")
        self.assertEqual(records["UPF", "UNPROC", "period_closure_gap"]["used"], "18")
        self.assertTrue(all(r["flags"] == "0" for r in records.values()
                            if r["evidence"] in ("composition_bound", "shared_source_identity")))

    @unittest.skipUnless(PANEL.is_file(), "prepare the feeding physiology audit TSV")
    def test_participant_replay(self):
        self.assertEqual(render(pd.read_table(PANEL)), REPORT.read_text())
