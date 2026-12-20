"""Randomized arm and paired assay alignment. No second NIH period in this panel."""
from pathlib import Path
import math
import pandas as pd

from prepare_challenge_dynamics import bath_source, CACHE
from prepare_feeding_panel import archive, read, require
from prepare_causal_diet import framingham
from study_registry import TRIAL_ARM, trial_design, validate_counts

OUT = Path(__file__).resolve().parents[1] / "data/build/causal"
META = ["study", "person", "arm", "week", "same_draw"]
MARKERS = ["weight", "fat", "glucose", "insulin", "peptide", "nefa", "tg", "hdl", "leptin",
           "lpir", "leucine", "isoleucine", "valine", "liver", "glycogen"]
FOLDS = ["muscle_glut4","muscle_akt","muscle_pdk4","adipose_glut4","adipose_hsl","adipose_lpl"]
HEADER = META + [k+s for k in MARKERS for s in ("_before","_after")] + FOLDS


def pack(study, person, arm, week, pairs, same=True, folds=None):
    require(set(pairs) <= set(MARKERS), "Unknown measurement")
    values = [v for k in MARKERS for v in pairs.get(k, (None,None))]
    return [study,person,arm,week,int(same),*values,*(folds if folds is not None else [None]*len(FOLDS))]


def hall():
    with archive("LCLF") as z:
        roster = read(z,"baseline").set_index("id")
        blood = read(z,"labblood")
        nmr = read(z,"metaboprofile")
        weight = read(z,"deltabw")
        fat = read(z,"deltabc")
        liver = read(z,"liver")
        menu = read(z,"foodsnackday")
    arms, _ = trial_design()
    labels = {"low": "LC", "high": "LF"}
    first_counts = {labels[arm["arm"]]: arm["people"]
                    for arm in arms if arm["study"] == "Hall" and arm["week"] == 2}
    require(roster.index.is_unique and roster.firstdiet.value_counts().to_dict() == first_counts,
            "Unexpected first assignments")
    first = menu[menu.day.eq(1)].set_index("id").diet
    require(first.reindex(roster.index).eq(roster.firstdiet).all(),"First diet mismatch")
    weight = weight[weight.day.eq(14)].set_index("id")
    fat = fat[fat.dietphase.eq(1) & fat.dexavisit.eq(3)].set_index("id")
    for frame in [weight,fat]:
        require(frame.index.is_unique and frame.diet.reindex(roster.index).eq(roster.firstdiet).all(),
                "Day-14 composition and sequence disagree")
    blood = blood[blood.id.isin(roster.index)]
    blood = blood[blood.diet.eq("BA") | blood.diet.eq(blood.id.map(first))]
    require(blood.day.isin([1,12,14,15]).all(),"Late blood sample")
    lab = blood.pivot(index=["id","diet"],columns="observationname",values="value")
    day = blood.pivot(index=["id","diet"],columns="observationname",values="day")
    nmr = nmr[nmr.nvisits.isin([1,2])]
    require((nmr.diet.eq("BA") | nmr.diet.eq(nmr.id.map(first))).all(), "NMR visit mismatch")
    nmr = nmr.set_index(["id","diet"])
    liver = liver[liver.diet.eq("Baseline") |
                  (liver.diet.eq(liver.id.map(first)) & liver.daysinstudy.between(14,28))]
    liver = liver.set_index(["id","diet"]).bh_mrs_pdff*100
    require(nmr.index.is_unique and liver.index.is_unique,"Duplicate NMR or MRS")
    for person,(key,base) in enumerate(roster.sort_index().iterrows(),1):
        a,b = (key,"BA"),(key,base.firstdiet)
        same = all(day.loc[v,["Glucose","Insulin","C-Peptide, Serum","Free Fatty Acids,Serum"]].nunique()==1
                   for v in [a,b])
        pairs = {"weight":(base.weight,base.weight+weight.loc[key,"deltabw"]),
                 "fat":(base.fm,base.fm+fat.loc[key,"deltafm"]),
                 "liver":(liver.get((key,"Baseline")),liver.get(b))}
        for name,field in [("glucose","Glucose"),("insulin","Insulin"),("peptide","C-Peptide, Serum"),
                           ("nefa","Free Fatty Acids,Serum"),("tg","Triglycerides"),("hdl","HDL Cholesterol")]:
            pairs[name] = lab.loc[a,field],lab.loc[b,field]
        for name in ["lpir","leucine","isoleucine","valine"]:
            field = "lp4_17_" + ("lpir4" if name=="lpir" else name)
            pairs[name] = nmr.loc[a,field], nmr.loc[b,field]
        yield pack("Hall",person,"low" if base.firstdiet=="LC" else "high",2,pairs,same)


