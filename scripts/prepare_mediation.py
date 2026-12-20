"""Build ordered trial records without estimating effects or filling missing visits."""
from pathlib import Path
from hashlib import sha256
import pandas as pd
import requests

from prepare_feeding_panel import archive, read, require
from prepare_causal_panel import hall
from prepare_challenge_dynamics import bath_source, CACHE
from prepare_causal_diet import framingham
from study_registry import MEDIATION_PATH, joint_paths

ROOT = Path(__file__).resolve().parents[1] / "data/build"
OUT = ROOT / "mediation"
BREAKFAST = "https://researchdata.bath.ac.uk/384/2/Lean_Data_for_Archive_AJCN.xlsx"
DIGEST = "49a55a81849f547e4a422363caac8b1cbebf0ec2036ad1fd17937809d9a4e6f8"
HEADER = ["study","contrast","person","assigned","day_m","day_y","mediator","outcome",
          "weight0","m0","m1","y0","y1","insulin0","insulin1"]


KEY = list(MEDIATION_PATH)


def schedule():
    plan = pd.read_table(ROOT.parent/"curated/studies/mediation-paths.tsv")
    require(not plan.duplicated(KEY).any() and plan.day_m.gt(0).all()
            and plan.day_m.lt(plan.day_y).all(), "Invalid mediation schedule")
    joint_paths(set(plan[KEY].itertuples(index=False, name=None)))
    return plan


def validate_paths(frame):
    paths = frame[KEY].drop_duplicates().merge(schedule(), on=KEY, how="outer", indicator=True)
    missing = paths.loc[paths["_merge"] != "both", KEY+["_merge"]]
    require(missing.empty, f"Unexpected or missing pathways: {missing.to_dict('records')}")


def rows(study, contrast, person, arm, weight, mday, yday, exposures, endpoints):
    require(0 < mday < yday, "Out-of-order measurement windows")
    for marker, (m0,m1) in exposures.items():
        for outcome, values in endpoints.items():
            yield [study,contrast,person,int(arm),mday,yday,marker,outcome,weight,m0,m1,*values,
                   *([None,None] if len(values)==2 else [])]


def breakfast():
    p = OUT/"breakfast.xlsx"
    if p.exists():
        content = p.read_bytes()
    else:
        response = requests.get(BREAKFAST,timeout=60)
        response.raise_for_status()
        content = response.content
    require(sha256(content).hexdigest()==DIGEST,"Breakfast archive changed")
    if not p.exists():
        p.write_bytes(content)
    d = pd.read_excel(p,sheet_name="Sheet1").dropna(subset=["Participant Code"])
    require(d["Participant Code"].is_unique and
            d["Treatment Group"].value_counts().to_dict()=={"Fasting":17,"Breakfast":16},
            "Unexpected breakfast roster")
    for j,(_,r) in enumerate(d.iterrows(),1):
        m = {"cgm_mean":(None,r.iloc[119]*18), "cgm_cv":(None,r.iloc[121]),
             "cgm_peak":(None,r.iloc[117]*18), "activity":(None,r.iloc[53])}
        y = {"homa":(r.iloc[101]*18,r.iloc[102]*18,r.iloc[103]/6,r.iloc[104]/6),
             "matsuda":(r.iloc[107],r.iloc[108]), "adipose_si":(r.iloc[115],r.iloc[116]),
             "nefa":(r.iloc[79],r.iloc[80])}
        yield from rows("Breakfast","fasting",j,r["Treatment Group"]=="Fasting",r.iloc[5],7,42,m,y)


