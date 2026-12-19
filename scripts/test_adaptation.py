"""Independent cohort arithmetic, calibration and executable checks."""
import csv
from collections import defaultdict
from pathlib import Path
from statistics import mean
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"


def file(key):
    return ROOT / "docs" / f"adaptation-{key}.csv"


def read(key):
    with file(key).open() as f:
        return list(csv.DictReader(f))


def exe(*args, expected=0):
    proc = subprocess.run([BIN, "diet", *args], cwd=ROOT, capture_output=True, text=True)
    if proc.returncode != expected:
        raise AssertionError((args, proc.returncode, proc.stderr))
    return proc.stdout


def energy(days, intake):
    # Reconstruct the UPF perturbations independently from the overfeeding table.
    fat_share = (389*56/9300)/4.7
    rest_target = (79 - 4.7*(3.2*fat_share+22*(1-fat_share)))*intake/1000
    activity_target = (554-79-136-47)*intake/1000
    mass = rest = activity = 0.
    for _ in range(days):
        rest += (rest_target-rest)/7
        activity += (activity_target-activity)/7
        maintenance = mass*(3.2*fat_share+22*(1-fat_share)+10)
        mass += (.864*intake - maintenance - rest - activity)/(1100+8200*fat_share)
    return mass, mass*fat_share


class AdaptationTests(unittest.TestCase):
    def test_scoring(self):
        rows = read("rows")
        summary = read("scores")
        self.assertEqual(len(summary), 34)
        self.assertEqual({r["module"] for r in rows}, {s["module"] for s in summary})
        self.assertEqual(sum(r["split"] == "test" for r in rows), 107)
        for s in summary:
            group = defaultdict(list)
            trained = set()
            for r in rows:
                if r["module"] != s["module"]:
                    continue
                self.assertLessEqual(float(r["low"]), float(r["model"]))
                self.assertGreaterEqual(float(r["high"]), float(r["model"]))
                if r["split"] == "test":
                    group[r["study"]].append(r)
                else:
                    trained.add(r["study"])
            self.assertTrue(trained and trained.isdisjoint(group))
            self.assertEqual(len(group), int(s["n_groups"]))
            losses = {}
            for key in ["baseline", "model"]:
                losses[key] = [mean(abs(float(r[key])-float(r["observed"])) for r in entries)
                               for entries in group.values()]
                self.assertAlmostEqual(mean(losses[key]), float(s[key+"_mae"]), delta=2e-6)
            self.assertEqual(sum(y < x - 1e-6 for x, y in zip(losses["baseline"], losses["model"])),
                             int(s["wins"]), s["module"])

    def test_transfers(self):
        rows = [r for r in read("rows") if r["split"] == "test"]
        def first(key):
            return float(next(r["model"] for r in rows if r["module"] == key))
        def check(key, value):
            self.assertAlmostEqual(first(key), value, delta=1e-6)

        for label, days, intake in [("Hamano 2024", 7, 813.5), ("UPDATE 2025", 56, 327.3)]:
            for fixed in [False, True]:
                outputs = energy(days, 508 if fixed else intake)
                for unit, qty in zip(["weight", "fat"], outputs):
                    key = "Adaptive expenditure in UPF trials: " + unit + (" with fixed intake" if fixed else "")
                    r = next(r for r in rows if r["module"] == key and r["study"] == label)
                    self.assertAlmostEqual(float(r["model"]), qty, delta=1e-6)
        check("Cross-lag vs zero", (.147-.102*.418)/(1-.102**2))
        check("AGE clamp CML", -2.1*(7.02-2.63)*14/(59-43))
        check("AGE clamp MG-H1", -2.1*(49.67-13.44)*14/(344-253))
        check("Training and lipid-supported respiratory capacity", 45*(42/70)/(56/84))
        check("Detraining and retained muscle ATP capacity", 100*.914**21)
        x = [100*v/96.3 for v in [13.5, 7.9]]
        y = [100*(v/127-1) for v in [184.1, 152.9]]
        check("Fasting ghrelin", 3.5*sum(a*b for a,b in zip(x,y))/sum(a*a for a in x))
        self.assertEqual(len(read("comparators")), 7)

    @unittest.skipUnless(BIN.exists(), "Build the CLI before checking exports")
    def test_exports(self):
        for arg, key in [("csv", "scores"), ("rows", "rows"), ("comparators", "comparators")]:
            self.assertEqual(exe("validate", "adaptation", arg), file(key).read_text())

    @unittest.skipUnless(BIN.exists(), "Build the CLI before checking scenarios")
    def test_scenarios(self):
        for command, expected in [
            ("energy 56 508", "2.8409 kg"),
            ("protein 12 2000 15", "0.0000 kg"),
            ("appetite 5 30 60", "PYY fasting"),
            ("mitochondria 42 21", "40.5000%"),
            ("heat 65 10", "0.310000"),
            ("surface cml 100 0.2 0.2 10 0.6 2", "0.2240 mg"),
            ("feedback 1 0", "0.1055")]:
            self.assertIn(expected, exe("adapt", *command.split()))
        for command in ["heat 180 5", "feedback 1 ?", "mitochondria 8 100000",
                        "protein 0 1700 12", "surface cml 20 1.1 0 10 0.6 2"]:
            exe("adapt", *command.split(), expected=2)