def bath():
    CACHE.mkdir(exist_ok=True,parents=True)
    raw = pd.read_excel(bath_source(),sheet_name="Sheet1",header=None)
    arms = raw.iloc[7:,2].map({"LOWCHO":"low","MODSUG":"high","LOWSUG":"sugar"})
    require(arms.notna().all() and raw.iloc[7:,1].is_unique,"Bath roster")
    # Column numbers are zero-based. Check visit, assay and unit before using values.
    spec = {
        "weight":([16,25,34],"Body mass (kg)","kg",1),
        "fat":([45,55,65],"DXA Fat mass (g)","g",.001),
        "insulin":([475,484,493],"Insulin","pmol/L",1/6),
        "glucose":([502,513,524],"Glucose","mmol/L",18),
        "peptide":([706,711,716],"C-peptide","pg/mL",.001),
        "nefa":([634,643,652],"NEFA","mmol/L",1),
        "tg":([601,612,623],"Triacylglycerol","mmol/L",88.57),
        "hdl":([773,1022],"HDL cholesterol","mmol/l",38.67),
        "leptin":([694,695,696],"Leptin","ng/mL",1),
        "leucine":([833,1082],"Leucine","mmol/l",1000),
        "isoleucine":([832,1081],"Isoleucine","mmol/l",1000),
        "valine":([834,1083],"Valine","mmol/l",1000),
        "glycogen":([1286,1287,1288],"Muscle glycogen","mmol glycosyl units/kd dry mass",1),
    }
    for cols,label,unit,_ in spec.values():
        for i,col in enumerate(cols):
            require(str(raw.iat[4,col]).strip()==["Baseline","Week 4","Week 12"][i] and
                    raw.iat[5,col]==label and raw.iat[6,col]==unit, f"Unexpected {label} at {col}")
    fold_cols = [[1339,1336,1344,1361,1367,1360],[1351,1348,1356]]
    for j,cols in enumerate(fold_cols):
        for i,col in enumerate(cols):
            require(raw.iat[2,col]==("Muscle" if i<3 else "Adipose") and
                    raw.iat[4,col]==["Week 4","Week 12"][j] and raw.iat[6,col]=="Fold-change" and
                    raw.iat[5,col]==["GLUT4","Akt","PDK4","GLUT4","HSL","LPL"][i], "Tissue assay changed")
    for person,(row,arm) in enumerate(arms.items(),1):
        v = pd.to_numeric(raw.iloc[row],errors="coerce")
        for j,week in enumerate([4,12]):
            pairs = {key:(v[cols[0]]*factor,v[cols[j+1]]*factor)
                     for key,(cols,_,_,factor) in spec.items() if j+1<len(cols)}
            fold = [v[c] for c in fold_cols[j]]
            yield pack("Bath",person,arm,week,pairs,folds=fold+[None]*(6-len(fold)))


def fs():
    for r in framingham().itertuples():
        pairs = {k:(getattr(r,"pwl_"+column),getattr(r,"end_"+column))
                 for k,column in [("weight","weight_kg"),("tg","tg_mg_dl"),("hdl","hdl_mg_dl"),
                                  ("leptin","leptin_ng_ml"),("lpir","lpir")]}
        yield pack("Framingham",r.person,r.arm,20,pairs)


def validate_panel(frame):
    arms, _ = trial_design()
    require(not frame.duplicated(["study", "person", "week"]).any(), "Duplicate trial assignment")
    records = frame[META].to_dict("records")
    validate_counts(arms, TRIAL_ARM, records, "Trial panel")
    persons = {(row["study"], row["week"], row["person"]): row["arm"] for row in records}
    previous = {(arm["study"], arm["week"], arm["arm"]): arm["prior_week"] for arm in arms}
    for row in records:
        study, week, person, arm = (row["study"], row["week"], row["person"], row["arm"])
        prior = previous[study, week, arm]
        require(not prior or persons.get((study, prior, person)) == arm,
                f"{study} week {week} participant {person}: missing matching assignment at week {prior}")


def main():
    OUT.mkdir(exist_ok=True,parents=True)
    df = pd.DataFrame([*hall(),*bath(),*fs()],columns=HEADER)
    validate_panel(df)
    values = df.iloc[:,len(META):].stack().dropna()
    require(values.map(math.isfinite).all() and (values>=0).all(),"Invalid concentrations")
    df.to_csv(OUT/"panel.tsv",index=False,sep="\t",na_rep="NA",float_format="%.9f")
    print(df.groupby(["study","week","arm"]).size().to_string())


if __name__=="__main__":
    main()
