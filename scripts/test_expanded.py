"""Cross-check the Lean reports against covariance conditioning and direct enumeration."""
from functools import lru_cache
from itertools import product
import math
import subprocess
import unittest

import numpy as np

from prepare_expanded import ARCHIVE, DOC, ROOT, read

BIN = ROOT/".lake/build/bin/nutriform"
RATIOS = {"mean ratio","ratio of means","rate ratio","RR"}
SCALES = {"ratio of means":.25,"rate ratio":.25,"RR":.25,"kg":2,"mg/dL":10,
          "mmol/L":.259,"percentage points":10}
LEVELS = [0,5,10,15,20]


@lru_cache(maxsize=512)
def condition(ys,ses,scale,p):
    y = np.array(ys)/scale
    logs,means,second = [],[],[]
    for mask in product((0,1),repeat=len(y)):
        count = sum(mask)
        prob = p**count*(1-p)**(len(y)-count)
        if prob==0:
            continue
        cov = np.ones((len(y),len(y)))+np.diag(1+24*np.array(mask)+(np.array(ses)/scale)**2)
        inv = np.linalg.inv(cov)
        logs.append(math.log(prob)-.5*(y@inv@y+np.linalg.slogdet(cov)[1]))
        m = (inv@y).sum()
        means.append(m)
        second.append(1-inv.sum()+m*m)
    w = np.exp(np.array(logs)-max(logs))
    w /= w.sum()
    return scale*(w@means),scale*math.sqrt(w@second-(w@means)**2)


def split(family):
    rows = [r for r in read(ARCHIVE) if r["family"]==family]
    return ([r for r in rows if r["role"] in ("training","added")],
            [r for r in rows if r["role"] in ("test","newtest")])


def working(r):
    v = float(r["effect"])
    return math.log(v) if r["unit"] in RATIOS else v


def vote(v):
    return int(2*v.count(1)>len(v))-int(2*v.count(-1)>len(v))


class ExpandedChecks(unittest.TestCase):
    def test_offline_report(self):
        from expanded_report import build
        html = build()
        self.assertEqual(html,(DOC/"expanded.html").read_text())
        self.assertNotIn("__DATA__",html)
        self.assertNotIn("<script src=",html)

    def test_scoring(self):
        results = read(DOC/"expanded-predictions.csv")
        keys = set(product([r["cohort"] for r in read(ARCHIVE) if "test" in r["role"]],LEVELS))
        for r in results:
            train,test = split(r["family"])
            excluded, = [e for e in test if e["cohort"]==r["excluded"]]
            self.assertEqual(excluded["role"],r["role"])
            self.assertEqual(r["sources"].split("|"),[s["cohort"] for s in train])
            self.assertAlmostEqual(float(r["observed"]),float(excluded["effect"]),delta=5.1e-7)
            keys.remove((r["excluded"],int(r["pct"])))
            ratio = r["unit"] in RATIOS
            for key in ["legacy","equal_spread","with_se"]:
                source = [s for s in train if key!="legacy" or s["role"]=="training"]
                se = tuple(float(s["se"]) if key=="with_se" and s["se"]!="NA" else 0 for s in source)
                m,sd = condition(tuple(map(working,source)),se,SCALES[r["unit"]],int(r["pct"])/100)
                self.assertAlmostEqual(float(r[key]),math.exp(m) if ratio else m,delta=5.1e-7)
                if key=="with_se":
                    self.assertAlmostEqual(sd,float(r["working_sd"]),delta=5.1e-7)
            values = [float(s["effect"]) for s in train]
            self.assertAlmostEqual(float(r["raw"]),np.mean(values),delta=5.1e-7)
            self.assertAlmostEqual(float(r["cautious"]),np.mean(values+[int(ratio)]),delta=5.1e-7)
        self.assertFalse(keys)

    def test_strict_majority(self):
        keys = set(product({r["family"] for r in read(ARCHIVE)},LEVELS))
        for r in read(DOC/"expanded-survival.csv"):
            train,test = split(r["family"])
            pct = int(r["pct"])
            keys.remove((r["family"],pct))
            values = [np.sign(working(x)) for x in train+test]
            d = vote(values)
            self.assertEqual(r["direction"],{1:"higher",0:"tie",-1:"lower"}[d])
            mass = 0
            for mask in product([0,1],repeat=len(values)):
                result = vote([x*(-1)**m for x,m in zip(values,mask,strict=True)])
                if d and result==d:
                    mass += pct**sum(mask)*(100-pct)**(len(mask)-sum(mask))
            total = 100**len(values)
            if d:
                self.assertAlmostEqual(float(r["retained"]),mass/total,delta=5.1e-10)
            else:
                self.assertEqual(r["retained"],"NA")
            loo = d!=0 and all(vote(values[:i]+values[i+1:])==d for i in range(len(values)))
            z = int(r["family"] in {"sugar","sleep","heart","walking","lifestyle"})
            ok = d!=0 and all(d*working(e)>0 for e in test) and sum(float(e["effect"])-z for e in train)*d>0
            self.assertEqual(r["one_more_opposite"]=="true",d!=0 and vote(values+[-d])==d)
            self.assertEqual(r["passes"]=="true",loo and ok and 10*mass>=9*total)
        self.assertFalse(keys)

    def test_selection(self):
        cases = read(DOC/"expanded-selection.csv")
        self.assertEqual(len(cases),132)
        for r in cases:
            train,test = split(r["family"])
            k = int(r["relative_probability"])
            mode = r["publication_favors"]
            x = np.array(list(map(working,train)))
            clear = [abs(v)>1.96*float(a["se"]) if a["se"]!="NA" else mode=="clear_or_missing"
                     for v,a in zip(x,train,strict=True)]
            selected = {"aligned":x*x.mean()>0,"opposite":x*x.mean()<0}.get(mode,clear)
            y = np.average(x,weights=np.where(selected,1,k))
            if r["unit"] in RATIOS:
                y = math.exp(y)
            self.assertAlmostEqual(y,float(r["weighted_estimate"]),delta=5.1e-7)
            self.assertAlmostEqual(np.mean([abs(y-float(t["effect"])) for t in test]),
                                   float(r["excluded_mae"]),delta=5.1e-7)

    @unittest.skipUnless(BIN.is_file(),"build nutriform")
    def test_lean_exports(self):
        for mode,filename in [("expanded","predictions"),("survival","survival"),("selection","selection")]:
            result = subprocess.check_output([BIN,"claims","reliability",mode],cwd=ROOT)
            self.assertEqual(result,(DOC/f"expanded-{filename}.csv").read_bytes())
