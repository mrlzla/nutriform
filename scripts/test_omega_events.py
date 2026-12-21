"""Regression checks for omega pathway studies and the survey replay."""
import math
import os
import subprocess
import tempfile
import unittest

import pandas as pd

from audit_omega_joint import replay, jackknife
from omega_event_stress import DOC, PANEL, ROOT, grouped, read, render, score
from omega_trial_stress import stress

BIN = ROOT/".lake/build/bin/nutriform"


class OmegaHeart(unittest.TestCase):
    def test_cohorts(self):
        tables = grouped()
        self.assertEqual({name:len(rows) for name,rows in tables.items()},
                         {"la-incidence":7,"la-death":9,"epa-total":13,"epa-fatal":11})
        self.assertEqual(len(tables["epa-total"]["ULSAM"]),2)
        self.assertEqual(len(tables["epa-total"]["NSHDS"]),2)
        self.assertEqual(len(tables["la-incidence"]["ARIC"]),2)
        self.assertTrue(any(se is None for _,se in tables["la-death"]["FMC"]))
        self.assertEqual(render(score()),(DOC/"omega-event-stress.csv").read_text())

    def test_rct(self):
        self.assertEqual(render(stress()),(DOC/"omega-trial-stress.csv").read_text())
        for row in stress():
            p = row["pct"]/100
            # All three LA-only estimates exceed one. Four of the other five
            # are below one and the printed DART value is an exact tie.
            only = (1-p)**3+3*p*(1-p)**2
            mixed = (1-p)**4+4*p*(1-p)**3
            self.assertAlmostEqual(float(row["p_both_directions"]),only*mixed,places=7)

    def test_trial_subgroups(self):
        from omega_subgroups import sensitivity
        self.assertEqual(render(sensitivity()),(DOC/"omega-subgroups.csv").read_text())
        official = list(stress())
        for row in sensitivity():
            if row["panel"]=="fig-J":
                self.assertAlmostEqual(float(row["only_ratio"]),1.33,places=2)
                self.assertEqual(row["probability_both_majorities"],
                                 official[row["pct"]//5]["p_both_directions"])

    def test_offline_report(self):
        from omega_heart_report import build
        html = build()
        self.assertEqual(html,(DOC/"omega-heart.html").read_text())
        self.assertNotIn("__DATA__",html)
        self.assertNotIn("<script src=",html)

    def test_archive(self):
        ledger = read(DOC/"omega-joint.csv")
        self.assertEqual(len(ledger),120)
        for r in ledger:
            self.assertNotIn(r["excluded"],r["training"].split("|"))
            self.assertTrue(math.isfinite(float(r["mse"])))
            if r["sample"]=="day1":
                self.assertEqual(int(r["n_train"])+int(r["n_test"]),3372)
                self.assertEqual(int(r["events_train"])+int(r["events_test"]),38)
            if r["target"]=="log_epa":
                self.assertNotIn(r["model"],["epa","ara_epa"])
            else:
                self.assertTrue(0<=float(r["auc"])<=1)

    @unittest.skipUnless(BIN.is_file(),"build nutriform")
    def test_release(self):
        for mode in ("omega-events","omega-trials"):
            result = subprocess.check_output([BIN,"claims","reliability",mode],cwd=ROOT)
            self.assertEqual(result,(DOC/f"{mode}.csv").read_bytes())
        with tempfile.TemporaryDirectory() as tmp:
            out = subprocess.run([BIN,"claims","reliability","omega-joint"],cwd=ROOT,
                env={**os.environ,"NUTRIFORM_DATA_ROOT":tmp},capture_output=True,text=True)
            self.assertEqual(out.returncode,2)
            self.assertIn("prepare-omega-joint",out.stderr)

    @unittest.skipUnless(PANEL.exists() and BIN.exists(),"prepare-omega-joint and build")
    def test_participant_replay(self):
        result = subprocess.check_output([BIN,"claims","reliability","omega-joint"],cwd=ROOT)
        self.assertEqual(result,(DOC/"omega-joint.csv").read_bytes())
        panel = pd.read_table(PANEL)
        replay(panel)
        rebuilt = pd.DataFrame(jackknife(panel)).astype({"estimate":float,"delete_psu_se":float})
        pd.testing.assert_frame_equal(rebuilt,pd.read_csv(DOC/"omega-joint-uncertainty.csv"),
                                      atol=1e-6,rtol=1e-5)
