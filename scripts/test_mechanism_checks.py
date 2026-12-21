"""Independent checks for study-level forecast comparisons and calibration stress."""
from collections import defaultdict
from itertools import product
import subprocess
import unittest

import numpy as np
from scipy.optimize import nnls

from mechanism_audit import (DOC, ROOT, DATA, RATES, data, evidence, export, read, refits, training_stress)

BIN = ROOT/".lake/build/bin/nutriform"


def vec(r):
    return [float(r[k]) for k in ("observed","baseline","extended")]


class Mechanisms(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = read(DOC/"mechanism-results.csv")

    @unittest.skipUnless(BIN.is_file(),"build nutriform")
    def test_cli(self):
        for mode, file in [("mechanisms","mechanism-results"),("mechanism-stress","mechanism-stress")]:
            raw = subprocess.check_output([BIN,"claims","reliability",mode],cwd=ROOT)
            self.assertEqual(raw,(DOC/(file+".csv")).read_bytes())

    def test_score_all(self):
        groups = defaultdict(lambda:defaultdict(list))
        percents = {}
        for r in self.rows:
            src = r["training"].split("|")
            self.assertTrue(all(src))
            self.assertEqual(len(src),len(set(src)))
            self.assertNotIn(r["study"],src)
            self.assertTrue(np.isfinite(vec(r)).all())
            groups[r["family"]][r["study"]].append(vec(r))
            expected = ("percent_change" if r["unit"].startswith("%") else
                        "log_ratio" if "log" in r["unit"] or "ln_ratio" in r["unit"] else "difference")
            self.assertEqual(r["scale"],expected)
            percents[r["family"]] = expected=="percent_change"
        self.assertEqual(len(self.rows),166)
        self.assertEqual(len(groups),39)
        checks = {(r["family"],int(r["pct"])):r for r in read(DOC/"mechanism-stress.csv")}
        for family,studies in groups.items():
            n = len(studies)
            percent = percents[family]
            def loss(a):
                y,b,e = np.array(a).T
                # Swapping arms inverts the ratio behind a percent change.
                swapped = -100*y/(100+y) if percent else -y
                return [[abs(v-b).mean(),abs(v-e).mean()] for v in (y,swapped)]
            losses = np.array([loss(rows) for rows in studies.values()])
            null = np.mean([abs(np.array(rows)[:,0]).mean() for rows in studies.values()])
            wins = losses[:,:,1]+1e-8 < losses[:,:,0]
            directional = wins[:,0] & ~wins[:,1]
            masks = list(product([0,1],repeat=n))
            for pct in RATES:
                r = checks.pop((family,pct))
                expected = np.zeros(2)
                total = informative = 0
                for mask in masks:
                    weight = pct**sum(mask)*(100-pct)**(n-sum(mask))
                    expected += losses[range(n),mask].mean(axis=0)*weight/(100**n)
                    if 2*wins[range(n),mask].sum()>n:
                        total += weight
                    if 2*(directional & (np.array(mask)==0)).sum()>n:
                        informative += weight
                # Inputs and the resulting error are each rounded to six decimal places.
                np.testing.assert_allclose(expected,[float(r["expected_"+s+"_mae"])
                                                     for s in ("baseline","extended")],atol=1.51e-6)
                self.assertEqual(int(r["studies"]),n)
                self.assertEqual(int(r["contrasts"]),sum(map(len,studies.values())))
                self.assertEqual(int(r["study_wins"]),wins[:,0].sum(),family)
                self.assertEqual(int(r["direction_wins"]),directional.sum(),family)
                self.assertAlmostEqual(float(r["no_change_mae"]),null,delta=1.51e-6,msg=family)
                self.assertAlmostEqual(float(r["p_direction_majority"]),informative/100**n,delta=5.1e-10,msg=family)
                self.assertAlmostEqual(float(r["p_majority_win"]),total/100**n,delta=5.1e-10,msg=family)
                stable = n>1 and 2*(int(directional.sum())-1)>n-1
                passes = stable and 10*informative>=9*100**n and expected[1]<expected[0] and (
                    losses[:,0,1].mean()<min(losses[:,0,0].mean(),null))
                self.assertEqual(bool(passes),r["passes"]=="true",family)
        self.assertFalse(checks)

    def test_omega(self):
        table = data()
        masks,observed,predicted = refits(table)
        self.assertEqual(masks.shape,(256,8))
        for endpoint,key in enumerate(["epa","dha"]):
            for suffix,a,b in [("","additive","interaction"),("-LA","precursor","additive"),
                               ("-competition","ratio","competition")]:
                for matrix in ["PL","RBC","plasma"]:
                    rows = [r for r in self.rows if r["family"]==f"omega-{key}-{matrix}{suffix}"]
                    ix = [i for i,v in enumerate(table) if v["matrix"]==matrix]
                    for i,row in zip(ix,rows,strict=True):
                        self.assertEqual(row["study"],table[i]["study"])
                        self.assertEqual(set(row["training"].split("|")),
                                         {v["study"] for v in table if v["matrix"]=="PL"}-{row["study"]})
                        np.testing.assert_allclose(vec(row),[observed[i,endpoint],
                            predicted[i][a][0,endpoint],predicted[i][b][0,endpoint]],atol=5.1e-7)
        self.assertEqual(export(training_stress()),(DOC/"omega-refits.csv").read_text())
        self.assertEqual(export(evidence()),(DOC/"mechanism-directions.csv").read_text())

    def test_explorer(self):
        from mechanism_report import build
        html = build()
        self.assertEqual(html,(DOC/"mechanism.html").read_text())
        self.assertNotIn("__DATA__",html)
        self.assertNotIn("<script src=",html)

    def test_oil_retention(self):
        heating = [vec(r) for r in self.rows if r["family"]=="oil-heating"]
        self.assertEqual(len(heating),7)
        rate = np.log([98/698,140/740]).mean()/8
        times = np.array([5,10,15,20,25,1.3,1.6])
        np.testing.assert_allclose(np.asarray(heating)[:,2],100*np.expm1(rate*times),atol=5.1e-7)
        refine = [vec(r) for r in self.rows if r["family"]=="oil-refining"]
        stages = np.array([[764.82,704.80,674.16,699.67],[737,708.3,666.8,633.8],[822.8,759.5,690.5,617.]])
        coef = np.average(stages[:,1:]/stages[:,:-1],axis=0,weights=[2,1,1])
        # Flakelar CB is cold pressed and bleached only. The other four use all stages.
        retention = np.full(5,coef.prod())
        retention[2] = coef[1]
        np.testing.assert_allclose(np.asarray(refine)[:,2],100*(retention-1),atol=5.1e-7)

    def test_salt(self):
        rows = read(DATA/"salt-response.tsv")
        def xy(r):
            a,b = float(r["delta_urine_na"]),float(r["delta_urine_k"])
            if r["urine_unit"]=="g/24h":
                a,b = a*1000/22.98976928,b*1000/39.0983
            return [a,-b,float(r["delta_sbp_mmhg"])]
        for study in {r["study"] for r in rows}:
            train = [r for r in rows if r["study"]!=study]
            arr = np.array([xy(r) for r in train])
            w = np.array([sum(v["study"]==r["study"] for v in train)**-.5 for r in train])
            x,y = arr[:,:2]*w[:,None],arr[:,2]*w
            test = np.array([xy(r) for r in rows if r["study"]==study])
            out = np.column_stack((test[:,2],*[test[:,:k]@nnls(x[:,:k],y)[0] for k in [1,2]]))
            actual = [vec(r) for r in self.rows if r["family"]=="salt-response" and r["study"]==study]
            np.testing.assert_allclose(actual,out,atol=5.1e-7)

    def test_particles(self):
        x = np.array([-72.,-42.,-41.,-50.])
        a = np.array([-36.,-30.,-27.,-36.])
        y = np.log([.66,.76,.63,.76])
        comp = x-a*np.array([190/117,150/134,156/123,124/120])
        model = np.linalg.lstsq(np.stack([x,comp],axis=1),y,rcond=None)[0]
        test = np.array([[-48.,-31.,120/111],[-62.,-49.,132/130],[-47.,-34.,109/105]])
        delta = np.stack([test[:,0],test[:,0]-test[:,1]*test[:,2]],axis=1)
        np.testing.assert_allclose([float(r["extended"]) for r in self.rows if r["family"]=="statin-composition"],
                                   delta@model,atol=5.1e-7)
        bp = np.array([-14.8,-14.2,-11.6])
        slope = (bp@np.log([.75,.88,.79]))/(bp@bp)
        rows = [vec(r) for r in self.rows if r["family"]=="cetp-pressure"]
        apo = np.array([-11.,0.,-14.6,-12.])*(a@y)/(a@a)
        predicted = apo+np.array([5.4,.6,1.2,.7])*slope
        np.testing.assert_allclose(rows,np.column_stack([np.log([1.25,1.04,1.01,.91]),apo,predicted]),atol=5.1e-7)
