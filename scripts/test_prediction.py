"""Audit out-of-study predictions against source rows and release files."""
import csv
import math
from pathlib import Path
import subprocess
import unittest

try:
    import numpy as np
except ImportError:
    np = None

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"
DATA = ROOT / "data/build/artery"


def read(name):
    with (ROOT / f"docs/uncertainty-{name}.csv").open() as f:
        return list(csv.DictReader(f))


def split(n, seed):
    order = list(range(n))
    for i in range(n-1, 0, -1):
        seed = (48271*seed) % 2147483647
        j = seed % (i+1)
        order[i],order[j] = order[j],order[i]
    return order[n//3:],order[:n//3]


def refit(a,b):
    # Independent vectorized grid fit. Retain one loss-minimizing rate per power.
    fits = []
    for i in range(21):
        q = 1-i/20
        if q:
            rates = (b**q-a**q)/q
        else:
            keep = (a>0)&(b>0)
            rates = np.log(b[keep]/a[keep])
        k = np.unique(np.r_[0,rates[rates>0]])[:,None]
        pred = (a**q+q*k)**(1/q) if q else a*np.exp(k)
        risk = np.abs(pred-b).mean(axis=1)
        rate = max(0,np.sort(b-a)[(len(a)-1)//2]) if i==0 else k[risk.argmin(),0]
        fits.append((q,rate,risk.min()))
    best = min(fits,key=lambda f:f[2])
    def forecast(x,t):
        values = np.array([(x**q+q*t*k)**(1/q) if q else x*np.exp(t*k) for q,k,_ in fits])
        tuned = values[fits.index(best)]
        selected = values[[err <= 1.05*best[2] for _,_,err in fits]]
        root = (np.sqrt(x)+t*max(np.mean(np.sqrt(b)-np.sqrt(a)),0))**2
        prop = x*(sum(b)/sum(a))**t
        return dict(noChange=x,root=root,proportional=prop,tuned=tuned,refitRoot=values[10],
                    refitProp=values[20],near=selected.mean(axis=0),allPowers=values.mean(axis=0),
                    blend=(root+prop+tuned)/3), selected.min(axis=0), selected.max(axis=0)
    return forecast


def evaluate(model, calibration, test, rule, style):
    def bounds(data):
        x,y = data.T
        pred,lo,hi = model(x,1)
        if style != "envelope":
            lo = hi = pred[rule]
        return lo,hi,np.ones(len(x)) if style=="constant" else np.sqrt(1+x),y
    lo,hi,s,y = bounds(calibration)
    scores = np.maximum(0,np.maximum(lo-y,y-hi))/s
    q = np.sort(scores)[math.ceil(.9*(len(y)+1))-1]
    lo,hi,s,y = bounds(test)
    lo,hi = np.maximum(0,lo-q*s),hi+q*s
    miss = np.maximum(0,np.maximum(lo-y,y-hi))
    return q,(miss==0).mean(),(hi-lo).mean(),(hi-lo+20*miss).mean()


class PredictionTests(unittest.TestCase):
    @unittest.skipUnless(BIN.exists(),"Build nutriform before running CLI tests")
    def test_release(self):
        for mode,suffix in [("points","points.csv"),("intervals","intervals.csv"),("adapt","adapt.csv"),
                            ("tissue","tissue.txt"),("tissue-csv","tissue.csv"),("lesions","lesions.txt"),
                            ("turnover","turnover.txt"),("events","events.txt")]:
            if mode in ("points","intervals","adapt","lesions","events") and not (DATA/"balanced1.tsv").exists():
                continue
            with self.subTest(mode=mode):
                result = subprocess.check_output([BIN,"diet","validate","uncertainty",mode],cwd=ROOT,text=True)
                self.assertEqual(result,(ROOT/f"docs/uncertainty-{suffix}").read_text())

    def test_tissue(self):
        raw = read("tissue")
        self.assertEqual(len(raw),44)
        for r in raw:
            self.assertLessEqual(float(r["grid_lo"]),float(r["ensemble_mean"]))
            self.assertGreaterEqual(float(r["grid_hi"]),float(r["ensemble_mean"]))
            self.assertLessEqual(float(r["plausible_lo"]),float(r["plausible_mean"]))
            self.assertGreaterEqual(float(r["plausible_hi"]),float(r["plausible_mean"]))
            if r["target"]=="macrophageArc":
                self.assertEqual(r["residual_envelope_lo"],"NA")
                self.assertEqual(r["loo_count"],"0")
            else:
                self.assertNotIn(r["study"],["Harbin","YELLOW-II","EASY-FIT"])
                self.assertEqual(r["loo_count"],"3")

    @unittest.skipUnless(np is not None and (DATA/"balanced1.tsv").exists(),"Prepare cohort files and install NumPy")
    def test_external_results(self):
        points,intervals,adapt = read("points"),read("intervals"),read("adapt")
        self.assertEqual((len(points),len(intervals),len(adapt)),(288,1520,760))
        for name,other in (("Gong","NOCTx"),("NOCTx","Gong")):
            for j,assay in [(0,"volume"),(2,"Agatston")]:
                load = lambda file: np.loadtxt(DATA/(file.lower()+".tsv"))[:,j:j+2]
                train,target = load(name),load(other)
                full = refit(*train.T)
                for r in points:
                    if (r["train"],r["assay"],r["panel"])!=(name,assay,"all"):
                        continue
                    t = float(r["years"])
                    x,y = load({.25:"month3",.5:"month6",1:other,2:"year2",3:"year3"}[t]).T
                    preds,lo,hi = full(x,t)
                    self.assertAlmostEqual(float(r["mae"]),np.abs(preds[r["rule"]]-y).mean(),places=6)
                    self.assertAlmostEqual(float(r["rangeHit"]),((lo<=y)&(y<=hi)).mean(),places=6)
                f,c = split(len(train),624)
                h,l = split(len(target),10624)
                self.assertFalse(set(h)&set(l))
                self.assertFalse(set(f)&set(c))
                model = refit(*train[f].T)
                for r in intervals:
                    if (r["train"],r["assay"],r["panel"],r["seed"])!=(name,assay,"all","624"):
                        continue
                    metrics = evaluate(model, train[c], target, r["rule"],r["style"])
                    for key,v in zip(["cutoff","coverage","width","intervalScore"],metrics):
                        self.assertAlmostEqual(float(r[key]),v,places=6)
                for r in adapt:
                    if (r["train"],r["assay"],r["seed"])!=(name,assay,"624"):
                        continue
                    for prefix,cal in (("source",train[c]),("local",target[l])):
                        metrics = evaluate(model,cal,target[h],r["rule"],r["style"])
                        for key,v in zip(["Coverage","Width","Score"],metrics[1:]):
                            self.assertAlmostEqual(float(r[prefix+key]),v,places=6)
