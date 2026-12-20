import unittest

from mediation_power import plan


class ReplicationSize(unittest.TestCase):
    def test_documented_totals(self):
        # docs/MEDIATION_PLAN.md quotes these totals.
        d = plan()
        self.assertEqual(list(d.study), ["Bath"]*3)
        self.assertEqual(list(d.total_needed), [306, 341, 1428])
        self.assertTrue((d.total_needed > 9*d.existing_n).all())
