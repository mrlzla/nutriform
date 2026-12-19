"""Behavioral checks and a numerical audit of the aggregate findings."""
from pathlib import Path
import subprocess
import unittest

try:
    import numpy as np
    from scipy.special import expit
    from scipy.optimize import minimize
except ImportError:
    np = None

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"
DATA = ROOT / "data/build/artery"


def invoke(*args, expected=0):
    p = subprocess.run([BIN, "diet", *args], cwd=ROOT, capture_output=True, text=True)
    if p.returncode != expected:
        raise AssertionError(p.stderr)
    return p.stdout


@unittest.skipUnless(BIN.exists(), "Build nutriform before CLI tests")
class ArteryTests(unittest.TestCase):
    def test_scenario(self):
        for bad in ("1=1=1=1", "-1=0=0=0=0", "1=1=1=1=-1", "1=x=1=2=3"):
            invoke("artery",bad,expected=2)
        out = invoke("artery","1=1=1=0=0","0.5=2=1=0=0")
        self.assertIn("mineral 0.010000", out)
        self.assertEqual(out.count("clot 0.000000"), 2)

    def test_trials(self):
        out = invoke("validate","artery")
        before = invoke("validate","serial-plaque")
        for line in out.splitlines()[1:7]:
            e,panel,_,mae = line.split()[:4]
            ref = next(x for x in before.splitlines() if x.startswith(panel+" "+e+" "))
            self.assertAlmostEqual(float(mae.strip(",")),float(ref.split("serialBoth ")[1]),places=4)
        self.assertIn(f"time-adjusted {1-0.5**(12/22):.6f}",out)

    @unittest.skipUnless(np is not None and (DATA/"events.tsv").exists(),"Prepare cohort files and install SciPy")
    def test_independent_calculation(self):
        out = invoke("validate","artery","participants")
        read = lambda k: np.loadtxt(DATA/(k+".tsv"))
        for name,src,dst,time in [("NOCTx to Gong","noctx","gong",1),
                                  ("Gong to NOCTx","gong","noctx",1),
                                  ("month3","noctx","month3",.25),("month6","noctx","month6",.5),
                                  ("year2","gong","year2",2),("year3","gong","year3",3)]:
            for j,label in [(0,"volume"),(2,"Agatston")]:
                a,b = read(src)[:,j:j+2].T
                x,y = read(dst)[:,j:j+2].T
                speed = np.mean(np.sqrt(b)-np.sqrt(a))
                ratio = b.sum()/a.sum()
                block = out.split(name+" "+label+",")[1].splitlines()
                models = {"unchanged":x,"constant":x+(b-a).mean()*time,"proportional":x*ratio**time,
                          "mineral":(np.sqrt(x)+speed*time)**2}
                if time != 1:
                    models["linear-percent"] = x*(1+time*(ratio-1))
                for key,z in models.items():
                    s = next(row for row in block if row.startswith("  "+key+" MAE "))
                    self.assertIn(f"MAE {np.abs(z-y).mean():.6f}, RMSE {np.mean((z-y)**2)**.5:.6f}",s)
        lesions = read("lesions")
        people = lambda a,loss: np.mean([loss[a[:,0]==i].mean() for i in np.unique(a[:,0])])
        self.assertIn(f"persistence {people(lesions,(lesions[:,5]-lesions[:,12])**2):.6f}",out)
        valid = lesions[(lesions[:,3]>0)&(lesions[:,10]>0)]
        self.assertEqual((len(valid),len(np.unique(valid[:,0]))),(14,12))
        self.assertAlmostEqual(people(valid,1000*np.abs(valid[:,3]-valid[:,10])),30)

        # Independent numerical fit and external risk-pair ranking for the two-marker rule.
        test = read("events")
        for endpoint in ("CAC_pro","PLA_pro"):
            a = read(endpoint)
            X = np.c_[np.ones(len(a)),a[:,:2]]
            y = a[:,3]
            def estimate(mask):
                u,v = X[mask],y[mask]
                def fun(b):
                    z = u@b
                    loss = (np.logaddexp(0,z)-v*z).sum()+b[1:]@b[1:]/2
                    return loss, u.T@(expit(z)-v)+np.r_[0,b[1:]]
                return minimize(fun,np.zeros(3),jac=True,method="BFGS",tol=1e-10).x
            pred = np.zeros(len(a))
            for fold in range(5):
                sel = a[:,2]==fold
                pred[sel] = expit(X[sel]@estimate(np.logical_not(sel)))
            b = estimate(np.ones(len(a),dtype=bool))
            score = test[:,:2]@b[1:]
            pairs = (test[:,3]==1)[:,None] & (test[:,2,None]<test[None,:,2])
            c = (score[:,None]>score[None,:])[pairs].mean()
            line = out.split("Beijing "+endpoint)[1].splitlines()[2]
            self.assertIn(f"Brier {np.mean((pred-y)**2):.6f}, external ASCVD C {c:.6f}",line)
