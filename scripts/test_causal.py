"""Independent assignment, overlap and held-out checks, plus CLI regeneration."""
import csv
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
FITS = ROOT / "data/curated/studies/causal-diets.tsv"
PANEL = DATA / "causal/panel.tsv"


def read(key):
    return pd.read_csv(DOC/f"causal-{key}.csv")


def check(a,b,tol=1.2e-6):
    np.testing.assert_allclose(a,b,rtol=0,atol=tol)


def observations(d,endpoint):
    def measure(visit):
        if endpoint=="homa":
            h=d["glucose_"+visit]*d["insulin_"+visit]/405
            return h if visit=="before" else h.where(d.same_draw==1)
        if endpoint=="bcaa":
            return sum(d[m+"_"+visit] for m in ["leucine","isoleucine","valine"])
        if endpoint+"_before" in d:
            return d[endpoint+"_"+visit]
        return 0 if visit=="before" else np.log(d[endpoint])
    return pd.DataFrame(dict(x=measure("before"),y=measure("after"),a=d.arm!="high"))


def estimate(obs):
    x,y,a=obs.x.to_numpy(),obs.y.to_numpy(),obs.a.to_numpy()
    X=np.c_[np.ones(len(x)),a.astype(float),x-x.mean()]
    return np.linalg.lstsq(X,y,rcond=None)[0][1]


def arm_models(d):
    x=d.x.to_numpy()
    penalty=10*x.var(ddof=1)
    common=np.linalg.lstsq(np.c_[np.ones(len(d)),d.a*1.0,x],d.y.to_numpy(),rcond=None)[0][2]
    arms=[]
    for arm in [True,False]:
        s=d[d.a==arm]
        dx=s.x-s.x.mean()
        slope=((dx*(s.y-s.y.mean())).sum()+penalty*common)/((dx**2).sum()+penalty)
        arms.append((s.y.mean()-slope*s.x.mean(),slope))
    return np.array(arms)


