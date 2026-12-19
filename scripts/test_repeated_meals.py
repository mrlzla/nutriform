"""Independent numerical checks of the Lean challenge estimates and CLI."""
import csv
import io
import itertools
from pathlib import Path
import subprocess
import tempfile
import unittest

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".lake/build/bin/nutriform"
DATA = ROOT / "data/build/repeated/visits.tsv"
CONTEXT = ROOT / "data/build/sensor-panel/prior-day.tsv"
DOC = ROOT / "docs"
SCORES = DOC / "challenge-repeats.csv"


def outcomes(record):
    g = np.array(record[4:], dtype=float)
    y = g - g[0]
    # Insert each zero crossing before integrating the positive piece.
    t = np.arange(9) * 15
    ix = np.flatnonzero(y[1:] * y[:-1] < 0)
    x = np.sort(np.r_[t, t[ix] - 15*y[ix] / np.diff(y)[ix]])
    z = np.interp(x, t, y).clip(min=0)
    return ((y[:-1]+y[1:]).sum()/16, y.max(), (np.diff(x) @ (z[:-1]+z[1:]))/2)


def samples(use_last):
    frame = pd.read_table(DATA).sort_values("minute")
    groups = {}
    for (study, person, food), visits in frame.groupby(["study", "person", "food"]):
        if len(visits) < 2:
            continue
        a, b = visits.iloc[0].tolist(), visits.iloc[-1 if use_last else 1].tolist()
        assert b[3] - a[3] >= 720
        pair = np.array([outcomes(a), [b[4]-a[4]]*3, outcomes(b)])
        groups.setdefault((study, person), []).append((food, a[3], b[3], pair))
    for (study, person), entries in groups.items():
        for _, _, _, pair in entries:
            yield study, person, "repeat", pair
        for a, b in itertools.combinations(sorted(entries), 2):
            if max(a[1], b[1]) + 120 <= min(a[2], b[2]):
                yield study, person, "contrast", b[3]-a[3]


def refit(frame, held, contrast):
    train = frame[frame.study != held].copy()
    test = frame[frame.study == held].copy()
    scale = train.groupby("study").person.transform("nunique") * train.groupby(
        ["study", "person"]).person.transform("size")
    weight = 1 / scale
    wt = weight.to_numpy() / weight.mean()
    design = np.column_stack((np.ones(len(train)), train.x, train.d))
    new = np.column_stack((np.ones(len(test)), test.x, test.d))
    if contrast:
        design[:, 0] = new[:, 0] = 0

    def solve(columns):
        # Reflecting both signs doubles the data term in the Lean fit.
        penalty = 1e-6 / (2 if contrast else 1)
        matrix = design[:, columns] * np.sqrt(wt[:, None])
        x = np.vstack([matrix, np.diag([0]+[np.sqrt(penalty)]*(len(columns)-1))])
        y = np.r_[train.y.to_numpy()*np.sqrt(wt), np.zeros(len(columns))]
        return np.linalg.lstsq(x, y, rcond=None)[0]

    coeff = solve([0, 1, 2])
    fitted = new @ coeff
    losses = pd.DataFrame(dict(copy_mae=abs(test.x-test.y), fit_mae=abs(fitted-test.y),
                               source_mean_mae=abs(test.y-(0 if contrast else np.average(train.y, weights=wt))),
                               prior_only_mae=abs(test.y-new[:, [0, 1]] @ solve([0, 1])),
                               baseline_only_mae=abs(test.y-new[:, [0, 2]] @ solve([0, 2]))))
    if contrast:
        for name, response in [("copy_order", test.x), ("fit_order", fitted)]:
            losses[name] = (1 + np.sign(response*test.y))/2
    people = losses.groupby(test.person).mean()
    gain = people.copy_mae - people.fit_mae
    return dict(**people.mean().to_dict(), gain=gain.mean(), gain_se=gain.sem(),
                intercept=coeff[0], prior_coef=coeff[1], pre_change_coef=coeff[2],
                n_train=train[["study", "person"]].drop_duplicates().shape[0],
                n_test=len(people), pairs=len(test))


