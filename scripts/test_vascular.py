"""Exercise the Lean vascular, dairy and oxidation interfaces and the study splits."""
from pathlib import Path
import csv
import io
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"


@unittest.skipUnless(BIN.exists(), "Build nutriform before running CLI tests")
class VascularTests(unittest.TestCase):
    def command(self, *args, status=0):
        p = subprocess.run([BIN, "diet", *args], cwd=ROOT, text=True, capture_output=True)
        self.assertEqual(p.returncode, status, p.stderr)
        return p.stdout

    def test_histories(self):
        text = self.command("apob", "20=100", "25=80", "40=60")
        self.assertIn("1500.0000", text)
        self.assertIn("75.0000 mg/dL", text)
        self.assertIn("1300.00 to 1700.00", text)
        for args in [("20=120",), ("20=110","20=100"), ("20=100","22=-3")]:
            self.command("apob", *args, status=2)

    def test_plaque(self):
        text = self.command("plaque", "1", "74.4", "23.6")
        self.assertIn("-50.80 mg·year/dL", text)
        self.assertIn("percentage points", text)
        path = self.command("plaque","path","40","1","1=80","0.5=60")
        self.assertIn("110.0000", path)
        self.command("plaque","path","105","1","1=80",status=2)

    def test_dairy(self):
        text = self.command("dairy","40")
        self.assertIn("-0.2048", text)
        self.assertIn("us173414", text)
        self.command("dairy","55",status=2)
        self.assertIn("8.4750",self.command("calcium","1200","80","3.9"))
        self.command("calcium","1200","5","3.9",status=2)

    def test_processing(self):
        reset = self.command("heat","4","15.4","3=180","3=185=1")
        self.assertIn("4.0000 wt% vs common rate 4.0000",reset)
        self.command("heat","4","15.4","2=185=1.5",status=2)
        self.command("heat","4","15.4","5=300",status=2)
        self.assertIn("p-anisidine",self.command("anisidine","5.11","54.30","7"))

    def test_validation(self):
        text = self.command("validate","vascular")
        for value in ("0.6080","0.2336","0.1727","20.7030","11.1828","3.0250","4.9686"):
            self.assertIn(value,text)
        scores = list(csv.DictReader(io.StringIO(self.command("validate","csv"))))
        apo = next(r for r in scores if r["module"] == "ApoB duration")
        self.assertEqual((apo["training_studies"],apo["test_studies"]),("4","3"))
        self.assertGreater(float(apo["model_mae"]),float(apo["baseline_mae"]))
