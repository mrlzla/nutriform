"""Independent computations for the longitudinal insulin resistance tests."""
from pathlib import Path
from tempfile import TemporaryDirectory
import os
import subprocess
import unittest

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"
DATA = ROOT / "data/build"
PANEL = DATA / "intervention-ir/panel.tsv"
MEALS = DATA / "intervention-ir/meals.tsv"
BIN = ROOT / ".lake/build/bin/nutriform"
COEF = ROOT / "data/curated/studies/intervention-ir.tsv"


def check(a,b):
    np.testing.assert_allclose(a,b,rtol=0,atol=1.2e-6)


def formulas(d,target):
    h = d.prior_i*d.prior_g/405
    fasting = d.later_i*d.later_g/405
    anchor,actual = {"homa1_ir":(h,fasting), "glucose120_mg_dl":(d.prior_g120,d.later_g120),
                     "fasting_ffa_mmol_l":(d.prior_f,d.later_f)}[target]
    first = d.base_i*d.base_g/405
    z = np.c_[np.ones(len(d)), np.log(h/2),np.log(h/first),(d.prior_g120-120)/40]
    fat = np.c_[np.log(d.prior_f/d.base_f),(d.fat_kg-20)/15,d.fat_change_kg,
                d.prior_f*d.prior_i/5-1]
    if target=="fasting_ffa_mmol_l":
        z = np.c_[z,np.log(d.prior_f/0.5)]
    else:
        fat = np.c_[np.log(d.prior_f/0.5),fat]
    diet = np.c_[z,(d.carb_share-0.4)/0.25,d.weight_change_kg/2]
    peptide = np.log(d.prior_c/d.base_c)
    compensation = np.c_[peptide,peptide-np.log(d.prior_i/d.base_i)]
    joint = np.c_[diet,fat,compensation]
    x = dict(history=z,diet=diet,diet_adipose=np.c_[diet,fat],
             diet_pancreas=np.c_[diet,compensation],joint=joint,joint_liver=np.c_[joint,np.log(d.liver/.02)])
    return anchor.to_numpy(),actual.to_numpy(),x


def ridge(x,y,w,penalty):
    scale = np.sqrt(w/w.mean())
    reg = np.diag([0]+[np.sqrt(penalty)]*(x.shape[1]-1))
    return np.linalg.lstsq(np.vstack([x*scale[:,None],reg]),np.r_[y*scale,np.zeros(len(reg))],rcond=None)[0]


