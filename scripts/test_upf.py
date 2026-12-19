"""Independent checks for the seven processing mechanisms and their study exclusions."""
import csv
from collections import defaultdict
from math import log
from pathlib import Path
from statistics import mean
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"
DOC = ROOT / "docs"


def records(name):
    with (DOC / f"upf-{name}.csv").open() as source:
        return list(csv.DictReader(source))


def cli(*args, expected=0):
    p = subprocess.run([BIN, "diet", *args], cwd=ROOT, capture_output=True, text=True)
    if p.returncode != expected:
        raise AssertionError(p.stderr)
    return p.stdout


class ProcessingTests(unittest.TestCase):
    def test_grouped_holdouts(self):
        ledger = records("rows")
        summary = records("scores")
        self.assertEqual(len(summary),23)
        self.assertEqual({s["module"] for s in ledger},{s["module"] for s in summary})
        for result in summary:
            rows = [r for r in ledger if r["module"]==result["module"]]
            groups = defaultdict(list)
            trained = {r["study"] for r in rows if r["split"]=="train"}
            for r in rows:
                if r["split"]=="test":
                    self.assertNotIn(r["study"],trained)
                    groups[r["study"]].append(r)
            self.assertEqual(len(groups),int(result["n_groups"]))
            self.assertEqual(sum(map(len,groups.values())),int(result["rows"]))
            for key in ("baseline","model"):
                loss = mean(mean(abs(float(r[key])-float(r["observed"])) for r in g)
                            for g in groups.values())
                self.assertAlmostEqual(loss,float(result[key+"_mae"]),delta=1.6e-6)

    def test_assigned_inputs(self):
        rate = mean([log(697/601),log(999/733)])/log(80/20)
        density = mean([log(733/601),log(999/697)])/log(1.6/1.2)
        r = [x for x in records("rows") if x["module"]=="Meal" and x["split"]=="test"]
        self.assertEqual(len(r),8)
        ed = [1.89/1.88,1.50/1.40,1.87/1.94,3.84/3.87,1.11/1.23,2.66/2.59,1.03/1.02,4.10/4.14]
        for x,e in zip(r,ed):
            self.assertAlmostEqual(100*((25/37)**rate*e**density-1),float(x["model"]),delta=5.1e-5)
            self.assertAlmostEqual(100*(e**density-1),float(x["baseline"]),delta=5.1e-5)

    def test_preload_and_assays(self):
        test = [r for r in records("rows") if r["split"]=="test"]
        mass = (936-mean([704,658,677,654]))/mean([396,527])
        self.assertAlmostEqual(float(next(r["model"] for r in test if r["module"]=="Satiety")),266*mass,places=6)
        bath = [25.7,19.6,18.2,16.5,18.3]
        measured = [25.4,19.9,18.7,16.8,19.0]
        k = sum(x*y for x,y in zip(bath,measured))/sum(x*x for x in bath)
        f = [r for r in test if r["module"]=="Edible polar material"]
        self.assertEqual({r["study"] for r in f},{"Garrido 1994","Prepared foods"})
        self.assertAlmostEqual(float(f[1]["model"]),.903*15*k+.097*28.3,places=6)
        self.assertAlmostEqual(float(f[-1]["model"]),.513*13.4*k+.487*8.6,places=6)
        ratio = {r["module"]:float(r["model"]) for r in test if r["module"].startswith("Urine")}
        self.assertAlmostEqual(ratio["Urine Fixed contrast"],.0196/.0147,places=6)
        self.assertAlmostEqual(ratio["Urine Daily dose"],1.25,places=6)
        self.assertAlmostEqual(ratio["Urine Cumulative dose"],1.5,places=6)

    @unittest.skipUnless(BIN.exists(),"Build the CLI before testing exports")
    def test_exports(self):
        for opt,suffix in [("csv","scores"),("rows","rows")]:
            self.assertEqual(cli("validate","upf",opt),(DOC/f"upf-{suffix}.csv").read_text())
        self.assertEqual(cli("upf","evidence"),(DOC/"upf-exposures.txt").read_text())

    @unittest.skipUnless(BIN.exists(),"Build the CLI before testing scenarios")
    def test_scenarios(self):
        self.assertIn("21.5200 mg",cli("upf","dose","ps80","100=215.2"))
        self.assertIn("unknown",cli("upf","dose","cmc","10=?","15=100"))
        self.assertIn("1.6500 mg",cli("upf","fried","150","10","0","20","1","11"))
        self.assertIn("Total including preload",cli("upf","meal","700","1.5","1.4","harder","300","100"))
        for bad in [("dose","ps80","100=-1"),("fried","150","10","0","20","2"),
                    ("meal","700","0","1.5","same"),("meal","700","1.5","1.5","soft")]:
            cli("upf",*bad,expected=2)
