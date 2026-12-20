import unittest

import numpy as np

from paper_consistency import DOC, PANEL, changes, write
from paper_stress import calibration, flags, simulate_tables


class PaperStress(unittest.TestCase):
    def test_exact_reversal_weights(self):
        detail, weights = calibration()
        self.assertEqual(write(detail),(DOC/"paper-transfer.csv").read_text())
        self.assertEqual(write(weights),(DOC/"paper-reversals.csv").read_text())
        self.assertEqual({r["family"] for r in detail if r["opposite_direction"]},
                         {"sugar","sleep","heart"})
        self.assertEqual(len({r["family"] for r in detail if r["single_source"]}),9)
        self.assertEqual(weights[0]["expected_correct_directions_of_14"],11)
        self.assertEqual(weights[0]["expected_families_beating_both_of_11"],3)
        for r in weights:
            p = r["source_error_probability"]
            self.assertAlmostEqual(r["probability_any_reversal"],1-(1-p)**13,places=6)
            # Each two-source family has one strictly larger absolute difference.
            self.assertAlmostEqual(r["probability_any_direction_change"],1-(1-p)**11,places=6)
            self.assertAlmostEqual(r["probability_losing_any_original_win"],1-(1-p)**3,places=6)

    def test_vector_checks_match_decimal_checks(self):
        rng = np.random.default_rng(951)
        cells = rng.integers(-15,16,(500,5))
        cells[:,3:] = np.sort(cells[:,3:])
        core,mid = flags(cells)
        for i,row in enumerate(cells):
            r = changes(dict(zip(("pre","post","change","lo","hi"),
                                 [f"{v/100:.2f}" for v in row])))
            self.assertEqual(core[i],bool(r["change_conflict"] or r["estimate_outside_ci"]))
            self.assertEqual(mid[i],bool(r["symmetric_ci_conflict"]))

    @unittest.skipUnless(PANEL.exists(),"prepare Edinburgh")
    def test_seeded_replay(self):
        results = simulate_tables()
        self.assertEqual(write(results),(DOC/"paper-injections.csv").read_text())
        for r in results:
            self.assertEqual(r["detected"]+r["missed"],r["altered"])
            self.assertEqual(r["clean_flagged"]+r["clean_unflagged"],r["rows"]-r["altered"])
            if r["interval"]=="symmetric":
                self.assertEqual(r["clean_flagged"],0)
                if r["alteration"]=="whole_row_x10":
                    self.assertEqual(r["detected"],0)
            elif r["screen"]=="plus_midpoint":
                self.assertGreater(r["clean_flagged"],0)
