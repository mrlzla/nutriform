"""Independent least squares and held-out checks for the mediation reports."""
from pathlib import Path
import os
import csv
from decimal import Decimal, localcontext
from mediation_report import unpack
from prepare_mediation import KEY, schedule, validate_paths
import subprocess
from tempfile import TemporaryDirectory
import unittest

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"
DATA = ROOT / "data/build"
BIN = ROOT / ".lake/build/bin/nutriform"
PANEL = DATA/"mediation/panel.tsv"


def read(key):
    return pd.read_csv(DOC/f"mediation-{key}.csv")


def check(x,y,tol=1.2e-6):
    np.testing.assert_allclose(x,y,atol=tol,rtol=0)


def prepare(raw):
    d=raw.merge(schedule(),on=KEY,how="left",validate="m:1")
    if d["transform"].isna().any():
        raise ValueError("Unregistered mediation path")
    h=d.outcome.eq("homa")
    d.loc[h,"y0"] *= d.loc[h,"insulin0"]/405
    d.loc[h,"y1"] *= d.loc[h,"insulin1"]/405
    d["y"]=np.log(d.y1/d.y0)
    d["m"]=d.m1
    d["x0"]=np.log(d.weight0/80)
    d["x1"]=np.log(d.y0)
    d["x2"]=np.nan
    level=d["transform"].eq("level")
    fold=d["transform"].eq("log_level")
    delta=d["transform"].isin(["weight_change","change"])
    other=~(level|fold|delta)
    d.loc[fold,"m"]=np.log(d.loc[fold,"m1"])
    d.loc[delta,"m"]=d.loc[delta,"m1"]-d.loc[delta,"m0"]
    d.loc[other,"m"]=np.log(d.loc[other,"m1"]/d.loc[other,"m0"])
    adjust=~(level|fold|d["transform"].eq("weight_change"))
    d.loc[adjust,"x2"]=np.log(d.loc[adjust,"m0"])
    return d.dropna(subset=["weight0","y0","m"])


def arrays(g):
    d=g.dropna(subset=["y"]).sort_values("person")
    x=np.c_[np.ones(len(d)),d.assigned,d.x0,d.x1]
    if d.x2.notna().all():
        x=np.c_[x,d.x2]
    return x,d.m.to_numpy(),d.y.to_numpy()


def fit(x,y):
    return np.linalg.lstsq(x,y,rcond=None)[0]


def models(x,m,y):
    a=fit(x,m)
    b=fit(np.c_[x,m],y)
    red=fit(x,y)
    return a,b,red


def terms(x,m,y):
    a,b,red=models(x,m,y)
    return np.array([red[1],b[1],a[1]*b[-1]])


def jackknife(x,m,y):
    v=np.zeros(3)
    for arm in [0,1]:
        ids=np.flatnonzero(x[:,1]==arm)
        deleted=[]
        for i in ids:
            keep=np.arange(len(y))!=i
            deleted.append(terms(x[keep],m[keep],y[keep]))
        v += np.var(deleted,axis=0)*(len(ids)-1)
    return np.sqrt(v)


class Ledgers(unittest.TestCase):
    def test_rounding_across_packaged_studies(self):
        # Independent decimal reference for all published single-marker paths.
        with (ROOT/"data/curated/studies/mediation-fit.tsv").open() as src, \
                (DOC/"mediation-sequential.csv").open() as results, localcontext() as ctx:
            ctx.prec=90
            for fit,row in zip(csv.DictReader(src,delimiter="\t"),csv.DictReader(results),strict=True):
                key=tuple(row[k] for k in KEY)
                self.assertEqual(key,tuple(fit[k] for k in KEY))
                a,b,t,q=(Decimal.from_float(unpack(fit[k+"_bits"])) for k in ("a","beta","total","ratio"))
                for column,rho in [("indirect","0"),("direct","0"),
                                   ("indirect_rho_minus_03","-0.3"),("indirect_rho_plus_03","0.3")]:
                    r=Decimal(rho)
                    y=a*(b-r*q/(1-r*r).sqrt())
                    expected=t-y if column=="direct" else y
                    self.assertLessEqual(abs(Decimal(row[column])-expected),Decimal("0.0000005"),
                                         (key,column))
    def test_orders(self):
        d=read("sequential")
        self.assertEqual(len(d),94)
        self.assertTrue((d.day_m<d.day_y).all())
        check(d.direct+d.indirect,d.total)
        self.assertTrue(d.overlap.between(0,1).all())
        self.assertFalse(d.duplicated(KEY).any())
        j=read("joint")
        self.assertEqual(len(j),26)
        check(j.direct_control_m+j.indirect_active,j.total)
        check(j.direct_active_m+j.indirect_control,j.total)
        t=read("transport")
        self.assertEqual(len(t),24)
        self.assertTrue((t.early_n>=t.test_n).all())
        for row in t.itertuples():
            self.assertNotIn(row.test,row.train.split("+"))
        b=read("bridge")
        self.assertTrue((b.source!=b.target).all())
        check(b.model_error,abs(b.prediction-b.observed_total))
        c=read("clamp")
        self.assertTrue((c.test_start_week<c.test_marker_week).all())
        self.assertTrue((c.test_marker_week<c.test_outcome_week).all())
        self.assertTrue((c.training_outcome_week<=c.test_outcome_week).all())


