from fractions import Fraction as Q
import unittest

from selection_audit import DOC, preserve, render


class MissingReports(unittest.TestCase):
    def test_strict_majority(self):
        self.assertIsNone(preserve([1,-1],20,0))
        self.assertEqual(preserve([1,1,1],20,1),Q(4,5)**3)
        self.assertEqual(preserve([-1,-1],20,2),0)
        self.assertEqual(preserve([-1,-1,0],20,0),Q(4,5)**2)
        self.assertEqual(preserve([1,1,1,-1,0],0,1),0)

    def test_replay(self):
        self.assertEqual(render(),(DOC/"expanded-missing.csv").read_text())
