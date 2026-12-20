import unittest

import pandas as pd

from mediation_papers import DATA, INPUTS, REPORT, audit


class PaperChecks(unittest.TestCase):
    def test_published_comparisons(self):
        rows = pd.read_csv(REPORT)
        self.assertEqual(len(rows),54)
        self.assertFalse(rows.duplicated(["study","group","measure"]).any())
        self.assertEqual(rows.groupby(["status","study"]).size().to_dict(), {
            ("match","Bath"):10, ("match","Breakfast"):13, ("match","Edinburgh"):11,
            ("match","Framingham"):9, ("match","UPF"):4, ("released subset","Hall"):3,
            ("definition unresolved","Edinburgh"):3, ("review","Bath"):1})
        direct = rows.status.isin(["match","review"])
        ok = (rows.paper - rows.prepared).abs() <= rows.half_print_unit + 5.1e-7
        self.assertTrue((rows.status[direct].eq("match") == ok[direct]).all())

    @unittest.skipUnless((DATA/"mediation/panel.tsv").exists(), "prepare mediation")
    def test_replay(self):
        for table in INPUTS:
            self.assertTrue((DATA/(table+".tsv")).exists(), f"Missing {table}. Run make prepare-mediation")
        self.assertEqual(audit().to_csv(index=False), REPORT.read_text())
