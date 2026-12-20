"""Replay the Lean reports via normal conditioning on each covariance matrix."""
import csv
from functools import lru_cache
from itertools import product
import math
from pathlib import Path
import subprocess
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT/".lake/build/bin/nutriform"
DOC = ROOT/"docs"
SCALES = {"percentage points":10., "mg/dL":10., "mmol/L":.259, "kg":2.,
          "ratio of means":.25, "RR":.25, "rate ratio":.25}


def read(name):
    with (DOC/(name+".csv")).open(newline="") as src:
        return list(csv.DictReader(src))


@lru_cache(maxsize=16384)
def posterior(xs, p, scale):
    # Unit prior after standardization. Use Cov(Y) directly instead of
    # completing the square or reusing the Lean sufficient statistics.
    z = np.asarray(xs)/scale
    n = len(z)
    masks, log_mass, means, variances = [], [], [], []
    for mask in product([0,1],repeat=n):
        prior = p**sum(mask)*(1-p)**(n-sum(mask))
        if not prior:
            continue
        cov = np.ones((n,n))+np.diag(1+24*np.asarray(mask))
        inv = np.linalg.inv(cov)
        log_mass.append(math.log(prior)-.5*(np.linalg.slogdet(cov)[1]+z@inv@z))
        means.append((inv@z).sum())
        variances.append(1-inv.sum())
        masks.append(mask)
    weights = np.exp(np.asarray(log_mass)-max(log_mass))
    weights /= weights.sum()
    mean = weights@means
    variance = weights@(variances+np.square(means-mean))
    return scale*mean,scale*math.sqrt(variance),weights@masks


def perturb(ys, scenario, p, scale):
    if scenario=="original":
        yield 1.,ys
        return
    options = []
    for y in ys:
        changes = [-y] if scenario=="reverse" else [y-5*scale,y+5*scale]
        options.append([(1-p,y)]+[(p/len(changes),v) for v in changes])
    for combo in product(*options):
        weight = math.prod(w for w,_ in combo)
        if weight:
            yield weight,tuple(v for _,v in combo)


