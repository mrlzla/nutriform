"""Align prior assays, early diet and held-out follow-up. Lean fits and evaluates."""
from pathlib import Path
import pandas as pd

from prepare_challenge_dynamics import bath_source, CACHE
from prepare_feeding_panel import archive, read, require
from prepare_tracer_ir import book, BUILD
from study_registry import adipose_meals, validate_counts

ROOT = Path(__file__).resolve().parents[1] / "data/build/intervention-ir"
COLUMNS = ["study","person","base_g","base_i","base_f","base_c","prior_g","prior_i","prior_f","prior_c",
           "prior_g120","fat_kg","fat_change_kg","weight_change_kg","carb_share","liver","later_g",
           "later_i","later_g120","later_f"]


def nih(study):
    upf = study == "UPF"
    with archive(study) as z:
        roster = read(z,"baseline").set_index("id")
        meals = read(z,"dailyintake" if upf else "foodsnackday")
        fat = read(z,"deltafm" if upf else "deltabc")
        liver = read(z,"liverfat" if upf else "liver")
        weight = read(z,"deltabw")
        blood = read(z,"bloodpartone" if upf else "labblood")
        ogtt = read(z,"ogttgraph" if upf else "bloodseries")
    require(roster.index.is_unique and set(roster.index)==set(meals.id), "Unexpected NIH roster")
    periods = meals.assign(period=1+(meals.day-meals.daysondiet)/14)
    require(set(periods.period)=={1,2} and not periods.duplicated(["id","day"]).any(),"Unordered days")
    arms = periods.groupby(["id","period"]).diet.agg(lambda x:x.unique().item()).unstack()
    require((arms[1]!=arms[2]).all(),"Expected crossover")
    food = meals[meals.day.between(15,21)]
    require(food.groupby("id").ei.count().eq(7).all(),"Expected seven diet days")
    macros = food.groupby("id")[["cho_kcal","protein_kcal","fat_kcal" if upf else "fatkcal"]].sum()
    frac = macros.cho_kcal / macros.sum(axis=1)
    if upf:
        blood = blood.rename(columns={"flag":"marker","observedvalue":"value"})
        codes = [6,36,35,34]
        aliases = {"BaseLine":"BA","Unproces":"UNPROC","Processe":"PROC","Ultraproc":"PROC",
                   "Unproc":"UNPROC","Processed":"PROC","Unprocessed":"UNPROC","UltraPro":"PROC"}
        lipid, change = "pdff_bht2t1","deltafm141"
        ogtt = ogtt.rename(columns={"glucose":"response"})
    else:
        blood = blood.rename(columns={"observationname":"marker"})
        codes = ["Glucose","Insulin","Free Fatty Acids,Serum","C-Peptide, Serum"]
        aliases = {}
        # The day-13 LC label coincides with the site's baseline scan day.
        liver = liver[liver.daysinstudy.gt(13)]
        lipid,change = "bh_mrs_pdff","deltafm"
        fat = fat[fat.dexavisit.eq(3)]
        ogtt = ogtt.rename(columns={"value":"response"})
        require(set(ogtt.testname)=={"OGTT Test Glucose Serial -"},"Unexpected glucose test")
    keys = ["id","diet"]
    for table in (blood,ogtt,fat,liver):
        table["diet"] = table.diet.replace(aliases)
    blood = blood[blood.id.isin(roster.index)&blood.marker.isin(codes)]
    invalid = set()
    if not upf:
        # A multi-day fasting panel is not a single draw.
        invalid = set(blood.groupby(keys).day.nunique().loc[lambda s:s>1].index)
        for t in (blood,ogtt):
            for r in t.itertuples():
                if r.diet=="BA":
                    require(r.day==1, "Entry timestamp")
                else:
                    require((r.day<=15 if r.diet==arms.loc[r.id,1] else r.day>21), "Day-21 cutoff")
    labs = blood.pivot(index=keys,columns="marker",values="value").reindex(columns=codes)
    post = ogtt[ogtt.time.eq(120)].set_index(keys).response
    fm = fat.set_index(keys)[change]
    pdff = liver.set_index(keys)[lipid]
    dw = weight[weight.day.eq(14)].set_index(keys).deltabw
    require(all(x.index.is_unique for x in [post,fm,pdff,dw]),"Ambiguous measurement")
    for j,key in enumerate(sorted(roster.index),1):
        a,b = (key,arms.loc[key,1]),(key,arms.loc[key,2])
        if any(k in invalid for k in [(key,"BA"),a,b]):
            continue
        yield [study,j,*labs.loc[(key,"BA")],*labs.loc[a],post.loc[a],roster.loc[key,"fm"],
               fm.get(a),dw.loc[a],frac.loc[key],pdff.get(a),*labs.loc[b].iloc[:2],post.loc[b],labs.loc[b].iloc[2]]


