"""Exercise the unified scorer and whole-diet interface on the built Lean executable."""
from pathlib import Path
import csv
import io
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"


@unittest.skipUnless(BIN.exists(), "Build nutriform before running CLI tests")
class DietTests(unittest.TestCase):
    def command(self, *args, status=0):
        proc = subprocess.run([BIN, "diet", *args], cwd=ROOT, text=True, capture_output=True)
        self.assertEqual(proc.returncode, status, proc.stderr)
        return proc.stdout

    def test_splits(self):
        rows = list(csv.DictReader(io.StringIO(self.command("validate", "rows"))))
        scores = list(csv.DictReader(io.StringIO(self.command("validate", "csv"))))
        self.assertEqual(len(scores), 24)
        self.assertEqual(len(rows), 154)
        self.assertEqual(len({(r["module"], r["endpoint"], r["study"], r["arm"]) for r in rows}), len(rows))
        for r in scores:
            self.assertNotIn(None, r)
            subset = [x for x in rows if (x["module"],x["endpoint"]) == (r["module"],r["endpoint"])]
            train = {x["study"] for x in subset if x["split"] == "train"}
            test = {x["study"] for x in subset if x["split"] == "test"}
            self.assertTrue(train and test and train.isdisjoint(test))
            self.assertEqual(len(test), int(r["test_studies"]))
            self.assertLessEqual(float(r["low_mae"]), float(r["model_mae"]))
            self.assertLessEqual(float(r["model_mae"]), float(r["high_mae"]))

    def test_rotating_validation(self):
        out = self.command("validate", "folds")
        self.assertIn("3.3653 | 2.9149", out)
        self.assertIn("6.5944 | 11.1583", out)

    def test_optimizer(self):
        out = self.command("optimize")
        self.assertIn("61 alternatives, 39 feasible, 4 undominated", out)
        self.assertIn("tofu-beans-high-oleic", out)
        self.assertIn("repeated heating and trans fat are unscored", out)
        custom = self.command("optimize","2000","60","0","20","1","--file","data/diets/example.txt")
        self.assertIn("4 alternatives, 3 feasible",custom)
        self.assertNotIn("plant |",custom)
        self.command("optimize","2000","500","0","20",status=1)
        self.command("optimize","2000","50","0","-1",status=2)

    def test_comparisons(self):
        args = ["compare", "beef-rice-butter"]
        swap = self.command(*args, "beef-rice-sunflower","2000","3")
        self.assertIn("-0.3124",swap)
        self.assertIn("-0.2297",self.command(*args,"beef-rice-high-oleic","2000","3"))
        self.assertIn("unavailable",self.command(*args,"low-carb","2000","3"))
        self.command("whey","41",status=1)
        self.assertIn("0.0611",self.command("whey","20"))

    def test_oil_processing(self):
        oil = self.command("oils","25")
        self.assertIn("Refined | 28.06 | 60.45 | 17.49 | 55.28", oil)
        self.assertIn("No process-specific LDL",oil)
        self.command("oils","0",status=2)
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/"oils.txt"
            path.write_text("a us169704=400 us171025=20\nb us169704=400 us172328=20\n")
            text = self.command("compare","a","b","2000","3","--file",str(path))
            self.assertIn("Partially hydrogenated oil requires separate trans-fat data",text)
            self.assertNotIn("LDL-C scenario",text)

    def test_ldl_audit(self):
        out = self.command("cholesterol")
        self.assertIn("Brassard 2017",out)
        self.assertIn("3.9851 / 4.5639",out)
        self.assertIn("3.3653 / 2.9149",out)

    def test_ledger(self):
        out = self.command("simulate","low-carb","2000","3","200","0.1","0.2","50")
        days = [r for r in out.splitlines() if r[:1].isdigit()]
        self.assertEqual(len(days),3)
        self.assertTrue(all(r.endswith(" | 0.0000") for r in days))
        self.command("simulate","low-carb","2000","1","0","1.1","0",status=2)

    def test_reject_invalid_custom(self):
        with tempfile.TemporaryDirectory() as tmp:
            file = Path(tmp)/"bad.txt"
            for data in ("missing us99999999=45","bad us169704=-5","same us169704=1\nsame us169704=2"):
                file.write_text(data)
                self.command("list","--file",str(file),status=1)
