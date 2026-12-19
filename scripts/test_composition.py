"""Integration checks on the bundled tables and the Lean food reader."""
from pathlib import Path
import csv
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
TABLES = ROOT / "data/foods"
BIN = ROOT / ".lake/build/bin/nutriform"


class SourceTests(unittest.TestCase):
    def test_table_widths_keys_and_status(self):
        seen = set()
        for source, count in (("us",8286), ("uk",2887), ("jp",2478), ("au",1588)):
            columns = []
            n = 0
            with (TABLES / f"{source}.tsv").open() as stream:
                for line in stream:
                    row = line.rstrip("\n").split("\t")
                    if row[0] == "@":
                        self.assertNotIn(row[1], columns)
                        columns.append(row[1])
                    else:
                        self.assertNotIn(row[0], seen)
                        seen.add(row[0])
                        self.assertEqual(len(row), 5)
                        self.assertEqual(len(row[4].split(",")), len(columns), row[0])
                        n += 1
            self.assertEqual(n, count)
        self.assertIn("uk13-669-aubergine", seen)
        self.assertIn("uk13-669-watercress", seen)
        self.assertNotIn("uk13-669", seen)

    def test_retention_rules(self):
        with (TABLES / "retention.tsv").open() as stream:
            rows = list(csv.reader(stream, delimiter="\t"))
        self.assertEqual(len(rows), 270)
        self.assertEqual(len({r[0] for r in rows}), 270)
        terms = [v for r in rows for v in r[3].split(",")]
        self.assertEqual(len(terms), 6725)
        for t in terms:
            self.assertIn(int(t.split("=")[1]), range(101))


@unittest.skipUnless(BIN.exists(), "Build nutriform before running CLI tests")
class FoodTests(unittest.TestCase):
    def run_food(self, args, expected=0):
        proc = subprocess.run([BIN, "food", *args.split()], text=True, capture_output=True, cwd=ROOT)
        self.assertEqual(proc.returncode, expected, proc.stderr)
        return proc.stdout

    def test_catalog(self):
        self.assertIn("15249", self.run_food("audit"))
        data = self.run_food("match us169097 us169098 25")
        self.assertIn("6.4171", data)
        self.assertIn("0.5952", data)
        self.assertIn("72.8610", data)
        self.assertIn("35.5655", data)

    def test_source_controls(self):
        self.assertIn("1 µg", self.run_food("show uk14-327 100 vitamins"))
        self.assertIn("trace", self.run_food("show uk14-330 100"))
        self.assertIn("0.4 g", self.run_food("show jp07040 100 fiber"))
        self.assertIn("0.8 g", self.run_food("show auF004739 100 acid"))
        self.assertIn("27.40", self.run_food("bio auF000146 100"))
        self.assertIn("<40 mg", self.run_food("show lab50 300 vitamins"))
        self.assertIn("subtotal only", self.run_food("meal vitamins us169097 100 uk14-327 100"))

    def test_batch(self):
        cooked = self.run_food("process us169097 100 cook=270@85")
        self.assertIn("50.54 mg", cooked)
        self.assertIn("59.4588", cooked)
        self.run_food("process us169097 100 cook=1@85", 1)
        self.run_food("process us169097 100 remove-fiber=3", 1)
        self.run_food("process us169097 100 water=-100", 1)
        self.assertIn("1.4 g", self.run_food("process us169097 100 blend remove-fiber=1"))

    def test_scenarios(self):
        effects = "fiber=0.05 hesperidin=0.001 c=0.0001 fiber*hesperidin=0.0001"
        self.assertIn("interactions", self.run_food("isolate lab100 300 " + effects))
        self.assertIn("Energy residual 0", self.run_food("course lab100 300 juice 5 replace " + effects))
        self.assertIn("7.80", self.run_food("challenge"))
        self.run_food("probe lab50 300 juice c=0.01", 1)
        self.run_food("probe us169098 100 juice", 1)
        self.run_food("match jp07040 us169098 10", 1)
        self.run_food("show lab100 -1", 1)
        self.run_food("probe lab100 300 juice c=1 c=1", 1)
        self.run_food("probe lab100 300 juice fiber*c=1 c*fiber=1", 1)


if __name__ == "__main__":
    unittest.main()