def bath_data():
    CACHE.mkdir(parents=True,exist_ok=True)
    raw = pd.read_excel(bath_source(),sheet_name="Sheet1",header=None)
    d = raw.iloc[7:].apply(pd.to_numeric,errors="coerce")
    require(len(d)==60 and d[1].is_unique, "Unexpected Bath IDs")
    for start,marker in [(475,"Insulin"),(502,"Glucose"),(634,"NEFA"),(706,"C-peptide")]:
        require(raw.iloc[5,start]==marker,"Bath assay changed")
    for col,name in [(519,"Week 4"),(530,"Week 12")]:
        require(raw.iloc[2,col]=="120 min" and raw.iloc[4,col]==name,"Expected 120-minute test")
    require(all(raw.iloc[4,i]=="Week 5" for i in range(355,362)),"Diet window changed")
    return d


def bath(d):
    for j,(_,r) in enumerate(d.iterrows(),1):
        carb = sum(r[i] for i in range(355,360))*4
        total = carb + 9*r[360] + 4*r[361]
        yield ["Bath",j,r[502]*18,r[475]/6,r[634],r[706]/1000,
               r[513]*18,r[484]/6,r[643],r[711]/1000,r[519]*18,
               r[45]/1000,(r[55]-r[45])/1000,r[25]-r[16],carb/total if total>0 else None,None,
               r[524]*18,r[493]/6,r[530]*18,r[652]]


def meal_panel(d, minutes):
    # Absolute FFA values are used only as within-visit ratios in Lean.
    for j,(_,r) in enumerate(d.iterrows(),1):
        for visit,start,fa in [(0,475,634),(1,493,652)]:
            for k,t in enumerate(minutes):
                yield ["Bath",j,visit,t,r[start+k]/6,r[fa+k],r[(568 if visit==0 else 590)+k]]
    BUILD.mkdir(parents=True,exist_ok=True)
    w = book("cold.xlsx")["Figure 2"]
    for visit,base in [(0,7),(1,24)]:
        for j in range(1,10):
            require(w.cell(base+j-1,1).value==j,"Cold visit ID mismatch")
            for k,t in enumerate(minutes):
                for i in (15,41):
                    require(w.cell(base-1,i+k).value==f"T{t}","Cold timing mismatch")
                yield ["Cold",j,visit,t,w.cell(base+j-1,15+k).value,
                       w.cell(base+j-1,41+k).value,None]


def validate_meal_panel(meal, studies):
    require(not meal.duplicated(["study", "person", "visit", "minute"]).any(), "Nonunique meals")
    validate_counts(studies, ("study",), meal[["study", "person"]]
                    .drop_duplicates().to_dict("records"), "Adipose meal panel")
    minutes = studies[0]["minutes"]
    expected = {(visit, minute) for visit in (0, 1) for minute in minutes}
    for key, group in meal.groupby(["study", "person"]):
        observed = set(group[["visit", "minute"]].itertuples(index=False, name=None))
        require(observed == expected, f"{key}: incomplete visits or unexpected meal minutes")


def main():
    ROOT.mkdir(parents=True,exist_ok=True)
    d = bath_data()
    panel = pd.DataFrame([*nih("UPF"),*nih("LCLF"),*bath(d)],columns=COLUMNS)
    panel = panel.dropna(subset=[c for c in COLUMNS if c!="liver"])
    require(not panel.duplicated(["study","person"]).any(),"Nonunique people")
    require(panel.groupby("study").size().to_dict()=={"Bath":39,"UPF":18,"LCLF":14},"Unexpected visit counts")
    panel.to_csv(ROOT/"panel.tsv",sep="\t",index=False,na_rep="NA",float_format="%.9f")
    studies = adipose_meals()
    meal = pd.DataFrame(meal_panel(d, studies[0]["minutes"]),columns=["study","person","visit","minute","insulin","ffa","glycerol"])
    for col in ["insulin","ffa","glycerol"]:
        meal[col] = pd.to_numeric(meal[col],errors="coerce")
    good = (meal.insulin.gt(0)&meal.ffa.gt(0)).groupby([meal.study,meal.person]).transform("all")
    meal = meal[good]
    validate_meal_panel(meal, studies)
    meal.to_csv(ROOT/"meals.tsv",sep="\t",index=False,na_rep="NA",float_format="%.9f")
    print("Sequential complete cases",panel.groupby("study").person.count().to_dict())
    print("Complete FFA challenges",meal.groupby("study").person.nunique().to_dict())


if __name__=="__main__":
    main()
