import unittest

import numpy as np

from paper_consistency import DOC, PANEL, TABLE, read, changes, paired, pooled, within, write


class PaperConsistency(unittest.TestCase):
    def test_rounding_and_interval_assumptions(self):
        r = dict(pre="5.39", post="5.57", change="0.17", lo="-0.32", hi="0.66")
        self.assertFalse(any(changes(r).values()))
        self.assertTrue(changes(dict(r,change="0.16"))["change_conflict"])
        asymmetric = changes(dict(r,hi="0.70"))
        self.assertTrue(asymmetric["symmetric_ci_conflict"])
        self.assertFalse(asymmetric["estimate_outside_ci"])
        with self.assertRaises(ValueError):
            changes(dict(r,hi="-1.00"))

    def test_table(self):
        result = within()
        self.assertEqual(len(result),24)
        self.assertEqual(sum(r["change_conflict"] for r in result),0)
        self.assertEqual(sum(r["estimate_outside_ci"] for r in result),1)
        self.assertEqual(sum(r["symmetric_ci_conflict"] for r in result),3)
        self.assertEqual(sum(r["baseline_homa1_conflict"]==1 for r in result),3)
        self.assertEqual(write(result),(DOC/"paper-within.csv").read_text())

    def test_lean_pooled_export(self):
        result = pooled()
        self.assertEqual(len(result),12)
        self.assertEqual(sum(r["conflict"] for r in result),3)
        self.assertEqual(write(result),(DOC/"paper-pooled.csv").read_text())

    @unittest.skipUnless(PANEL.exists(),"prepare Edinburgh")
    def test_participant_replay(self):
        self.assertEqual(write(paired()),(DOC/"paper-paired.csv").read_text())

    @unittest.skipUnless(PANEL.exists(),"prepare Edinburgh")
    def test_index_is_not_uniquely_identified(self):
        groups = {"control":"CON","carb_before_exercise":"CHO-EX","exercise_before_carb":"EX-CHO"}
        factors = np.arange(5000,9001)/1000
        compatible = np.ones(len(factors),dtype=bool)
        for group, arm in groups.items():
            people = [d for d in read(PANEL) if d["arm"]==group]
            r, = [r for r in read(TABLE) if r["arm"]==arm and r["endpoint"]=="reported_index"]
            self.assertEqual(len(people),int(r["n"]))
            for visit, col in [("0","pre"),("6","post")]:
                products = np.array([18*float(d["glucose_"+visit])*6*float(d["insulin_"+visit])
                                     for d in people])
                quicki = 1/np.log10(products[:,None]/factors)
                compatible &= quicki.mean(axis=0).round(2)==float(r[col])
                compatible &= quicki.std(axis=0,ddof=1).round(2)==float(r[col+"_sd"])
        np.testing.assert_array_equal(factors[compatible],np.arange(6753,7293)/1000)