class Estimates(unittest.TestCase):
    def test_split_units(self):
        for name in ["intervention-ir","intervention-ward","adipose-long","pancreas-clamps"]:
            df = pd.read_csv(DOC/f"{name}.csv")
            self.assertTrue(all(r.test not in r.train.split("+") for r in df.itertuples()))
        ward = pd.read_csv(DOC/"intervention-ward.csv")
        check(ward.previous_mae-ward.model_mae,ward.gain_vs_previous)
        self.assertTrue((ward.query("sample=='all'").test_n + ward.query("sample=='all'").train_n ==31).all())
        liver = pd.read_csv(DOC/"ectopic-transfer.csv")
        for r in liver.query("split=='study'").itertuples():
            self.assertNotIn(r.held_out,r.training_studies.split("+"))
        lipid = pd.read_csv(DOC/"lipid-signals.csv")
        external = lipid[lipid.analysis.str.startswith("held_out_study")]
        self.assertGreater(len(external),0)
        self.assertTrue((external.training_study!=external.test_study).all())

    @unittest.skipUnless(PANEL.exists(),"Prepare intervention panel")
    def test_all_forecasts(self):
        data = pd.read_table(PANEL)
        self.assertEqual(len(data),71)
        self.assertFalse(data.duplicated(["study","person"]).any())
        ledger = pd.read_csv(DOC/"intervention-ir.csv")
        self.assertEqual(len(ledger),342)
        for (sample,held,target,lam), group in ledger.groupby(["sample","test","target","penalty"]):
            d = data if sample=="all" else data[data.study!="Bath"]
            if sample=="liver":
                d = d.dropna(subset=["liver"])
            start,y,design = formulas(d,target)
            train = d.study.ne(held).to_numpy()
            test = d.study.eq(held).to_numpy()
            w = 1/d[train].groupby("study").person.transform("size").to_numpy()
            err = {"carry":start[test]-y[test]}
            for r in group.itertuples():
                self.assertEqual((r.train_n,r.test_n),(train.sum(),test.sum()))
                if r.model!="carry":
                    x=design[r.model]
                    b = ridge(x[train],np.log(y[train]/start[train]),w,lam)
                    err[r.model] = start[test]*np.exp(x[test]@b)-y[test]
                e = err[r.model]
                diff = abs(err[r.reference])-abs(e)
                check([abs(e).mean(),np.sqrt(np.mean(e*e)),e.mean(),diff.mean(),diff.std(ddof=1)/np.sqrt(len(e))],
                      [r.mae,r.rmse,r.bias,r.mae_gain,r.paired_se])
                check(abs(np.log((e+y[test])/y[test])).mean(),r.mean_log_error_abs)

    @unittest.skipUnless(PANEL.exists(),"Prepare intervention panel")
    def test_expansion(self):
        d = pd.read_table(PANEL)
        rate = 1000*d.fat_change_kg/d.fat_kg/d.study.map({"UPF":14,"LCLF":14,"Bath":28})
        df = pd.read_csv(DOC/"adipose-expansion.csv")
        for (held,target),g in df.groupby(["test","target"]):
            start,y,x = formulas(d,target)
            train = d.study.ne(held).to_numpy()
            test = d.study.eq(held).to_numpy()
            w = 1/d[train].groupby("study").person.transform("size").to_numpy()
            b = ridge(x["diet"][train],np.log(y[train]/start[train]),w,10)
            pred = start*np.exp(x["diet"]@b)
            residual = np.log(y[train]/pred[train])
            self.assertEqual(g.selected.sum(),1)
            for r in g.itertuples():
                z = np.maximum(0,rate.to_numpy()-r.threshold_g_per_kg_day)
                slope = max(0, np.sum(w*residual*z[train])/(1+np.sum(w*z[train]**2)))
                check(slope,r.slope)
                check(np.mean(abs(pred[test]*np.exp(slope*z[test])-y[test])),r.threshold_mae)
                check(np.sum(w*(residual-slope*z[train])**2)+slope*slope,r.penalized_loss)

    @unittest.skipUnless(MEALS.exists(),"Prepare fatty acid challenges")
    def test_delayed_response(self):
        d = pd.read_table(MEALS).sort_values(["study","person","visit","minute"])
        published = pd.read_csv(DOC/"adipose-long.csv")
        def curves(study,visit):
            m = d[(d.study==study)&(d.visit==visit)]
            i,f = [m[c].to_numpy().reshape(-1,7) for c in ["insulin","ffa"]]
            return i,100*(1-f/f[:,[0]])
        def predict(i,k,tau):
            rise = np.maximum(0,(i[:,:-1]+i[:,1:])/2-i[:,[0]])
            goal = 100*rise/(k+rise)
            out = np.zeros_like(i)
            for j,dt in enumerate([15,15,15,15,30,30]):
                out[:,j+1] = goal[:,j]+np.exp(-dt/tau)*(out[:,j]-goal[:,j])
            return out
        ks=[1,2,3,4,5,6,8,10,12,16,20,25,30,40,50,65,80,100,150,200]
        for src,held in [("Cold","Bath"),("Bath","Cold")]:
            i,z = curves(src,0)
            _,tau,k = min((((predict(i,q,t)-z)**2).sum(),t,q) for q in ks for t in [5,10,15,20,30,45,60,90,120])
            a,b = curves(held,0)
            c,y = curves(held,1)
            local = np.array(ks)[np.argmin([((predict(a,q,tau)-b)**2).sum(axis=1) for q in ks],axis=0)][:,None]
            choices = dict(source_time_mean=z.mean(axis=0),prior_visit=b,prior_insulin_fit=predict(a,local,tau),
                           concurrent_insulin=predict(c,k,tau),concurrent_personal=predict(c,local,tau))
            for r in published[(published.test==held)&(published.marker=="ffa")].itertuples():
                self.assertEqual((r.tau,r.half_rise),(tau,k))
                errors=abs(choices[r.method]-y)
                check(errors[:,1:].mean() if r.scope=="postmeal" else errors[:,-1].mean(),r.mae_pp)

    @unittest.skipUnless((DATA/"surgery-ir/forecasts.tsv").exists(),"Prepare metabolic surgery data")
    def test_unseen_person_clamp(self):
        d=pd.read_table(DATA/"surgery-ir/forecasts.tsv")
        for week,g in d.groupby("week"):
            g=g.dropna(subset=["m_baseline_micro","m_week2_micro","insulin_change_log_micro","nefa_change_log_micro"])
            before,early,y,ffa,i=[g[x].to_numpy()/1e6 for x in ["m_baseline_micro","m_week2_micro","m_target_micro",
                                                                   "nefa_change_log_micro","insulin_change_log_micro"]]
            X=np.c_[np.ones(len(g)),np.log(early),np.log(early/before),ffa,i]
            ref=pd.read_csv(DOC/"surgery-ir.csv").query("sample=='week2_complete' and held_out_week==@week")
            for label,n in [("calibrated_prior_M",3),("prior_M_plus_NEFA_and_insulin_changes",5)]:
                estimates=[]
                for j in range(len(g)):
                    keep=np.arange(len(g))!=j
                    b=ridge(X[keep,:n],np.log(y[keep]/early[keep]),np.ones(keep.sum()),.1*keep.sum())
                    estimates.append(early[j]*np.exp(X[j,:n]@b))
                check(abs(y-estimates).mean(),ref[ref.model==label].mae_M.item())