class CausalChecks(unittest.TestCase):
    def test_splits(self):
        df=read("transport")
        self.assertEqual(len(df),33)
        for r in df.itertuples():
            self.assertNotIn(r.test,r.train.split("+"))
        self.assertTrue(df.baseline_overlap.between(0,1).all())
        self.assertTrue((df.scored_n<=df.baseline_n).all())
        check(df.gain_vs_zero,df.zero_error-df.standardized_error)
        ext=read("external")
        self.assertEqual(set(ext[ext.test=="Wang"].outcome),{"liver","glucose","fat","weight"})
        self.assertEqual(len(ext),8)
        bad=read("lipids-wang-audit").query("followup_check=='discordant'")
        self.assertEqual(set(bad.endpoint),{"fasting_insulin","homa_ir"})

    def test_joint_log_identities(self):
        df=read("joint")
        for _,g in df.groupby(["study","week","active","sample"]):
            self.assertEqual(g.n_active.nunique(),1)
            self.assertEqual(g.n_control.nunique(),1)
            if "log_homa" not in set(g.outcome):
                continue
            z=g.set_index("outcome").difference
            check(z.log_homa,z.log_glucose+z.log_insulin,2e-6)
            check(z.log_insulin,z.log_peptide-z.log_peptide_insulin_ratio,2e-6)
            check(z.log_adipo_ir,z.log_insulin+z.log_nefa,2e-6)

    @unittest.skipUnless(PANEL.exists(),"Prepare diet records")
    def test_all_contrasts(self):
        data=pd.read_table(PANEL)
        self.assertEqual(len(data),300)
        self.assertFalse(data.duplicated(["study","week","person"]).any())
        for r in read("effects").itertuples():
            s=data[(data.study==r.study)&(data.week==r.week)&data.arm.isin([r.active,r.control])]
            obs=observations(s,r.outcome).dropna()
            a,c=obs[obs.a],obs[~obs.a]
            self.assertEqual((len(a),len(c)),(r.n_active,r.n_control))
            d1,d0=a.y-a.x,c.y-c.x
            check([d1.mean()-d0.mean(),estimate(obs),np.hypot(d1.sem(),d0.sem())],
                  [r.change_difference,r.adjusted,r.change_se])
            v=0
            for g in [a,c]:
                leave=[estimate(obs.drop(index=i)) for i in g.index]
                v+=np.var(leave)*(len(g)-1)
            check(v**0.5,r.adjusted_se)
            missing=2-len(a)/r.roster_active-len(c)/r.roster_control
            if missing>0:
                check(abs(d1.mean()-d0.mean())/missing,r.missing_delta_to_null)

    @unittest.skipUnless(PANEL.exists(),"Prepare diet records")
    def test_source_only_transfer(self):
        data=pd.read_table(PANEL)
        d=data[(data.week!=12)&data.arm.isin(["low","high"])]
        for row in read("transport").itertuples():
            test=observations(d[d.study==row.test],row.outcome)
            new=test.x.dropna().to_numpy()
            observed=test.dropna()
            preds=[]
            projected=[]
            support=[]
            estimates=[]
            for study in row.train.split("+"):
                source=observations(d[d.study==study],row.outcome).dropna()
                coefs=arm_models(source)
                estimates.append(estimate(source))
                projected.append(np.diff(coefs@[1,new.mean()])[0]*-1)
                low,high=source.groupby("a").x.agg(["min","max"]).to_numpy().T
                support.append(np.mean((new>=low.max())&(new<=high.min())))
                preds.append(coefs@np.vstack([np.ones(len(observed)),observed.x]))
            forecast=np.mean(preds,axis=0)
            assigned=np.where(observed.a,*forecast)
            check([np.mean(estimates),np.mean(projected),np.mean(support),abs(assigned-observed.y).mean(),
                   abs(forecast.mean(0)-observed.y).mean()],
                  [row.source_effect,row.standardized,row.baseline_overlap,row.assigned_mae,row.arm_blind_mae])

    @unittest.skipUnless(PANEL.exists(),"Prepare diet records")
    def test_effect_modifiers(self):
        d=pd.read_table(PANEL)
        d=d[(d.week.isin([2,4]))&d.arm.isin(["low","high"])].copy()
        d["x"]=d.glucose_before*d.insulin_before/405
        d["y"]=(d.glucose_after*d.insulin_after/405).where(d.same_draw==1)
        d=d.dropna(subset=["x","nefa_before","peptide_before","fat_before"])
        for r in read("heterogeneity").itertuples():
            X=np.c_[np.ones(len(d)),np.log(d.x/2)]
            if r.model in ["add_adipose","add_both"]:
                X=np.c_[X,np.log(d.nefa_before*d.insulin_before/5),(d.fat_before-20)/15]
            if r.model in ["add_peptide","add_both"]:
                X=np.c_[X,np.log(d.peptide_before/1.5),np.log(5*d.peptide_before/d.insulin_before)]
            test=d.study.eq(r.test).to_numpy()
            predictions=[]
            for arm in ["low","high"]:
                train=(d.study.eq(r.train)&d.arm.eq(arm)&d.y.notna()).to_numpy()
                target=np.log(d.y/d.x) if r.scale=="log_change" else d.y-d.x
                Xt=X[train]
                penalty=np.diag([0]+[r.penalty]*(X.shape[1]-1))
                beta=np.linalg.solve(Xt.T@Xt+penalty,Xt.T@target[train])
                if r.scale=="log_change":
                    pred=d.x[test]*np.exp(X[test]@beta)*np.mean(np.exp(target[train]-Xt@beta))
                else:
                    pred=d.x[test]+X[test]@beta
                predictions.append(pred)
            group=d[test]
            chosen=np.where(group.arm=="low",*predictions)
            check([(predictions[0]-predictions[1]).mean(),abs(chosen-group.y).mean()],[r.predicted,r.assigned_mae])

    @unittest.skipUnless((DATA/"causal/prediabetes.tsv").exists() and (DATA/"pancreas/assays.tsv").exists(),
                         "Prepare placebo trial and earlier assays")
    def test_new_trial(self):
        p=pd.read_table(DATA/"causal/prediabetes.tsv")
        for r in read("prediabetes").itertuples():
            if r.outcome=="recomputed_homa":
                continue
            x=p[r.outcome+"_before"]
            y=p[r.outcome+"_after"]
            obs=pd.DataFrame(dict(x=x,y=y,a=p.arm=="BSE")).dropna()
            check(estimate(obs),r.adjusted_effect)
        a=pd.read_table(DATA/"pancreas/assays.tsv").query("phase=='fasting' and interval=='entry-first'")
        self.assertEqual(len(a),93)
        g,c,i=[np.log(a[k+"_end"]/a[k+"_start"]) for k in ["glucose","peptide","insulin"]]
        moment=lambda v: v.groupby(a.study).mean().mean()
        b=moment(c*g)/moment(g*g)
        q=moment((c-i)*g)/moment(g*g)
        z=read("pancreas")
        check(z.peptide_slope,b)
        check(z.ratio_slope,q)
        d=p.dropna(subset=[k+"_"+s for k in ["glucose","peptide","insulin"] for s in ["before","after"]])
        self.assertEqual(len(d),73)
        x,y=[np.log(d[k+"_after"]/d[k+"_before"]) for k in ["glucose","insulin"]]
        check(abs(y-(b-q)*x).mean(),z.query("outcome=='insulin' and model=='both'").mae_log.item())