def nih():
    from prepare_causal_panel import HEADER as ASSAYS
    with archive("LCLF") as z:
        base=read(z,"baseline").set_index("id").sort_index()
        day7=read(z,"deltabw").query("day==7").set_index("id")
        meals=read(z,"foodsnackday")
        sensor=read(z,"cgm")
    # Dated records only. All-day trial means could contain the outcome window.
    early=sensor.merge(meals[["id","date","day","diet"]],on=["id","date"],validate="1:1")
    require(early.diet_x.eq(early.diet_y).all(),"Sensor alignment")
    cgm=early.query("day>=1 and day<=7").groupby("id").filter(lambda g:len(g)>=5)
    summaries=cgm.groupby("id")[["glumean","glucv"]].mean().reindex(base.index)
    require(day7.index.is_unique and day7.diet.reindex(base.index).eq(base.firstdiet).all(),
            "Ambiguous day 7")
    for (key,b),record in zip(base.iterrows(),hall(),strict=True):
        a=dict(zip(ASSAYS,record,strict=True))
        require((b.firstdiet=="LC")== (a["arm"]=="low") and a["weight_before"]==b.weight,
                "ID mismatch in NIH assignment")
        exposures={"weight":(b.weight,b.weight+day7.loc[key,"deltabw"])}
        endpoints={k:(a[k+"_before"],a[k+"_after"]) for k in ["glucose","insulin","peptide","nefa","tg","hdl","lpir"]}
        endpoints["homa"]=(*endpoints["glucose"],endpoints["insulin"][0],
                           endpoints["insulin"][1] if a["same_draw"] else None)
        yield from rows("Hall","lower_carb",a["person"],a["arm"]=="low",b.weight,7,14,exposures,endpoints)
        c={"cgm_mean":(None,summaries.loc[key,"glumean"]),"cgm_cv":(None,summaries.loc[key,"glucv"])}
        yield from rows("Hall","lower_carb",a["person"],a["arm"]=="low",b.weight,7,14,c,{"homa":endpoints["homa"]})


def hengist():
    CACHE.mkdir(parents=True,exist_ok=True)
    raw=pd.read_excel(bath_source(),sheet_name="Sheet1",header=None)
    require(raw.iat[5,286]=="Self-reported body mass" and raw.iat[4,286]=="Week 1" and
            raw.iat[5,1306]=="Mean glucose" and raw.iat[5,1308]=="Glycaemic variability" and
            raw.iat[4,1308]=="Week 4","Check timing")
    require(raw.iloc[7:,1].is_unique and raw.iloc[7:,2].value_counts().to_dict()==
            {"LOWCHO":22,"MODSUG":20,"LOWSUG":18},"Bath assignments")
    for j,(_,source) in enumerate(raw.iloc[7:].iterrows(),1):
        r=pd.to_numeric(source,errors="coerce")
        for arm,contrast in [("LOWCHO","lower_carb"),("LOWSUG","lower_sugar")]:
            if source[2] not in (arm,"MODSUG"):
                continue
            active=source[2]==arm
            def output(g,i,c,f,t):
                return {"glucose":(18*r[502],18*r[g]),"insulin":(r[475]/6,r[i]/6),
                        "peptide":(r[706]/1000,r[c]/1000),"nefa":(r[634],r[f]),
                        "homa":(18*r[502],18*r[g],r[475]/6,r[i]/6),"tg":(88.57*r[601],88.57*r[t])}
            early=output(513,484,711,643,612)
            early["hdl"]=(r[773]*38.67,r[1022]*38.67)
            later=output(524,493,716,652,623)
            # Self-reports use their own matching baseline scale.
            yield from rows("Bath",contrast,j,active,r[285],7,28,{"weight":(r[285],r[286])},early)
            markers={"weight":(r[16],r[25]),"fat":(r[45]/1000,r[55]/1000),
                     "nefa":early["nefa"],"peptide":early["peptide"],
                     "insulin":early["insulin"],"leptin":(r[694],r[695]),
                     "muscle_glut4":(None,r[1339]),"adipose_glut4":(None,r[1361]),
                     "muscle_pdk4":(None,r[1344]),"adipose_hsl":(None,r[1367]),
                     "bcaa":(r[831]*1000,r[1080]*1000)}
            if r[1304]>=4:
                markers.update(cgm_mean=(None,18*r[1306]),cgm_cv=(None,r[1308]))
            else:
                markers.update(cgm_mean=(None,None),cgm_cv=(None,None))
            yield from rows("Bath",contrast,j,active,r[16],28,84,markers,{"homa":later["homa"]})
            yield from rows("Bath",contrast,j,active,r[16],28,84,{"weight":markers["weight"]},
                            {"tg":later["tg"],"leptin":(r[694],r[696])})


