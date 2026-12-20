import unittest
from xml.etree import ElementTree

from tissue_ranges import FIGURE, PANELS, rows, draw


class RangeChecks(unittest.TestCase):
    def test_graph(self):
        svg = draw()
        self.assertEqual(svg, FIGURE.read_text())
        self.assertEqual(len(ElementTree.fromstring(svg).findall(".//{*}circle")),23)

    def test_spans(self):
        data = rows()
        self.assertEqual(len(data),44)
        for grid, count in [("primary",9),("wide",17)]:
            for target, _, ticks in PANELS:
                d = [r for r in data if r["target"]==target and r["grid"]==grid]
                n, near, all_rates = {"minCap":(12,0,0),"maxArc":(6,1,3),"macrophageArc":(4,0,0)}[target]
                self.assertEqual(len(d),n)
                for r in d:
                    self.assertEqual(int(r["grid_count"]),count)
                    if target=="minCap":
                        self.assertEqual(int(r["plausible_count"]),count)
                    vals = [float(r[c]) for c in ("grid_lo","plausible_lo","plausible_hi","grid_hi")]
                    self.assertEqual(vals,sorted(vals))
                    if grid=="primary":
                        self.assertTrue(all(ticks[0]<=v<=ticks[-1] for v in vals+[float(r["observed"])]))
                for key, expected in [("plausible",near),("grid",all_rates)]:
                    self.assertEqual(sum(float(r[key+"_lo"])<=float(r["observed"])<=float(r[key+"_hi"])
                                         for r in d),expected)
