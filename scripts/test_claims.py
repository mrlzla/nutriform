"""Independent claim-layer audit of effect directions, scope and study exclusions."""
import csv
from collections import Counter
import json
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"
BIN = ROOT / ".lake/build/bin/nutriform"


def rows(file):
    with (DOC / file).open() as source:
        return list(csv.DictReader(source))


def cli(*args, expected=0):
    response = subprocess.run([BIN, "claims", *args], cwd=ROOT, capture_output=True, text=True)
    if response.returncode != expected:
        raise AssertionError(response.stderr)
    return response.stdout


class ClaimTests(unittest.TestCase):
    def test_scopes(self):
        topics = json.loads((DOC / "claims.json").read_text())
        self.assertEqual(len(topics), 7)
        catalog = [r for t in topics for r in t["records"]]
        self.assertEqual(len(catalog), 53)
        self.assertEqual(len({r["id"] for r in catalog}), len(catalog))
        for t in topics:
            self.assertTrue(t["gap"].startswith("No exact record"))
            self.assertTrue(t["tests"])
        for r in catalog:
            self.assertTrue(r["source"].startswith("https://"))
            if r["design"] == "cohort association":
                self.assertIn("observational", r["randomized"])
                self.assertIn("observational", r["clinical"])
            elif r["outcome"] != "clinical event":
                self.assertIn("cannot answer",r["clinical"])
            if "95% CI" not in r["value"]:
                self.assertIn("point estimate only",r["report"])

    def test_folds(self):
        detail = rows("claim-holdouts.csv")
        fixed = [r for r in detail if r["split"]=="fixed"]
        fit = {k for r in fixed for k in r["training_cohorts"].split(" / ")}
        test = [r["excluded_cohort"] for r in fixed]
        self.assertFalse(fit.intersection(test))
        self.assertEqual((len(fit),len(set(test)),len(test)), (13,14,14))
        estimates = {(r["family"],r["excluded_cohort"]):float(r["observed"])
                     for r in detail if r["split"]=="rotate"}
        self.assertEqual(len(estimates),27)
        for r in detail:
            ids = r["training_cohorts"].split(" / ")
            self.assertNotIn(r["excluded_cohort"],ids)
            v = [estimates[r["family"],key] for key in ids]
            null = 1 if r["unit"] in ("RR","rate ratio","ratio of means") else 0
            self.assertEqual(float(r["null"]),null)
            self.assertAlmostEqual(float(r["average"]),sum(v)/len(v),delta=1.1e-6)
            self.assertAlmostEqual(float(r["cautious"]),(sum(v)+null)/(1+len(v)),delta=1.1e-6)
        for row in rows("claim-scores.csv"):
            subset = [r for r in detail if r["family"]==row["family"] and r["split"]==row["split"]]
            self.assertEqual(len(subset),int(row["n_test"]))
            def errors(key):
                return [abs(float(r["observed"])-float(r[key])) for r in subset]
            for key in ("null","average","cautious"):
                self.assertAlmostEqual(sum(errors(key))/len(subset),float(row[key+"_mae"]),delta=1.6e-6)
            self.assertEqual(sum(a<b for a,b in zip(errors("cautious"),errors("average"))),
                             int(row["cautious_wins"]))
        self.assertEqual(Counter(r["split"] for r in detail),{"fixed":14,"rotate":27})

    @unittest.skipUnless(BIN.exists(), "Build nutriform before running CLI tests")
    def test_exports(self):
        for command,file in [(("export",),"claims.json"),(("validate","csv"),"claim-scores.csv"),
                             (("validate","rows"),"claim-holdouts.csv"),(("validate","models"),"claim-models.csv")]:
            self.assertEqual(cli(*command),(DOC/file).read_text())

    @unittest.skipUnless(BIN.exists(), "Build nutriform before running CLI tests")
    def test_edges(self):
        self.assertIn("glucose-fructose",cli("1"))
        self.assertIn("sydney-chd",cli("evaluate","2"))
        self.assertIn("reverses",cli("compare","heart"))
        self.assertIn("margin",cli("compare","keto","0.20"))
        self.assertIn("touches",cli("judge","cv-events","lower","clinical","0","0.02"))
        self.assertIn("Fewer per 1,000 · 17",cli("absolute","cv-events","100"))
        for args in [("absolute","meat-total","100"),("judge","not-in-library","lower"),
                     ("judge","kanwu","higher","report","-1"),("evaluate","8")]:
            cli(*args,expected=2)