class Reliability(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        rows = read("claim-holdouts")
        cls.folds = {(r["split"],r["family"],r["excluded_cohort"]):r for r in rows}
        cls.sources = {(r["family"],r["excluded_cohort"]):float(r["observed"])
                       for r in rows if r["split"]=="rotate"}

    def inputs(self,r):
        ids = r["training_cohorts"].split(" / ")
        self.assertNotIn(r["excluded_cohort"],ids)
        fn = math.log if float(r["null"]) else float
        return tuple(fn(self.sources[r["family"],c]) for c in ids)

    def test_offline_explorer(self):
        from reliability_report import build
        html = build()
        self.assertEqual(html,(DOC/"reliability.html").read_text())
        self.assertNotIn("__DATA__",html)
        self.assertNotIn("<script src=",html)

    def test_external_and_rotating_fits(self):
        rows = read("reliability-rows")
        seen = set()
        for row in rows:
            fold = row["split"],row["family"],row["excluded"]
            ref = self.folds[fold]
            xs = self.inputs(ref)
            self.assertEqual(row["training"],ref["training_cohorts"])
            self.assertEqual(row["unit"],ref["unit"])
            for col in ("null","observed","average","cautious"):
                self.assertAlmostEqual(float(row[col]),float(ref[col]),delta=1.1e-6)
            pct,mult = int(row["pct"]),float(row["multiplier"])
            scale = SCALES[ref["unit"]]*mult
            self.assertAlmostEqual(float(row["scale"]),scale)
            mean,sd,wide = posterior(xs,pct/100,scale)
            y = math.exp(mean) if float(row["null"]) else mean
            self.assertAlmostEqual(y,float(row["prediction"]),delta=5e-6)
            self.assertAlmostEqual(sd,float(row["working_sd"]),delta=5e-6)
            np.testing.assert_allclose(wide,list(map(float,row["source_wide"].split(" / "))),atol=5e-6)
            seen.add((fold,pct,mult))
        self.assertEqual(seen,set(product(self.folds,range(0,21,5),[.5,1.,2.])))
        self.assertEqual(len(seen),len(rows))

    def test_weighted_losses(self):
        seen = set()
        rows = read("reliability-stress")
        fixed = [r for (split,_,_),r in self.folds.items() if split=="fixed"]
        for row in rows:
            family,scenario = row["family"],row["scenario"]
            pct,mult = int(row["pct"]),float(row["multiplier"])
            seen.add((family,scenario,pct,mult))
            group = [r for r in fixed if r["family"]==family]
            p = pct/100
            errors = np.zeros(5)
            mass = 0.
            for r in group:
                scale = SCALES[r["unit"]]
                self.assertEqual(row["unit"],r["unit"])
                null = float(r["null"])
                fn = math.exp if null else float
                for prob,xs in perturb(self.inputs(r),scenario,p,scale):
                    total = sum(map(fn,xs))
                    predictions = [null,total/len(xs),(total+null)/(len(xs)+1),
                                   fn(sum(xs)/(len(xs)+1)),fn(posterior(xs,p,scale*mult)[0])]
                    mass += prob
                    errors += prob*np.abs(np.asarray(predictions)-float(r["observed"]))
            self.assertAlmostEqual(mass,len(group))
            for col,error in zip(["null","average","cautious","regular","robust"],errors/mass,strict=True):
                self.assertAlmostEqual(float(row[col+"_mae"]),error,delta=6e-6,msg=str(row))
        self.assertEqual(seen,set(product({r["family"] for r in fixed},["original","gross","reverse"],
                                          range(0,21,5),[.5,1.,2.])))
        self.assertEqual(len(seen),len(rows))

    def test_votes_and_decisions(self):
        checks = {(r["family"],r["flip_percent"]):r for r in read("direction-stress")}
        inventory = {r["cohort"]:r for r in read("evidence-inventory")
                     if r["fixed_record_role"] in ("training","test")}
        self.assertEqual(len(inventory),27)
        rows = read("reliability-directions")
        self.assertEqual(len(rows),55)
        for row in rows:
            family = row["family"]
            ref = checks.pop((family,row["pct"]))
            direction = ref["baseline_direction"]
            self.assertEqual(row["majority"],direction)
            n = int(ref["n_cohorts"])
            self.assertEqual(int(row["training"])+int(row["excluded"]),n)
            records = [inventory[c] for f,c in self.sources if f==family]
            self.assertEqual(len(records),n)
            self.assertEqual(sum(bool(r["ci_lower"]) for r in records),int(row["intervals"]))
            stable = direction!="tie" and int(ref["loo_"+direction])==n
            agree = direction!="tie" and ref["fixed_training_direction"]==direction==ref["fixed_excluded_direction"]
            self.assertEqual(row["leave_one_stable"]=="true",stable)
            self.assertEqual(row["holdout_agreement"]=="true",agree)
            if direction=="tie":
                self.assertEqual(row["retained"],"NA")
                prob = 0
            else:
                prob = float(ref["p_preserve_baseline"])
                self.assertAlmostEqual(float(row["retained"]),prob,delta=5.1e-7)
            self.assertEqual(row["passes"]=="true",stable and agree and prob>=.90)
        self.assertFalse(checks)

    @unittest.skipUnless(BIN.exists(),"build nutriform")
    def test_lean_exports(self):
        for mode in ["directions","rows","stress"]:
            out = subprocess.check_output([BIN,"claims","reliability",mode],cwd=ROOT)
            self.assertEqual(out,(DOC/f"reliability-{mode}.csv").read_bytes())
        out = subprocess.run([BIN,"claims","reliability","bad"],capture_output=True, text=True,cwd=ROOT)
        self.assertEqual(out.returncode,2)
        self.assertIn("directions",out.stderr)
