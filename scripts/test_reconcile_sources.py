import csv
import unittest
from xml.etree import ElementTree as ET
from reconcile_sources import LEDGER, ci, table, row


class SourceGate(unittest.TestCase):
    def test_conflicts(self):
        with LEDGER.open() as file:
            data = list(csv.DictReader(file))
        self.assertEqual(len(data),39)
        self.assertEqual({(r["cohort"],r["field"]) for r in data if r["status"]=="review"},
                         {("Sydney","effect"),("Wang","fasting_insulin_followup"),
                          ("Wang","fasting_insulin_baseline"),("Wang","homa_ir_followup")})

    def test_table(self):
        root = ET.fromstring('<article><table-wrap id="A"><table><thead>Week 6</thead>'
                             '<tbody><tr><td>LDL</td><td>−2.0 (−3 to −1)</td></tr></tbody>'
                             '</table></table-wrap></article>')
        cells = table(root,"A","Week 6")
        self.assertEqual(ci(row(cells,"LDL")[1]),(-2,-3,-1))
        with self.assertRaises(ValueError):
            table(root,"A","Week 3")
        with self.assertRaises(ValueError):
            row(cells+cells,"LDL")
        with self.assertRaises(ValueError):
            ci("0.3 (1 to 2)")
