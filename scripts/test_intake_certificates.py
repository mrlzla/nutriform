"""Aggregate certificate bounds for held-out daily food intake."""
import csv
from decimal import Decimal
from io import StringIO
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
PANEL = ROOT / "data/build/feeding/personal-intake.tsv"
BIN = ROOT / ".lake/build/bin/nutriform"
TABLES = {
    "personal": ("personal-intake-certificates.csv", ["personal", "intake-certificates"]),
    "hierarchy": ("hier-intake-certificates.csv", ["personal", "hierarchy", "intake-certificates"]),
}


class IntakeCertificates(unittest.TestCase):
    def check_replay(self, name, rows, counts):
        self.assertEqual(len(rows), 2)
        self.assertEqual({(r["train"], r["test"]) for r in rows}, {("UPF", "LCLF"), ("LCLF", "UPF")})
        for row in rows:
            days = counts[row["test"]]
            self.assertEqual(int(row["measured_days"]), days)
            if name == "personal":
                self.assertEqual(int(row["food_systems"]), days)
                self.assertEqual(int(row["rating_systems"]), days)
                self.assertEqual(int(row["systems"]), 2 * days)
                fields = ["food_max_coefficient_error_bound", "rating_max_coefficient_error_bound"]
            else:
                fields = ["center_max_absolute_error_bound", "sd_max_absolute_error_bound"]
            for field in fields:
                self.assertTrue(0 <= Decimal(row[field]) <= Decimal("1e-8"), (row["test"], field))

    def test_archives(self):
        for name, (path, _) in TABLES.items():
            with (ROOT / "docs" / path).open() as fp:
                self.check_replay(name, list(csv.DictReader(fp)), {"LCLF": 447, "UPF": 560})

    @unittest.skipUnless(PANEL.exists() and BIN.exists(), "Prepare intake panel and build Lean")
    def test_excluded_study_replay(self):
        with PANEL.open() as fp:
            days = list(csv.DictReader(fp, delimiter="\t"))
        counts = {study: sum(r["study"] == study and r["kcal"] != "NA" for r in days)
                  for study in ("UPF", "LCLF")}
        self.assertEqual(counts, {"LCLF": 447, "UPF": 560})
        for name, (_, args) in TABLES.items():
            with self.subTest(model=name):
                output = subprocess.check_output([BIN, *args], cwd=ROOT, text=True)
                self.check_replay(name, list(csv.DictReader(StringIO(output))), counts)