@unittest.skipUnless(BIN.exists(),"Build nutriform first")
class Commands(unittest.TestCase):
    def cli(self,*args,valid=True,root=ROOT):
        p=subprocess.run([BIN,"ir","physiology",*args],cwd=root,env=dict(os.environ, NUTRIFORM_REPORT_DIR=str(root/"reports")),text=True,capture_output=True)
        self.assertEqual(p.returncode==0,valid,p.stderr)
        return p.stdout

    def test_local(self):
        x=ROOT/"examples/synthetic-intervention.tsv"
        self.assertIn("1.950861",self.cli("followup",x))
        with TemporaryDirectory() as tmp:
            f=Path(tmp)/"bad.tsv"
            f.write_text(x.read_text().replace("0.40","40"))
            self.cli("followup",f,valid=False)

    @unittest.skipUnless(PANEL.exists() and MEALS.exists() and (DATA/"feeding/panel.tsv").exists(),
                         "Prepare longitudinal and ward panels")
    def test_rebuild(self):
        for name,path in [("adipose",DOC/"adipose-long.csv"),("intervention",DOC/"intervention-ir.csv"),
                          ("expansion",DOC/"adipose-expansion.csv"),("ward",DOC/"intervention-ward.csv"),
                          ("intervention-fit",COEF)]:
            self.assertEqual(self.cli(name),path.read_text())

    @unittest.skipUnless(all((DATA/p).exists() for p in ["lipid-signals/pairs.tsv","pancreas/assays.tsv",
                         "surgery-ir/forecasts.tsv","ectopic/paired.tsv"]),"Prepare the four assay panels")
    def test_export(self):
        with TemporaryDirectory() as tmp:
            root=Path(tmp)
            (root/"data").symlink_to(ROOT/"data",target_is_directory=True)
            out=root/"reports"
            out.mkdir()
            for cmd in ["export-ectopic","export-lipids","pancreas","export-surgery"]:
                self.cli(cmd,root=root)
            files=list(out.glob("*.csv"))
            self.assertEqual(len(files),14)
            for p in files:
                self.assertEqual(p.read_bytes(),(DOC/p.name).read_bytes())


if __name__=="__main__":
    unittest.main()
