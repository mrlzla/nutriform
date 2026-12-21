import unittest

from prepare_expanded import ARCHIVE, DOC, DATA, SOURCES, assemble, read


class EvidenceSplit(unittest.TestCase):
    def test_rebuild(self):
        self.assertEqual(assemble(),ARCHIVE.read_text())
        d = read(ARCHIVE)
        self.assertEqual(len(d),56)
        self.assertEqual(sum(r["se"]!="NA" for r in d),37)
        before = {r["excluded_cohort"] for r in read(DOC/"claim-holdouts.csv") if r["split"]=="fixed"}
        self.assertEqual({r["cohort"] for r in d if r["role"]=="test"},before)
        self.assertEqual({r["cohort"] for r in d if r["role"]=="newtest"},
                         {"BROAD","STARS","Wongpipit","Japan-Diabetes-Prevention-Program",
                          "Foster-2010","Retterstol"})
        self.assertEqual(len({r["cohort"] for r in d}),len(d))

    def test_gate(self):
        extra = [r for s in SOURCES for r in read(DATA/f"reliability-{s}.tsv")]
        self.assertEqual(assemble(extra[::-1]),ARCHIVE.read_text())
        for change in (dict(cohort="Sydney"),dict(se="-0.1"),dict(effect="nan"),
                       dict(lo="0.5",hi="1"),dict(source=""),dict(family="unknown")):
            with self.assertRaises(ValueError):
                assemble([dict(extra[0],**change)]+extra[1:])
        geico = next(r for r in extra if r["cohort"]=="GEICO")
        with self.assertRaisesRegex(ValueError,"Reconciliation"):
            assemble([dict(geico,effect="-7")])