@unittest.skipUnless(BIN.exists(),"Build nutriform first")
class Commands(unittest.TestCase):
    def cli(self,*args,valid=True,root=ROOT):
        p=subprocess.run([BIN,"ir","causal",*args],cwd=root,env=dict(os.environ, NUTRIFORM_REPORT_DIR=str(root/"reports")),text=True,capture_output=True)
        self.assertEqual(p.returncode==0,valid,p.stderr)
        return p.stdout

    def test_packaged_contrast(self):
        self.assertIn("Hall, week 2",self.cli("contrast","glucose","95"))
        self.assertIn("outside two-arm",self.cli("contrast","glucose","500"))
        self.cli("contrast","homa","-1",valid=False)
        self.cli("contrast","liver","3",valid=False)

    @unittest.skipUnless(PANEL.exists(),"Prepare diet records")
    def test_diet_exports(self):
        for command,key in [("effects","effects"),("joint","joint"),("transport","transport"),
                            ("modifiers","heterogeneity"),("calibrate",None)]:
            file=DOC/f"causal-{key}.csv" if key else FITS
            self.assertEqual(self.cli(command),file.read_text())

    @unittest.skipUnless(all((DATA/p).exists() for p in ["causal-crossover/panel.tsv","causal/prediabetes.tsv",
                         "causal-lipids/wang.tsv","pancreas/assays.tsv","causal-diet/keto-means.tsv","causal/panel.tsv"]),
                         "Prepare all trial sources")
    def test_additional_exports(self):
        for command,key in [("crossover","crossover"),("placebo","prediabetes"),("pancreas","pancreas"),("external","external")]:
            self.assertEqual(self.cli(command),(DOC/f"causal-{key}.csv").read_text())
        with TemporaryDirectory() as tmp:
            root=Path(tmp)
            (root/"data").symlink_to(ROOT/"data",target_is_directory=True)
            (root/"reports").mkdir()
            self.cli("export-wang",root=root)
            for path in DOC.glob("causal-lipids-wang*.csv"):
                self.assertEqual((root/"reports"/path.name).read_text(),path.read_text())


if __name__=="__main__":
    unittest.main()
