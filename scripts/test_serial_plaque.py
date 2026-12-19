"""Audit published scores using an independent QR/SVD calculation on the exported inputs."""
import csv
from fractions import Fraction
from pathlib import Path
import subprocess
import unittest

try:
    import numpy as np
except ImportError:
    np = None

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"
INPUT = ROOT / "docs/serial-plaque-inputs.csv"
OUTPUT = ROOT / "docs/serial-plaque-predictions.csv"
HOLD = {"PACMAN-AMI", "HUYGENS"}
SCALE = {"PAV-pp": 10, "minFCT-um": 50, "maxArc-deg": 60, "maxLCBI4mm": 100}


def load(path):
    with path.open() as f:
        return list(csv.DictReader(f))


def inputs():
    rows = load(INPUT)
    for x in rows:
        for name in ("initial", "change", "apo0", "apo1", "ldl0", "ldl1"):
            x[name] = float(x[name])
        x["t"] = float(Fraction(x["years_exact"]))
    return rows


def vector(x, rule, caps):
    v = [1., x["t"], x["initial"]/SCALE[x["endpoint"]]]
    pre = v + [x["ldl0"]/40]
    both = pre + [x["apo0"]/30]
    ldl = pre + [x["ldl1"]/40]
    ach = ldl + [x["apo1"]/30]
    serial = ach + [x["apo0"]/30]
    if rule.endswith("Cap"):
        return (both if rule.startswith("start") else serial) + [caps[x["study"], x["group"]]/50]
    return {"mean": [1.], "scan": v, "startLDL": pre, "startBoth": both, "serialLDL": ldl,
            "addAchievedB": ach, "serialBoth": serial}[rule]


class SerialPlaqueTests(unittest.TestCase):
    @unittest.skipUnless(BIN.exists(), "Build the CLI before testing exports")
    def test_exports(self):
        for arg, file in (("inputs", INPUT), ("csv", OUTPUT)):
            out = subprocess.check_output([BIN, "diet", "validate", "serial-plaque", arg], text=True)
            self.assertEqual(out, file.read_text())

    def test_coverage(self):
        data = inputs()
        self.assertEqual(len(data), len({(x["study"],x["group"],x["endpoint"]) for x in data}))
        scores = load(OUTPUT)
        self.assertEqual({x["study"] for x in scores if x["panel"] == "excluded"}, HOLD)
        for endpoint in SCALE:
            cases = {(x["study"],x["group"]) for x in data
                     if x["study"] != "OPTIMAL" and x["endpoint"] == endpoint}
            for rule in ("serialBoth", "serialLDL", "mean"):
                preds = [(x["study"],x["group"]) for x in scores if x["panel"] == "rotation"
                         and x["endpoint"] == endpoint and x["rule"] == rule]
                self.assertCountEqual(preds, cases)

    @unittest.skipIf(np is None, "Independent numerical cross-check requires NumPy")
    def test_recompute(self):
        data = inputs()
        caps = {(x["study"],x["group"]): x["initial"] for x in data if x["endpoint"] == "minFCT-um"}
        pairs = {}
        for x in data:
            if x["endpoint"] == "PAV-pp" and x["study"] not in (
                    "TRUTH", "YELLOW-II", "OPTIMAL", "ASTEROID"):
                pairs.setdefault(x["study"], []).append(x)
        self.assertEqual(len(pairs), 8)
        rows = load(OUTPUT)
        errors = {}
        for z in rows:
            panel, rule, site, e = (z[k] for k in ("panel","rule","study","endpoint"))
            omitted = {site} if panel in ("rotation","capToPAV","contrastRotation","optimal") else HOLD
            self.assertIn(site, omitted)
            if panel.startswith("contrast"):
                def xy(pair):
                    a, b = pair
                    db = b["apo1"]-a["apo1"]
                    delta = db-b["apo0"]+a["apo0"]
                    feat = {"achievedB":db, "deltaB":delta, "deltaBYears":delta*(a["t"]+b["t"])/2,
                            "deltaLDL":b["ldl1"]-a["ldl1"]-b["ldl0"]+a["ldl0"]}[rule]
                    return feat, b["change"]-a["change"]
                x, y = np.array([xy(v) for k,v in pairs.items() if k not in omitted]).T
                t, observed = xy(pairs[site])
                pred = t * (x@y)/(x@x)
            else:
                if panel == "omitFocal":
                    omitted = omitted | {"JAPAN-ACS"}
                if panel == "meanOnly":
                    omitted = omitted | {"SATURN","PRECISE-IVUS"}
                segment = [x for x in data if x["endpoint"] == e]
                train = [x for x in segment if x["study"] not in omitted | {"OPTIMAL"}
                         and (panel != "capToPAV" or (x["study"],x["group"]) in caps)]
                test, = [x for x in segment if x["study"] == site and x["group"] == z["group"]]
                observed = test["change"]
                X = np.array([vector(x, rule, caps) for x in train])
                y = np.array([x["change"] for x in train])
                sites = [x["study"] for x in train]
                root_w = np.array([sites.count(s)**(-0.5) for s in sites])
                penalty = {"ridge0.1":0.1,"ridge10":10}.get(panel,1)
                k = X.shape[1]-1
                aug = np.vstack((X*root_w[:,None], np.eye(k+1)[1:]*np.sqrt(penalty)))
                coef = np.linalg.lstsq(aug, np.r_[y*root_w, np.zeros(k)], rcond=None)[0]
                pred = np.dot(coef, vector(test,rule,caps))
            self.assertAlmostEqual(observed, float(z["observed"]), places=7)
            self.assertLessEqual(abs(pred-float(z["predicted"])), 0.00005001, z)
            err = abs(pred-observed)
            self.assertLessEqual(abs(err-float(z["absolute_error"])), 0.00005001)
            errors.setdefault((panel,e,rule), {}).setdefault(site, []).append(err)
        for z in rows:
            groups = errors[z["panel"],z["endpoint"],z["rule"]]
            mae = np.mean([np.mean(group) for group in groups.values()])
            self.assertLessEqual(abs(mae-float(z["study_weighted_mae"])), 0.00005001)