def fs():
    d=framingham()
    for r in d.itertuples():
        if r.arm=="moderate":
            continue
        def pair(field,end="end"):
            return getattr(r,"pwl_"+field),getattr(r,end+"_"+field)
        m={"weight":pair("weight_kg","mid"),"leptin":pair("leptin_ng_ml","mid"),
           "tg":pair("tg_mg_dl","mid")}
        yield from rows("Framingham","lower_carb",r.person,r.arm=="low",r.pwl_weight_kg,
                        70,140,m,{"lpir":pair("lpir")})
        yield from rows("Framingham","lower_carb",r.person,r.arm=="low",r.pwl_weight_kg,
                        70,140,{"weight":m["weight"]},{"tg":pair("tg_mg_dl"),
                        "hdl":pair("hdl_mg_dl"),"leptin":pair("leptin_ng_ml")})


def exercise():
    d=pd.read_table(ROOT/"mediation-extra/edinburgh.tsv")
    require(d.id.is_unique and len(d)==30,"Exercise roster")
    for j,r in enumerate(d.itertuples(),1):
        if r.arm=="control":
            continue
        m={"weight":(r.weight_0,r.weight_3),"waist":(r.waist_0,r.waist_3),
           "peak_fat":(r.peak_fat_0,r.peak_fat_3)}
        out={"ogis":(r.ogis_0 if r.ogis_complete else None,r.ogis_6),
             "homa":(18*r.glucose_0,18*r.glucose_6,r.insulin_0,r.insulin_6)}
        for day,mediator in [(21,m),(7,{"session_fat":(None,r.lipid_exercise_week1)})]:
            yield from rows("Edinburgh","exercise_first",j,r.arm=="exercise_before_carb",
                            r.weight_0,day,42,mediator,out)


def sequences(study):
    from prepare_causal_crossover import linked_visits, DIETS
    base, first, assays = linked_visits(study)
    active, control = DIETS[study]
    for person, key in enumerate(base.index,1):
        a = first.loc[key]
        b = control if a==active else active
        entry = assays.loc[(key,"BA")]
        early = assays.loc[(key,a)]
        end = assays.loc[(key,b)]
        markers = {name:(entry[column],early[column]) for name,column in
                   [("liver","liver_pdff"),("nefa","fasting_nefa"),
                    ("insulin","fasting_insulin"),("peptide","fasting_c_peptide")]}
        # Reject the split-date insulin/C-peptide pair. Never replace a
        # missing assay with a value from a different study period.
        if pd.notna(early.fasting_homa_ir) and pd.notna(entry.fasting_homa_ir):
            markers["ci_ratio"] = (entry.fasting_c_peptide/entry.fasting_insulin,
                                   early.fasting_c_peptide/early.fasting_insulin)
        else:
            markers["ci_ratio"] = (None,None)
        y = {"homa":(entry.fasting_glucose,end.fasting_glucose,
                     entry.fasting_insulin,end.fasting_insulin)}
        yield from rows("Hall" if study=="LCLF" else "UPF","sequence",person,
                        a==active,base.loc[key,"weight"],14,28,markers,y)


def main():
    OUT.mkdir(parents=True,exist_ok=True)
    frame=pd.DataFrame([*breakfast(),*nih(),*hengist(),*fs(),*exercise(),*sequences("UPF"),*sequences("LCLF")],columns=HEADER)
    require(not frame.duplicated(HEADER[:3]+HEADER[4:8]).any(), "Duplicate pathway")
    require(frame.day_m.lt(frame.day_y).all(),"Non-sequential records")
    validate_paths(frame)
    frame.to_csv(OUT/"panel.tsv",sep="\t",index=False,na_rep="NA",float_format="%.9f")
    print(frame.groupby(["study","contrast"]).person.nunique().to_string())


if __name__=="__main__":
    main()