@unittest.skipUnless(PANEL.exists(),"Prepare the mediation panel")
class Numerical(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        raw=pd.read_table(PANEL)
        if raw.duplicated(KEY+["person"]).any() or (raw.day_m>=raw.day_y).any():
            raise AssertionError("Bad visit keys")
        validate_paths(raw)
        cls.raw=raw
        cls.samples=dict(list(prepare(raw).groupby(KEY)))

    def test_sequential(self):
        for r in read("sequential").itertuples():
            g=self.samples[tuple(getattr(r,k) for k in KEY)]
            x,m,y=arrays(g)
            self.assertEqual((len(y),x[:,1].sum()),(r.used_active+r.used_reference,r.used_active))
            a,b,red=models(x,m,y)
            check([a[1],b[-1],red[1],b[1],a[1]*b[-1]],[r.a,r.b,r.total,r.direct,r.indirect])
            check(jackknife(x,m,y),[r.se_total,r.se_direct,r.se_indirect])
            ratio=np.linalg.norm(y-np.c_[x,m]@b)/np.linalg.norm(m-x@a)
            check(b[-1]/np.hypot(b[-1],ratio),r.rho_zero)
            check(a[1]*(b[-1]-.3*ratio/np.sqrt(.91)),r.indirect_rho_plus_03)
            check(a[1]*(b[-1]+.3*ratio/np.sqrt(.91)),r.indirect_rho_minus_03)

    def test_boundary_sensitivity(self):
        x,m,y=arrays(self.samples["Bath","lower_carb",28,84,"nefa","homa"])
        a,b,_=models(x,m,y)
        ratio=np.linalg.norm(y-np.c_[x,m]@b)/np.linalg.norm(m-x@a)
        rho=Decimal("0.99999999")
        expected=Decimal(float(a[1]))*(Decimal(float(b[-1]))-rho*Decimal(float(ratio))/(1-rho*rho).sqrt())
        p=subprocess.run([BIN,"ir","mediation","sensitivity","Bath","lower_carb",
                          "28","nefa","homa",str(rho)],capture_output=True,text=True,check=True)
        self.assertIn(f"At assumed rho {rho} the indirect component is {expected:.6f}",p.stdout)
        self.assertIn("ill-conditioned",p.stderr)

    def test_joint_counterfactuals(self):
        for r in read("joint").itertuples():
            markers=r.mediator.split("+")
            panels=[self.samples[r.study,r.contrast,r.day_m,r.day_y,k,r.outcome].dropna(subset=["y"]).set_index("person")
                    for k in markers]
            ids=sorted(set.intersection(*(set(g.index) for g in panels)))
            self.assertEqual(len(ids),r.active+r.control)
            first=panels[0].loc[ids]
            x=np.c_[np.ones(len(ids)),first.assigned,first.x0,first.x1]
            for g in panels:
                if g.x2.notna().all():
                    x=np.c_[x,g.loc[ids].x2]
            m=np.column_stack([g.loc[ids].m for g in panels])
            def expand(z,v):
                return np.c_[z,v,z[:,[1]]*v] if r.interaction else np.c_[z,v]
            a=fit(x,m)
            b=fit(expand(x,m),first.y)
            def under(t,s):
                xm,xy=x.copy(),x.copy()
                xm[:,1]=s
                xy[:,1]=t
                return np.mean(expand(xy,xm@a)@b)
            check([under(0,0),under(1,0),under(0,1),under(1,1)],[r.y00,r.y10,r.y01,r.y11])

    def test_whole_study_transfer(self):
        for r in read("transport").itertuples():
            group=self.samples[r.test,r.contrast,r.day_m,r.day_y,r.mediator,r.outcome]
            x,m,y=arrays(group)
            self.assertEqual(len(group),r.early_n)
            early=np.c_[np.ones(len(group)),group.assigned,group.x0,group.x1]
            a=fit(early,group.m)[1]
            check(a,r.target_early_a)
            baseline,updated,contrasts=[],[],[]
            for s in r.train.split("+"):
                options=[(k,g) for k,g in self.samples.items() if k[0]==s and k[1]=="lower_carb"
                         and k[4:]==(r.mediator,r.outcome)]
                _,src=min(options,key=lambda pair:pair[0][2])
                _,full,red=models(*arrays(src))
                baseline.append(x@red)
                updated.append(np.c_[x,m]@full)
                contrasts.append(full[1]+full[-1]*a)
            loss=abs(np.mean(baseline,axis=0)-y)
            new=abs(np.mean(updated,axis=0)-y)
            check([loss.mean(),new.mean(),np.mean(contrasts),(loss-new).std(ddof=1)/np.sqrt(len(y))],
                  [r.baseline_mae,r.updated_mae,r.updated_total,r.paired_se])

    def test_no_later_measurements_in_early_fit(self):
        masked=self.raw.copy()
        masked[["y1","insulin1"]]=np.nan
        for key,d in prepare(masked).groupby(KEY):
            a=self.samples[key]
            self.assertEqual(a.person.tolist(),d.person.tolist())
            check(a[["x0","x1","m"]],d[["x0","x1","m"]])
            self.assertTrue(d.y.isna().all())


@unittest.skipUnless(BIN.exists(),"Build nutriform first")
class Commands(unittest.TestCase):
    def cli(self,*args,valid=True,root=ROOT):
        p=subprocess.run([BIN,"ir","mediation",*args],cwd=root,env=dict(os.environ, NUTRIFORM_REPORT_DIR=str(root/"reports")),text=True,capture_output=True)
        self.assertEqual(p.returncode==0,valid,p.stderr)
        return p.stdout

    def test_bad_panel_diagnostics(self):
        with TemporaryDirectory() as work:
            panel=Path(work)/"build/mediation/panel.tsv"
            panel.parent.mkdir(parents=True)
            row="Bath\tlower_carb\t1\t0\t7\t28\tweight\thoma\t80\t80\t79\t90\t100\t9\t10\n"
            from prepare_mediation import HEADER
            header="\t".join(HEADER)+"\n"
            for data,why in [("bad\n",":1: expected"),(header+"\n",":2: invalid"),
                             (header+row+row,":3: duplicate"),
                             (header+row.replace("\t7\t28","\t8\t28"),":2: invalid")]:
                panel.write_text(data)
                p=subprocess.run([BIN,"ir","mediation","sequential"],capture_output=True,
                                 env=dict(os.environ,NUTRIFORM_DATA_ROOT=work),text=True)
                self.assertEqual(p.returncode,2)
                self.assertIn(str(panel)+why,p.stderr)
                self.assertFalse(p.stdout)

    def test_exact_correlation_and_rounding(self):
        args=["sensitivity","Bath","lower_carb","28","nefa","homa"]
        with (ROOT/"data/curated/studies/mediation-fit.tsv").open() as src:
            fit, = [r for r in csv.DictReader(src,delimiter="\t")
                    if [r[k] for k in KEY]==["Bath","lower_carb","28","84","nefa","homa"]]
        a,b,t,q=(Decimal.from_float(unpack(fit[k+"_bits"])) for k in ("a","beta","total","ratio"))
        with localcontext() as ctx:
            ctx.prec=90
            # The last two values would round to ±1 as binary64.
            for arg in ("0","3/10","-1/3","0.99999999","-0.99999999999999999999",
                        "99999999999999999999/100000000000000000000"):
                num,_,den=arg.partition("/")
                r=Decimal(num)/Decimal(den or 1)
                indirect=a*(b-r*q/(1-r*r).sqrt())
                self.assertIn(f"At assumed rho {arg} the indirect component is {indirect:.6f} "
                              f"and the direct component is {t-indirect:.6f}.",self.cli(*args,arg))
        for bad in ("-1","1.00000000000000000001","1/0"):
            self.cli(*args,bad,valid=False)

    def test_sensitivity(self):
        args=["sensitivity","Bath","lower_carb","28","nefa","homa"]
        self.assertIn("-0.0482",self.cli(*args,"0.3"))
        self.cli(*args,"1",valid=False)
        self.assertIn("extrapolation",self.cli("sensitivity","Hall","lower_carb","7","cgm_mean","homa","0"))

    @unittest.skipUnless(PANEL.exists(),"Prepare mediation records")
    def test_regeneration(self):
        with (ROOT/"data/curated/studies/mediation-fit.tsv").open() as src:
            expected=csv.reader(src,delimiter="\t")
            actual=csv.reader(self.cli("calibrate").splitlines(),delimiter="\t")
            self.assertEqual(next(expected),next(actual))
            for ref,new in zip(expected,actual,strict=True):
                self.assertEqual(ref[:8],new[:8])
                np.testing.assert_allclose(list(map(unpack,ref[8:])),list(map(unpack,new[8:])),
                                           rtol=1e-10,atol=1e-12)
        for command in ["sequential","joint","bridge","transport"]:
            self.assertEqual(self.cli(command),(DOC/f"mediation-{command}.csv").read_text())

    @unittest.skipUnless((DATA/"mediation-ward/panel.tsv").exists() and (DATA/"mediation-clamp/windows.tsv").exists(),
                         "Prepare ward and clamp data")
    def test_ward_clamp(self):
        self.assertEqual(self.cli("ward"),(DOC/"mediation-ward.csv").read_text())
        with TemporaryDirectory() as temp:
            root=Path(temp)
            (root/"data").symlink_to(ROOT/"data",target_is_directory=True)
            out=root/"reports"
            out.mkdir()
            self.cli("export-clamp",root=root)
            files=list(out.glob("mediation-clamp*.csv"))
            self.assertEqual(len(files),3)
            for path in files:
                self.assertEqual(path.read_bytes(),(DOC/path.name).read_bytes())


if __name__=="__main__":
    unittest.main()
