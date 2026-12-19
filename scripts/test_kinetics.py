"""Independent checks for Lean's arterial parameter profiles and held-out losses."""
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


def output(*args):
    return subprocess.check_output([BIN, "diet", "validate", "kinetics", *args], cwd=ROOT, text=True)


def fields(line):
    return dict(word.split("=", 1) for word in line.split() if "=" in word)


@unittest.skipUnless(BIN.exists(), "Build the Lean CLI first")
class KineticTests(unittest.TestCase):
    @unittest.skipUnless(np is not None and (DATA/"year3.tsv").exists(), "Prepare arterial data and install NumPy")
    def test_ct_profile(self):
        lines = iter(output("calcium").splitlines()[1:])
        for col in (0, 2):
            for positive in (False, True):
                def read(src):
                    a = np.loadtxt(DATA/(src+".tsv"))[:,col:col+2]
                    return (a[a[:,0]>0] if positive else a).T
                for src, tests in (("noctx", [("month3",0.25),("month6",0.5),("gong",1)]),
                                   ("gong", [("noctx",1),("year2",2),("year3",3)])):
                    a,b = read(src)
                    headline = fields(next(lines))
                    printed = [float(s.split(":")[1]) for s in next(lines).split()[2:]]
                    self.assertEqual(len(printed),21)
                    fits = []
                    for i in range(21):
                        q = 1-i/20
                        if q:
                            k = (b**q-a**q)/q
                            pred = lambda x,t,r: (x**q + q*t*r)**(1/q)
                        else:
                            k = np.log(b[(a>0)&(b>0)]/a[(a>0)&(b>0)])
                            pred = lambda x,t,r: x*np.exp(t*r)
                        candidates = np.unique(np.r_[0,k[k>0]])[:,None]
                        losses = np.abs(pred(a,1,candidates)-b).mean(axis=1)
                        self.assertAlmostEqual(printed[i],losses.min(),places=6)
                        fits.append((losses.min(),i/20,candidates[losses.argmin(),0]))
                    _,power,rate = min(fits)
                    self.assertAlmostEqual(float(headline["power"]),power)
                    self.assertAlmostEqual(float(headline["rate"]),rate,places=6)
                    for name,t in tests:
                        x,y = read(name)
                        q = 1-power
                        pred = (x**q+q*t*rate)**(1/q) if q else x*np.exp(rate*t)
                        result = fields(next(lines))
                        self.assertEqual(float(result["years"]),t)
                        self.assertAlmostEqual(float(result["tuned"]),np.abs(pred-y).mean(),places=6)
        self.assertIsNone(next(lines,None))

    def test_external_turnover(self):
        import math
        lines = output("turnover").splitlines()
        for row,k,rate in zip(lines,[1.18,.55],[.11,.13]):
            self.assertAlmostEqual(float(fields(row)["kinetic"]),k*(-math.expm1(-3*rate))/(3*rate),places=6)
        self.assertAlmostEqual(float(fields(lines[2])["predicted"]),1-0.5**(12/22),places=6)
        for line,vol,days,frac in zip(lines[3:],[9.6,12.94,11.45],[3.9,6,7],[1.5/9.2,0.3/3.7,0.3/3.7]):
            self.assertAlmostEqual(float(fields(line)["matched"]),vol*frac**(days*12/365),places=6)

    def test_tissue_exclusion_and_loss(self):
        lines = output("tissue").splitlines()
        for i,line in enumerate(lines):
            if "steps=24 " not in line:
                continue
            param = fields(line)
            grid = [tuple(map(float,s.split(":"))) for s in lines[i+1].split()[2:]]
            self.assertEqual(len(grid),9)
            self.assertEqual(min(grid,key=lambda x:x[1])[0],float(param["speed"]))
            groups = {}
            for row in lines[i+2:]:
                if not row.startswith("  "):
                    break
                site = row.split()[0]
                self.assertNotIn(site,["EASY-FIT","Harbin","YELLOW-II"])
                r = fields(row)
                groups.setdefault(site,[]).append(abs(float(r["observed"])-float(r["fit"])))
            errors = [sum(v)/len(v) for v in groups.values()]
            self.assertAlmostEqual(sum(errors)/len(errors),float(param["fitMAE"]),places=5)
        self.assertEqual(sum("grid=17" in s for s in lines),4)

    @unittest.skipUnless(np is not None and (DATA/"lesions.tsv").exists(), "Prepare the lesion data")
    def test_transitions(self):
        rows = np.loadtxt(DATA/"lesions.tsv")
        def person_mean(sel, items):
            return np.mean([items[(sel)&(rows[:,0]==i)].mean() for i in np.unique(rows[sel,0])])
        lines = output("lesions").splitlines()
        for j,col in enumerate((5,6,7)):
            a,b = rows[:,col], rows[:,col+7]
            p,q = person_mean(a==0,b),person_mean(a==1,1-b)
            rate = -np.log(1-p-q)*2
            rates = fields(lines[3*j])
            self.assertAlmostEqual(float(rates["onPerYear"]),rate*p/(p+q),places=6)
            self.assertAlmostEqual(float(rates["offPerYear"]),rate*q/(p+q),places=6)
            losses = []
            for person in np.unique(rows[:,0]):
                test = (rows[:,0]==person) & ((a==0) | (j==0))
                if test.any():
                    errors = []
                    for old,new in zip(a[test],b[test]):
                        pred = person_mean((a==old)&(rows[:,0]!=person),b)
                        errors.append((pred-new)**2)
                    losses.append(np.mean(errors))
            self.assertAlmostEqual(float(fields(lines[3*j+2])["transition"]),np.mean(losses),places=6)