class ChallengeEstimates(unittest.TestCase):
    def test_published_denominators(self):
        scores = pd.read_csv(SCORES)
        self.assertEqual(len(scores.drop_duplicates(["test", "visit", "target", "task"])), 30)
        primary = scores.query("visit=='second' and task=='repeat' and target=='mean_rise_mg_dl'")
        self.assertEqual(primary.n_test.sum(), 842)
        self.assertEqual(primary.pairs.sum(), 1527)
        np.testing.assert_allclose(scores.copy_mae-scores.fit_mae, scores.gain, atol=1.1e-6)

    @unittest.skipUnless(DATA.exists(), "Prepare public repeated challenges")
    def test_all_excluded_study_fits(self):
        scores = pd.read_csv(SCORES)
        for visit in ["second", "last"]:
            raw = list(samples(visit == "last"))
            for k, target in enumerate(["mean_rise_mg_dl", "peak_rise_mg_dl", "positive_iauc_mg_min_dl"]):
                frame = pd.DataFrame([(s, i, task, *v[:, k]) for s, i, task, v in raw],
                                     columns=["study", "person", "task", "x", "d", "y"])
                for row in scores[(scores.visit == visit) & (scores.target == target)].itertuples():
                    result = refit(frame[frame.task == row.task], row.test, row.task == "contrast")
                    for col, value in result.items():
                        with self.subTest(visit=visit, target=target, task=row.task, test=row.test, col=col):
                            self.assertAlmostEqual(getattr(row, col), value, delta=1e-6)


@unittest.skipUnless(BIN.exists(), "Build nutriform first")
class ChallengeCLI(unittest.TestCase):
    def cli(self, *args, valid=True):
        p = subprocess.run([BIN, "personal", *args], cwd=ROOT, text=True, capture_output=True)
        self.assertEqual(p.returncode == 0, valid, p.stderr)
        return p.stdout

    @unittest.skipUnless(DATA.exists(), "Prepare public repeated challenges")
    def test_repeat_exports(self):
        for suffix in ["repeats", "third", "noise", "peers"]:
            args = [] if suffix == "repeats" else [suffix]
            self.assertEqual(self.cli("repeats", *args), (DOC / f"challenge-{suffix}.csv").read_text())
        self.assertEqual(self.cli("repeats", "calibrate"),
                         (ROOT / "data/curated/studies/repeat-model.tsv").read_text())

    def test_controlled_experiments(self):
        for name, ext in [("sequence", "csv"), ("digestion", "txt")]:
            self.assertEqual(self.cli(name), (DOC / f"challenge-{name}.{ext}").read_text())
        self.assertTrue(self.cli("sequence", "180", "c-v+p", "v-p-c"))
        self.assertTrue(self.cli("digestion", "unblended-vs-soup"))

    @unittest.skipUnless(CONTEXT.exists(), "Prepare public sensor panel")
    def test_context(self):
        self.assertEqual(self.cli("prior-day"), (DOC / "challenge-prior-day.csv").read_text())
        self.assertTrue(self.cli("prior-day", "scenario", "fitbit-sleep-efficiency",
                                 "examples/synthetic-prior-day.tsv"))

    def test_local_tools(self):
        plan = list(csv.DictReader(io.StringIO(self.cli("experiment", "plan", "6", "mean")), delimiter="\t"))
        self.assertEqual(len(plan), 12)
        for i in range(6):
            rows = plan[i*2:i*2+2]
            self.assertEqual({r["arm"] for r in rows}, {"A", "B"})
            self.assertEqual({r["block"] for r in rows}, {str(i+1)})
        self.assertIn("22.953591", self.cli("repeats", "predict", "mean", "25", "100", "105"))
        example = ROOT / "examples/paired-meals.tsv"
        self.assertIn("0.218750", self.cli("experiment", "analyze", example))
        with tempfile.TemporaryDirectory() as tmp:
            f = Path(tmp) / "incomplete.tsv"
            f.write_text("\n".join(example.read_text().splitlines()[:-1]))
            self.cli("experiment", "analyze", f, valid=False)


if __name__ == "__main__":
    unittest.main()
