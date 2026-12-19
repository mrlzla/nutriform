"""Independent batch ridge and time-prefix checks against the Lean release."""
import io
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

import numpy as np
import pandas as pd

from test_personal import ROOT, DOC, DATA, BIN, cli, fit, predictions


def basis(d):
    p = np.log((20+d.protein)/40)
    f = np.log((15+d.fat)/30)
    c = np.log((30+d.carbs)/80)
    g = np.log(np.minimum(d.gap_minutes,1440)/240)
    t = d.clock*np.pi/720
    a = d.exercise_minutes/30
    s = (d.sleep-7)/2
    return [np.c_[p,f,c*p,c*f,p*f], np.c_[g,np.sin(2*t),np.cos(2*t),c*np.sin(t),c*np.cos(t)],
            np.c_[a,a*c], np.c_[s*s,s*c,s*np.cos(t)]]


def within(d, x, residual):
    valid = np.isfinite(x).all(axis=1)
    group = d.study+"-"+d.person.astype(str)
    frame = pd.DataFrame(x).assign(key=group,study=d.study,y=residual).loc[valid]
    frame = frame[frame.groupby("key").y.transform("size")>=2]
    w = 1/(frame.groupby("key").y.transform("size")*frame.groupby("study").key.transform("nunique"))
    raw = frame.drop(columns=["study","key"])
    center = np.average(raw,axis=0,weights=w)[:-1]
    diff = raw-raw.groupby(frame.key).transform("mean")
    z, y = diff.to_numpy()[:,:-1], diff.y.to_numpy()
    left = z.T*(w/w.mean()).to_numpy()
    return center, np.linalg.solve(left@z+30*np.eye(z.shape[1]),left@y)


def batch_predictions(d,x,pop,bias):
    answer = np.zeros(len(d))
    for idx in d.groupby(["person","session"]).indices.values():
        z = x[idx]
        y = -bias[idx] - z@pop
        # The response for meal i cannot enter its own coefficients.
        gram = z[:,:,None]*z[:,None,:]
        rhs = z*y[:,None]
        A = gram.cumsum(axis=0)-gram+30*np.eye(x.shape[1])
        B = rhs.cumsum(axis=0)-rhs
        beta = np.linalg.solve(A,B[:,:,None])[:,:,0]
        answer[idx] = bias[idx]+z@pop+(beta*z).sum(axis=1)
    return answer


