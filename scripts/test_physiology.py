"""Independent physiological fits and whole-study exclusion checks."""
from pathlib import Path
import os
import subprocess
from tempfile import TemporaryDirectory
import unittest

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"
BIN = ROOT / ".lake/build/bin/nutriform"
DATA = ROOT / "data/build"
CLAMP = DATA / "clamp-ir"
HALL = DATA / "physiology/hall.tsv"
STANFORD = DATA / "stanford-ir/ogtt.tsv"
MODEL = ROOT / "data/curated/studies/suppression.tsv"


def check(actual, expected):
    np.testing.assert_allclose(actual, expected, rtol=0, atol=1.1e-6)


def grid_fit(glucose, q):
    k = np.arange(201)/2000
    t = np.array([30.,120.])[:,None]
    basis = np.empty((2,len(k)))
    np.divide(np.exp(-k*t)-np.exp(-q*t), q-k, out=basis, where=k!=q)
    basis[:,k==q] = t*np.exp(-q*t)
    y = glucose[:,1:]-glucose[:,[0]]
    scale = np.maximum(0,(y@basis)/(basis*basis).sum(0))
    loss = ((y[:,:,None]-basis[None,:,:]*scale[:,None,:])**2).sum(1)
    return k[loss.argmin(1)]


def designs(df, q):
    g = df[["g0","g30","g120"]].to_numpy()
    a = (g@np.array([1.,4.,3.])/8-120)/40
    b = (g[:,0]-100)/20
    h = np.log(df.homa.to_numpy())
    k = grid_fit(g,q)/0.025
    c = np.ones(len(df))
    return dict(source_mean=c[:,None], fasting_glucose=np.c_[c,b],
                glucose_auc=np.c_[c,b,a], three_glucose=np.c_[c,b,a,(g[:,1]-g[:,2])/40],
                glucose_recovery=np.c_[c,b,a,k], homa=np.c_[c,h],
                homa_auc=np.c_[c,h,b,a], homa_recovery=np.c_[c,h,b,a,k])


def fit(x,y):
    # Solve augmented least squares directly instead of normal equations.
    penalty = np.eye(x.shape[1])*0.001
    penalty[0,0] = 0
    return np.linalg.lstsq(np.vstack([x,penalty]),np.r_[y,np.zeros(len(penalty))],rcond=None)[0]


