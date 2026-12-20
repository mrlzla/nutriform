import csv
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT/".lake/build/bin/nutriform"
PANEL = ROOT/"data/build/sensor-panel/personal.tsv"
ARCHIVE = ROOT/"docs/glucose-update-certificates.csv"


class RecursiveUpdates(unittest.TestCase):
    def test_archived_bounds(self):
        rows = list(csv.DictReader(ARCHIVE.open()))
        self.assertEqual(len(rows), 8)
        self.assertEqual(sum(int(r["updates"]) for r in rows), 16184)
        # Relative tolerance 1e-9, stored in units of 1e-18.
        self.assertTrue(all(int(r["largest_gap_1e18"]) <= 10**9 for r in rows))

    @unittest.skipUnless(PANEL.exists() and BIN.exists(), "prepare the sensor panel and build")
    def test_replay(self):
        out = subprocess.run([BIN, "personal", "update-certificates"], capture_output=True,
                             text=True, check=True)
        self.assertEqual(out.stdout, ARCHIVE.read_text())