class ContextTests(unittest.TestCase):
    def test_exclusion_and_counts(self):
        old = pd.read_csv(DOC/"personal-glucose.csv").query('history=="updated" and variant=="selected"')
        new = pd.read_csv(DOC/"context-scores.csv").query('reference=="previous" and model=="combined"')
        self.assertEqual(len(new),16)
        for row in new.itertuples():
            before = old[(old.test==row.study)&(old.subset==row.subset)&(old.target==row.target)].iloc[0]
            self.assertEqual((row.people,row.meals,row.reference_mae),
                             (before.people,before.meals,before.personal_mae))
        pairs = pd.read_csv(DOC/"context-pairs.csv")
        self.assertEqual(len(pairs),12)
        self.assertEqual(pairs.query('target=="mean" and model=="combined"').pairs.sum(),1012)
        self.assertTrue(pairs.order_accuracy.between(0,1).all())

    @unittest.skipUnless((DATA/"sensor-panel/context.tsv").exists(),"Prepare aligned input")
    def test_independent_external_fits(self):
        context = pd.read_table(DATA/"sensor-panel/context.tsv")
        original = pd.read_table(DATA/"sensor-panel/personal.tsv")
        pd.testing.assert_frame_equal(original,context[original.columns])
        old = pd.read_csv(DOC/"personal-glucose.csv").query('history=="updated" and variant=="selected"')
        results = pd.read_csv(DOC/"context-scores.csv").query('reference=="previous" and model=="combined"')
        for r in results.itertuples():
            rule = old[(old.test==r.study)&(old.target==r.target)&(old.subset==r.subset)].iloc[0]
            d = context if r.subset=="all" else context[context.carbs.between(1,200)]
            train = d[d.study!=r.study].reset_index(drop=True)
            test = d[d.study==r.study].reset_index(drop=True)
            y = "change" if r.target=="mean" else "peak"
            b = fit(train,y)
            residual = -pd.concat([predictions(g,b,y,rule) for _,g in train.groupby("study")]).sort_index().bias
            prior = predictions(test,b,y,rule)
            design, slopes = [], []
            for x,v in zip(basis(train),basis(test)):
                mu, coef = within(train,x,residual)
                z = v-mu
                z[~np.isfinite(z).all(axis=1)] = 0
                design.append(z)
                slopes.extend(coef)
            err = batch_predictions(test,np.column_stack(design),np.array(slopes),prior.bias.to_numpy())
            sample = prior.assign(model=abs(err)).query("n>0").groupby("person").mean()
            self.assertAlmostEqual(sample.model.mean(),r.model_mae,delta=2e-6)
            self.assertAlmostEqual((sample.err-sample.model).sem(),r.gain_se,delta=2e-6)

    def test_trial_controls(self):
        df = pd.read_csv(DOC/"context-processing.csv").query('evaluation=="excluded_study_transfer"')
        self.assertEqual(len(df),3)
        self.assertTrue((df.source!=df.test).all())
        np.testing.assert_allclose(df.forecast_mae,abs(df.predicted-df.alternative),atol=2e-6)
        df = pd.read_csv(DOC/"context-exercise.csv")
        for r in df.query('analysis=="study_weighted_summary"').itertuples():
            scores = df[(df.model==r.model)&(df.analysis=="held_out_vs_inactive")]
            self.assertAlmostEqual(scores.groupby("study").mae_mg_dl.mean().mean(),r.mae_mg_dl,delta=.011)

    @unittest.skipUnless(BIN.exists(),"Build the executable")
    def test_scenarios(self):
        path = ROOT/"examples/meal-options.tsv"
        output = cli("compare",path)
        self.assertEqual(output,(DOC/"context-example.csv").read_text())
        d = pd.read_csv(io.StringIO(output))
        self.assertEqual(d.carbs_g.iloc[0],d.carbs_g.iloc[1])
        self.assertEqual(d.prior_mean.iloc[0],d.prior_mean.iloc[1])
        self.assertNotEqual(d.context_mean.iloc[0],d.context_mean.iloc[1])
        with TemporaryDirectory() as tmp:
            f = Path(tmp)/"meals.tsv"
            records = path.read_text().splitlines()
            f.write_text("\n".join(records[:7]+list(reversed(records[7:]))))
            self.assertEqual(output.splitlines()[1:],list(reversed(cli("compare",f).splitlines()[1:])))
            f.write_text("\n".join(records+[records[1]]))
            cli("compare",f,expected=2)
            f.write_text("\n".join(records[:7]+[records[7].replace("us168878=150","us168878=-20")]))
            cli("compare",f,expected=2)
        cli("exercise","120","50","20",expected=2)
        cli("processing","whole-to-blended-mixed-fruit","400",expected=2)

    @unittest.skipUnless(BIN.exists(),"Build the executable")
    def test_release(self):
        for command in ["exercise","processing"]:
            self.assertEqual(cli(command),(DOC/f"context-{command}.csv").read_text())
        if (DATA/"sensor-panel/context.tsv").exists():
            for cmd,filename in [("context","context-scores"),("pairs","context-pairs")]:
                self.assertEqual(cli(cmd),(DOC/f"{filename}.csv").read_text())
            self.assertEqual(cli("context-fit"),(ROOT/"data/curated/studies/meal-context.tsv").read_text())
        if (DATA/"personal-processing/hutchins-pairs.tsv").exists():
            self.assertIn("delta,2.514677",cli("processing","calibrate"))
