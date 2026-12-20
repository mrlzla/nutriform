"""Audit independent published anchors for the six single-marker studies."""
from pathlib import Path
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT/"data/build"
REPORT = ROOT/"docs/mediation-papers.csv"
INPUTS = ["mediation/panel", "mediation/breakfast-late", "mediation/bath-paee",
          "mediation-extra/edinburgh", "causal-diet/framingham", "causal-crossover/panel", "feeding/panel"]


def audit():
    panel, late, paee, exercise, fs, cross, feeding = [
        pd.read_table(DATA/(file+".tsv")) for file in INPUTS]
    checks = []

    def path(study, contrast, day, marker, outcome="homa"):
        d = panel[(panel.study == study) & (panel.contrast == contrast) &
                  (panel.day_m == day) & (panel.mediator == marker) & (panel.outcome == outcome)]
        if d.empty or not d.person.is_unique:
            raise ValueError(f"Missing or ambiguous panel slice for {study} {marker}")
        return d

    def add(source, arm, measure, observed, printed, exception=""):
        # Respect printed precision. Never tune tolerances to an observed gap.
        width = 0 if measure.startswith("n ") else .5*10**(-len(printed.partition(".")[2]))
        if not np.isfinite(observed):
            raise ValueError(f"Missing comparison for {source} {measure}")
        status = exception or ("match" if abs(observed-float(printed)) <= width+1e-8 else "review")
        study, locator = source.split(" ", 1)
        checks.append((study, locator, arm, measure, printed, round(float(observed),6), width, status))

    b = path("Breakfast","fasting",7,"activity")
    b = b.merge(late, on=["person","assigned"], how="outer", validate="1:1", indicator=True)
    if not b["_merge"].eq("both").all():
        raise ValueError("Breakfast visits do not align")
    b["average"] = (b.m1+b.week6)/2
    for a, arm, n, kg, first, last, avg in [(0,"breakfast","16","67.0","1455","1443","1449"),
                                            (1,"fasting","17","66.5","1015","998","1007")]:
        d = b[b.assigned == a]
        add("Breakfast Table 1",arm,"n completers",len(d),n)
        add("Breakfast Table 1",arm,"baseline kg",d.weight0.mean(),kg)
        add("Breakfast Fig 1",arm,"n both weeks",d.average.count(),"15")
        for field, printed in [("m1",first),("week6",last),("average",avg)]:
            add("Breakfast Fig 1",arm,field+" activity kcal/d",d[field].mean(),printed)
    add("Breakfast Abstract","breakfast minus fasting","activity kcal/d",
        b[b.assigned==0].average.mean()-b[b.assigned==1].average.mean(),"442")

    carb = path("Bath","lower_carb",28,"weight")
    sugar = path("Bath","lower_sugar",28,"weight")
    if set(carb[carb.assigned==0].person) != set(sugar[sugar.assigned==0].person):
        raise ValueError("Inconsistent MODSUG roster")
    for d, arm, n, kg in [(carb[carb.assigned==0],"MODSUG","18","72.1"),
                          (carb[carb.assigned==1],"LOWCHO","18","73.4"),
                          (sugar[sugar.assigned==1],"LOWSUG","17","69.4")]:
        if set(d.person) != set(paee[paee.arm==arm].person):
            raise ValueError("Bath assignments changed")
        add("Bath Table S1",arm,"n week 4",d.m1.count(),n)
        add("Bath Table S1",arm,"baseline kg week 4 completers",d.loc[d.m1.notna(),"m0"].mean(),kg)
    add("Bath Fig 1","all","n randomized",paee.person.nunique(),"60")
    for visit, low, sugar_effect in [("week4","46","-133"),("week12","-6","-65")]:
        d = paee.dropna(subset=["baseline",visit])
        x = np.column_stack([np.ones(len(d)), d.baseline, d.arm=="LOWCHO", d.arm=="LOWSUG"])
        beta, _, rank, _ = np.linalg.lstsq(x,d[visit],rcond=None)
        if rank != 4:
            raise ValueError("PAEE ANCOVA rank")
        for arm, value, printed in [("LOWCHO",beta[2],low),("LOWSUG",beta[3],sugar_effect)]:
            add("Bath Fig 2A",arm+" minus MODSUG",visit+" adjusted PAEE kcal/d",value,printed)

    def quicki(glucose, insulin):
        # Table 2 prints this index as "HOMA-IR (au)". All six of its means and
        # SDs reproduce QUICKI, 1/(log10 insulin µU/mL + log10 glucose mg/dL),
        # with the published pmol/L insulin divided by 6.945. The assay factor
        # of 6, which the panel uses, misses all six printed means. No HOMA
        # index fits: the arm with twice the insulin has the lowest value.
        return (1/(np.log10(6*insulin/6.945)+np.log10(18*glucose))).mean()

    e = path("Edinburgh","exercise_first",7,"session_fat","ogis")
    for a, arm, n, kg, glucose, insulin, index0, index6, change in [
            (None,"control","9","101.1","5.39","95","0.35","0.34",None),
            (0,"carb_before_exercise","12","95.2","5.48","43","0.37","0.37","-21"),
            (1,"exercise_before_carb","9","98.0","5.72","49","0.37","0.37","25")]:
        d = exercise[exercise.arm == arm]
        add("Edinburgh Table 1",arm,"n training",len(d),n)
        add("Edinburgh Table 1",arm,"baseline kg",d.weight_0.mean(),kg)
        add("Edinburgh Table 2",arm,"baseline glucose mmol/L",d.glucose_0.mean(),glucose)
        add("Edinburgh Table 2",arm,"baseline insulin pmol/L",(6*d.insulin_0).mean(),insulin)
        add("Edinburgh Table 2",arm,"baseline QUICKI printed as HOMA-IR",
            quicki(d.glucose_0,d.insulin_0),index0)
        add("Edinburgh Table 2",arm,"week 6 QUICKI printed as HOMA-IR",
            quicki(d.glucose_6,d.insulin_6),index6)
        if change:
            r = e[e.assigned==a]
            add("Edinburgh Abstract",arm,"OGIS change mL/min/m2",(r.y1-r.y0).mean(),change)

    add("Framingham Table 1","all","n randomized",len(fs),"164")
    add("Framingham Table 1","all","pre-run-in kg",fs.bsl_weight_kg.mean(),"91.5")
    f = path("Framingham","lower_carb",70,"tg","lpir")
    changes = {}
    for a, arm, n, lpir in [(1,"low","53","-5.3"),(None,"moderate","48","-0.02"),(0,"high","46","3.6")]:
        d = fs[fs.arm==arm]
        change = d.end_lpir-d.pwl_lpir
        if a is not None:
            r = f[f.assigned==a]
            np.testing.assert_allclose((r.y1-r.y0).set_axis(r.person).sort_index(),
                                       change.set_axis(d.person).sort_index(), atol=1e-8)
        add("Framingham Table 2",arm,"n LPIR pairs",change.count(),n)
        add("Framingham Table 2",arm,"LPIR change",change.mean(),lpir)
        changes[arm] = change.mean()
    add("Framingham Table 2","low minus high","LPIR change",changes["low"]-changes["high"],"-8.9")

    for study, label, age, effect, comparison in [
            ("UPF","UPF","31.2","508","processed minus unprocessed"),
            ("LCLF","Hall","29.9","689","low carb minus low fat")]:
        seq = path(label,"sequence",14,"insulin")
        d = cross[(cross.study==study)&(cross.endpoint=="energy_intake")]
        entry = feeding[(feeding.study==study)&(feeding.period==1)]
        if sorted(seq.assigned) != sorted(d.index_diet_first) or len(seq)!=len(entry):
            raise ValueError("Crossover sequence counts differ")
        diff = (d.p1-d.p2)*(2*d.index_diet_first-1)
        flag = "released subset" if label=="Hall" else ""
        add(label+" Abstract","both diets","n pairs",diff.count(),"20",flag)
        add(label+" Abstract","all","baseline age years",entry.age.mean(),age,flag)
        add(label+" Abstract",comparison,"intake kcal/d",diff.mean(),effect,flag)
        if label=="UPF":
            add("UPF Table 3","all","baseline glucose mg/dL",seq.y0.mean(),"90.5")
    return pd.DataFrame(checks,columns=["study","locator","group","measure","paper","prepared",
                                        "half_print_unit","status"])


if __name__ == "__main__":
    results = audit()
    results.to_csv(DATA/"mediation-papers.csv", index=False)
    print(results.groupby(["study","status"]).size().to_string())
    print(results[results.status=="review"].to_string(index=False))
