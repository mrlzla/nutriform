import csv
import subprocess
import unittest
from pathlib import Path

import numpy as np
import pandas as pd

from mediation_screen import ARCHIVE, KEY, OUT, adjust, schedule, screen

BIN = Path(__file__).resolve().parents[1]/".lake/build/bin/nutriform"
BOUNDS = Path(__file__).resolve().parents[1]/"docs/mediation-screen-bounds.csv"


class Multiplicity(unittest.TestCase):
    def test_archived_family(self):
        d = pd.read_csv(ARCHIVE)
        self.assertEqual(len(d), 94)
        self.assertEqual(set(map(tuple, d[KEY].values)), set(map(tuple, schedule()[KEY].values)))
        self.assertEqual((d.tips_below_030.sum(), d.no_overlap.sum(), d.timing_flag.sum()), (68,5,4))
        for prefix, counts in [("", (8,0,2)), ("hc3_", (5,0,1))]:
            p = d[prefix+"p_joint"].to_numpy()
            np.testing.assert_array_equal(p, np.maximum(d[prefix+"p_a"], d[prefix+"p_b"]))
            order = np.argsort(p)
            rank = np.arange(1, len(p)+1)
            for method, multiplier in [("bh", 1), ("by", sum(1/rank))]:
                upper = np.minimum(1, p[order]*len(p)*multiplier/rank)
                adjusted = np.minimum.accumulate(upper[::-1])[::-1]
                np.testing.assert_allclose(d[prefix+method+"_adjusted"].to_numpy()[order],
                                           adjusted, rtol=2e-10)
            self.assertEqual(tuple((d[prefix+k] <= .05).sum()
                                   for k in ("p_joint","by_adjusted","bh_adjusted")), counts)

    def test_incomplete_family(self):
        for p in ([.1]*93, [.1]*93+[np.nan], [.1]*93+[-.1]):
            with self.assertRaises(ValueError):
                adjust(p)

    def test_archived_p_value_bounds(self):
        rows = list(csv.DictReader(BOUNDS.open()))
        self.assertEqual(len(rows), 4*94)
        # Tolerance 1e-13, stored in units of 1e-18.
        self.assertTrue(all(int(r["error_1e18"]) <= 10**5 for r in rows))

    @unittest.skipUnless((OUT/"panel.tsv").exists() and BIN.exists(), "prepare mediation panel and build")
    def test_lean_bounds(self):
        out = subprocess.run([BIN,"ir","mediation","screen-bounds"], capture_output=True, text=True, check=True)
        self.assertEqual(out.stdout, BOUNDS.read_text())

    @unittest.skipUnless((OUT/"panel.tsv").exists() and BIN.exists(), "prepare mediation panel and build")
    def test_lean_archive(self):
        # The Lean screen produces the archived table byte for byte.
        out = subprocess.run([BIN,"ir","mediation","screen"], capture_output=True, text=True, check=True)
        self.assertEqual(out.stdout, ARCHIVE.read_text())

    @unittest.skipUnless((OUT/"panel.tsv").exists(), "prepare mediation panel")
    def test_refit(self):
        # SciPy and NumPy repeat the Lean screen independently.
        d = pd.read_table(OUT/"panel.tsv")
        pd.testing.assert_frame_equal(screen(d), pd.read_csv(ARCHIVE), check_dtype=False,
                                      rtol=1e-8, atol=1e-12)
        with self.assertRaises(ValueError):
            screen(pd.concat([d, d.iloc[:1]]))