class Physiology(unittest.TestCase):
    def test_denominators(self):
        results = pd.read_csv(DOC/"suppression-transfer.csv")
        self.assertEqual(len(results),70)
        self.assertTrue((results.train != results.test).all())
        expected = {"glucose":82,"paired":55,"clinical":62,"nearby":36}
        for name,rows in results.groupby("sample"):
            self.assertTrue((rows.train_n + rows.test_n == expected[name]).all())
        self.assertTrue(results.coverage80.between(0,1).all())
        self.assertTrue((results.interval_score >= results.width80).all())
        rd = pd.read_csv(DOC/"tracer-disposal.csv")
        self.assertTrue((rd.query("group=='all'").n==24).all())
        cg = pd.read_csv(DOC/"clamp-transfer.csv")
        self.assertTrue((cg.training_study != cg.held_out_study).all())
        shuffled = cg.dropna(subset=["linkage_min_mae"])
        self.assertTrue(shuffled.mae_mg_kg_min.between(shuffled.linkage_min_mae,shuffled.linkage_max_mae).all())

    @unittest.skipUnless(HALL.exists() and STANFORD.exists(),"Prepare venous study records")
    def test_all_sspg_folds(self):
        hall = pd.read_table(HALL)
        raw = pd.read_table(STANFORD)
        keys = ["cohort","subject"]
        venous = raw.pivot(index=keys,columns="time_min",values="glucose_mg_dl")
        other = venous[[0,30,120]].rename(columns={n:f"g{n}" for n in (0,30,120)})
        other["sspg"] = raw.groupby(keys).sspg_mg_dl.first()
        other["homa"] = raw.groupby(keys).homa_ir.first()
        data = pd.read_csv(DOC/"suppression-transfer.csv")
        for (sample, q),group in data.groupby(["sample","appearance_per_min"]):
            first = hall.copy()
            first["homa"] = first.g0*first.insulin0/405
            if sample=="clinical":
                first["homa"] = first.fasting_g*first.fasting_i/405
            if sample=="nearby":
                first = first[first.gap_days<=180]
            frames = {"Hall":first,"Metwally":other}
            if sample!="glucose":
                frames = {s:d.dropna(subset=["homa"]) for s,d in frames.items()}
            x = {s:designs(df,q) for s,df in frames.items()}
            for row in group.itertuples():
                y = frames[row.train].sspg.to_numpy()
                z = frames[row.test].sspg.to_numpy()
                self.assertEqual((len(y),len(z)),(row.train_n,row.test_n))
                m = x[row.train][row.model]
                beta = fit(m,y)
                check(beta, [row.intercept,row.b1,row.b2,row.b3,row.b4][:len(beta)])
                err = x[row.test][row.model]@beta-z
                check([np.mean(abs(err)),np.sqrt(np.mean(err**2)),err.mean()],
                      [row.mae,row.rmse,row.bias])
                ref = fit(x[row.train][row.reference],y)
                diff = abs(x[row.test][row.reference]@ref-z)-abs(err)
                check([diff.mean(),diff.std(ddof=1)/np.sqrt(len(z))],[row.pair_gain,row.gain_se])
                deletions = np.stack([fit(np.delete(m,i,axis=0),np.delete(y,i)) for i in range(len(y))])
                check(deletions.std(axis=0)*np.sqrt(len(y)-1),
                      [row.intercept_se,row.b1_se,row.b2_se,row.b3_se,row.b4_se][:len(beta)])
                residual = abs(y-(deletions*m).sum(1))
                r = np.quantile(residual,0.8,method="inverted_cdf")
                check([r*2,np.mean(abs(err)<=r),r*2+10*np.maximum(0,abs(err)-r).mean()],
                      [row.width80,row.coverage80,row.interval_score])

    @unittest.skipUnless((CLAMP/"suppression.tsv").exists(),"Prepare tracer stages")
    def test_egp_exclusions(self):
        d = pd.read_table(CLAMP/"suppression.tsv")
        for row in pd.read_csv(DOC/"tracer-suppression.csv").itertuples():
            src = d[d.study!=row.test]
            test = d[d.study==row.test]
            self.assertEqual((len(test),test.person.nunique()),(row.stages,row.people))
            def prediction(frame,k):
                dose = frame.dose.to_numpy()[:,None]
                if row.model=="linear_capped":
                    return np.minimum(100,50*dose/k)
                if row.model=="hyperbolic":
                    return 100*dose/(k+dose)
                return np.full_like(dose,k,dtype=float)
            parameter = src.groupby("study").egp_suppression_pct.mean().mean()
            if row.model!="source_mean":
                grid = np.arange(1,1001)/10
                w = 1/src.groupby("study").person.transform("size").to_numpy()
                loss = w @ ((prediction(src,grid)-src.egp_suppression_pct.to_numpy()[:,None])**2)
                parameter = grid[loss.argmin()]
            check(parameter,row.parameter)
            y = test.egp_suppression_pct.to_numpy()
            err = prediction(test,parameter).ravel()-y
            check([abs(err).mean(),err.mean()],[row.mae_pp,row.bias_pp])
            ref = src.groupby([src.dose==10,"study"]).egp_suppression_pct.mean().groupby(level=0).mean()
            check(abs((test.dose==10).map(ref)-y).mean(),row.dose_group_mae)

    @unittest.skipUnless((CLAMP/"disposal.tsv").exists(),"Prepare Oxford profiles")
    def test_day_fit_night_score(self):
        from scipy.optimize import nnls
        d = pd.read_table(CLAMP/"disposal.tsv")
        k = np.arange(10,2001,5)
        estimates,errors = [],[]
        for values in d.iloc[:,2:].to_numpy():
            i,j = values[:6:2],values[1:6:2]
            x,y = values[6::2],values[7::2]
            def basis(v,p):
                return np.c_[np.ones(3),v**2/(v**2+p**2)]
            fits = [nnls(basis(i,p),x) for p in k]
            pos = np.argmin([r for b,r in fits])
            estimates.append(k[pos])
            errors.append(basis(j,k[pos])@fits[pos][0]-y)
        ledger = pd.read_csv(DOC/"tracer-disposal.csv").query("group=='all'")
        check(np.mean(np.abs(errors),axis=0),ledger.personal_mae)
        check(np.median(estimates),ledger.median_k_pmol_l.iloc[0])


@unittest.skipUnless(BIN.exists(),"Build nutriform first")
class Commands(unittest.TestCase):
    def cli(self,*args,valid=True,root=ROOT):
        p = subprocess.run([BIN,"ir","physiology",*args],cwd=root,env=dict(os.environ, NUTRIFORM_REPORT_DIR=str(root/"reports")),text=True,capture_output=True)
        self.assertEqual(p.returncode==0,valid,p.stderr)
        return p.stdout

    def test_packaged(self):
        self.assertIn("138.181420", self.cli("estimate","95","150","125","9"))
        self.assertIn("boundary fit",self.cli("estimate","95","85","74"))
        self.cli("estimate","95","150","125","0",valid=False)

    @unittest.skipUnless(HALL.exists() and STANFORD.exists(),"Prepare suppression studies")
    def test_tables(self):
        for command,path in [("calibrate",MODEL),("suppression",DOC/"suppression-transfer.csv"),
                             ("kinetics",DOC/"suppression-kinetics.csv")]:
            self.assertEqual(self.cli(command),path.read_text())

    @unittest.skipUnless((CLAMP/"suppression.tsv").exists() and (DATA/"stanford-ir/cgmdb.tsv").exists()
                         and HALL.exists(),"Prepare tracer and fasting studies")
    def test_other_tables(self):
        for command,name in [("tracer","tracer-suppression"),("disposal","tracer-disposal"),
                             ("fasting","suppression-fasting")]:
            self.assertEqual(self.cli(command),(DOC/f"{name}.csv").read_text())

    @unittest.skipUnless((CLAMP/"participants.tsv").exists() and (DATA/"challenge-dynamics/curves.tsv").exists(),
                         "Prepare clamps and peptide assays")
    def test_exports(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root/"data").symlink_to(ROOT/"data",target_is_directory=True)
            (root/"reports").mkdir()
            for command in ["export-clamp","export-peptide"]:
                self.cli(command,root=root)
            files = list((root/"reports").glob("*.csv"))
            self.assertEqual(len(files),5)
            for path in files:
                self.assertEqual(path.read_bytes(),(DOC/path.name).read_bytes())


if __name__=="__main__":
    unittest.main()
