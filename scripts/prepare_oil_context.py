"""Join deidentified US recalls to EPA recipes, processing labels and mortality.
Prepare numeric analysis inputs only. No regression or prediction here.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
import numpy as np
import pandas as pd
import requests

ROOT = Path(__file__).resolve().parents[1] / "data/build/oil-context"
CDC = "https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/{}/DataFiles/{}_{}.xpt"
MORT = ("https://ftp.cdc.gov/pub/Health_Statistics/NCHS/datalinkage/linked_mortality/"
        "NHANES_{}_{}_MORT_2019_PUBLIC.dat")
EPA = "https://fcid.foodrisk.org/dbc/csv2014Q4/"
FOOD = ("https://raw.githubusercontent.com/menicgiulia/MLFoodProcessing/"
        "9a481b53f7d33348a47047c4b88a6d71209fb428/")
OTHER = {
    "Recipes_WWEIA_FCID_0510.csv": (EPA+"Recipes_WWEIA_FCID_0510.csv",
        "3689803e5ef099fd4831d1136dabba183bff5454fc998fa7d7b7da61cf766c56"),
    "FCID_Code_Description.csv": (EPA+"FCID_Code_Description.csv",
        "c2f5872c636984cba16f7f22154aafc7ba78f16ee222eb3d847f030024cc7396"),
    "tr09.csv": (FOOD+"input_data/FNDDS_2009-10_Training_Data.csv",
        "dc25f0ee726a42400ca145b236d8cc730f9e5a254a48b00e6ded93562582ef15"),
    "o62.csv": (FOOD+"output_data/FNDDS_2009-10_62Nutrients_ensemble_5folds.csv",
        "1ac265c60e4d7ab8a57b2962b15ba1d9a2aa83eb5db4321fb7f695607c7e205b"),
}
CYCLES = [(2005,"D"),(2007,"E"),(2009,"F")]
OILS = {600350000:"Soybean, oil",1500125000:"Corn, field, oil",2001319000:"Rapeseed, oil",
        2002330000:"Safflower, oil",2002365000:"Sunflower, oil",2003128000:"Cottonseed, oil"}


def fetch(args):
    path,url,digest = args
    if not path.exists():
        for attempt in range(3):
            try:
                r = requests.get(url,timeout=60)
                r.raise_for_status()
                if digest and sha256(r.content).hexdigest()!=digest:
                    raise ValueError(f"Check source version for {path.name}")
                if len(r.content)<10000 or (path.suffix==".xpt" and not r.content.startswith(b"HEADER RECORD")):
                    raise ValueError(f"Invalid download for {path.name}")
                path.write_bytes(r.content)
                break
            except (OSError,ValueError):
                if attempt==2:
                    raise
    if digest and sha256(path.read_bytes()).hexdigest()!=digest:
        raise ValueError(f"Source changed for {path.name}")


def lookups(folder):
    recipe = pd.read_csv(folder/"Recipes_WWEIA_FCID_0510.csv")
    codes = pd.read_csv(folder/"FCID_Code_Description.csv",encoding="latin1").set_index("FCID_Code")
    recipe = recipe.loc[recipe.WWEIA_0510_IND.eq(1)].copy()
    for code,name in OILS.items():
        if codes.at[code,"FCID_Desc"]!=name:
            raise ValueError(f"Commodity definition changed for {name}")
    # Include baby-food forms, if available. These are recipe estimates per 100 g.
    ids = list(OILS) + [k+1 for k in OILS if k+1 in codes.index]
    recipe["oil"] = recipe.Commodity_Weight.where(recipe.FCID_Code.isin(ids),0)
    recipe["sun"] = recipe.oil.where(recipe.FCID_Code.isin([2002365000,2002365001]),0)
    recipe["soy"] = recipe.oil.where(recipe.FCID_Code.isin([600350000,600350001]),0)
    amounts = recipe.groupby(["Food_Code","Mod_Code"])[["oil","sun","soy"]].sum()
    if not amounts.oil.between(0,100).all():
        raise ValueError("Invalid oil percentage")
    base = pd.read_csv(folder/"tr09.csv",low_memory=False)
    prob = pd.read_csv(folder/"o62.csv",low_memory=False)
    # The output matrix omits food IDs. Validate row alignment on all 62
    # nutrient features and on the published training labels before joining.
    cols = list(prob.columns[1:63])
    if not (base.Food_code.is_unique and base.pythonlabel.equals(prob.pythonlabel)
            and np.allclose(base[cols],prob[cols],rtol=0,atol=1e-10,equal_nan=True)
            and prob.p4.between(0,1).all()):
        raise ValueError("Unverified food-code alignment")
    labels = base[["Food_code","novaclass","catname"]].copy()
    labels["p4"] = prob.p4
    return amounts,labels.set_index("Food_code")


def cycle(folder,year,letter,amounts,labels,two,matched=False):
    def read(name,columns,lines=False):
        frame = pd.read_sas(folder/f"{name}_{letter}.xpt")[["SEQN"]+columns.split()]
        # SAS transport zeros may be decoded as very small positive numbers.
        frame = frame.mask(frame.abs()<1e-30,0)
        if lines:
            return frame
        if not frame.SEQN.is_unique:
            raise ValueError(f"Duplicate participants in {name}")
        return frame.set_index("SEQN")

    d = read("DEMO","RIDAGEYR RIAGENDR DMDEDUC2 INDFMPIR SDMVPSU SDMVSTRA")
    counts = d.groupby("SDMVSTRA").SDMVPSU.nunique()
    prev = ["MCQ160C","MCQ160E","MCQ160F"]
    for name,cols in [("MCQ"," ".join(prev)),("BMX","BMXBMI"),("SMQ","SMQ020 SMQ040"),
                      ("DIQ","DIQ010"),("DR1TOT","WTDRD1 DR1DRSTZ DR1TKCAL DR1TSFAT DR1TFIBE DR1TSODI DR1TSUGR DR1TP182")]:
        d = d.join(read(name,cols))
    if two or matched:
        daily = ["TKCAL","TSFAT","TFIBE","TSODI","TSUGR","TP182"]
        d = d.join(read("DR2TOT","WTDR2D DR2DRSTZ "+" ".join("DR2"+c for c in daily)))
        valid2 = d.DR2DRSTZ.eq(1) & d.DR2TKCAL.gt(0) & d.DR1TKCAL.gt(0)
        d["WTDRD1"] = d.WTDR2D.where(valid2)
        if two:
            for c in daily:
                d["DR1"+c] = (d["DR1"+c]+d["DR2"+c])/2
    mort = pd.read_fwf(folder/MORT.format(year,year+1).split("/")[-1],
        colspecs=[(0,6),(14,15),(15,16),(16,19),(45,48)],
        names=["SEQN","eligible","dead","cause","months"],na_values=["."])
    d = d.join(mort.set_index("SEQN"),validate="1:1")
    if d.eligible.isna().any():
        raise ValueError("Incomplete linkage file")
    age = d.RIDAGEYR.between(40,79)
    recall = age & d.WTDRD1.gt(0) & d.DR1DRSTZ.eq(1) & d.DR1TKCAL.gt(0)
    linked = recall & d.eligible.eq(1) & d.months.ge(0) & (
        (d.dead.eq(0) & d.months.ge(96)) | (d.dead.eq(1) & d.cause.between(1,10)))
    d = d.loc[linked]
    line = read("DR1IFF","DR1IFDCD DR1MC DR1IGRMS DR1IKCAL DR1ITFAT",True)
    if two:
        second = read("DR2IFF","DR2IFDCD DR2MC DR2IGRMS DR2IKCAL DR2ITFAT",True)
        line = pd.concat([line,second.rename(columns=lambda s:s.replace("DR2","DR1"))],ignore_index=True)
    line = line.loc[line.SEQN.isin(d.index)].copy()
    line["Food_Code"] = line.DR1IFDCD.astype(int)
    line["Mod_Code"] = line.DR1MC.fillna(0).astype(int)
    line = line.join(amounts,on=["Food_Code","Mod_Code"],validate="m:1")
    line = line.join(labels,on="Food_Code",validate="m:1")
    if line[["oil","DR1IGRMS","DR1IKCAL","DR1ITFAT"]].isna().any().any():
        raise ValueError("Missing linked recipe or nutrient amount")
    oil = line.DR1IGRMS*line.oil/100
    energy = line.DR1IKCAL
    labeled4 = line.novaclass.eq(4)
    unknown = line.novaclass.isin([1,2,3,4]).eq(False)
    drink = line.catname.isin(["Soft drinks","Fruit drinks","Sport and energy drinks"])
    meat = line.catname.isin(["Cold cuts and cured meats","Bacon","Sausages","Frankfurters"])
    expanded = labeled4.astype(float).where(unknown.eq(False),line.p4.fillna(0))
    indices = pd.DataFrame(dict(oil=oil,soy=line.soy*line.DR1IGRMS/100,sun=line.sun*line.DR1IGRMS/100,
        capped=np.minimum(oil,line.DR1ITFAT),labeled_oil=oil*labeled4,unknown_oil=oil*unknown,
        upf=energy*labeled4,unclassified=energy*unknown,unmapped=energy*line.novaclass.isna(),
        soft=energy*expanded,drinks=energy*drink,meat=energy*meat,check=energy))
    d = d.join(indices.groupby(line.SEQN).sum()/(2 if two else 1))
    if not (d.check-d.DR1TKCAL).abs().le(1).all():
        raise ValueError("Food line and day energy do not reconcile")
    ever = d.SMQ020.eq(1)
    valid = d.SMQ020.eq(2) | (ever & d.SMQ040.isin([1,2,3]))
    valid &= d[prev].isin([1,2]).all(axis=1) & d.DIQ010.isin([1,2,3]) & d.DMDEDUC2.between(1,5)
    x = pd.DataFrame(dict(year=year,stratum=d.SDMVSTRA,psu=d.SDMVPSU,units=d.SDMVSTRA.map(counts),
        weight=d.WTDRD1,age=d.RIDAGEYR,male=d.RIAGENDR.eq(1).astype(int),
        education=d.DMDEDUC2,income=d.INDFMPIR.fillna(0),income_missing=d.INDFMPIR.isna().astype(int),
        current=(ever&d.SMQ040.isin([1,2])).astype(int),former=(ever&d.SMQ040.eq(3)).astype(int),
        bmi=d.BMXBMI,diabetes=d.DIQ010.eq(1).astype(int),prior=d[prev].eq(1).any(axis=1).astype(int),
        kcal=d.DR1TKCAL,sat=d.DR1TSFAT,fiber=d.DR1TFIBE,sodium=d.DR1TSODI,sugar=d.DR1TSUGR,
        p182=d.DR1TP182,months=d.months,cause=d.cause.where(d.dead.eq(1),0)))
    x = x.join(d[indices.columns.drop("check")]).loc[valid].dropna()
    print(year,"age / reliable recall / linked / complete",int(age.sum()),int(recall.sum()),len(d),len(x))
    return x


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source",type=Path,default=ROOT/"sources")
    parser.add_argument("--out",type=Path)
    sample = parser.add_mutually_exclusive_group()
    sample.add_argument("--matched-day-one",action="store_true",help="Day one in the two-day sample with WTDR2D.")
    sample.add_argument("--two-days",action="store_true",help="Require both recalls, average intakes and use WTDR2D.")
    args = parser.parse_args()
    if args.out is None:
        args.out = ROOT/("matched.tsv" if args.matched_day_one else "two.tsv" if args.two_days else "cohort.tsv")
    args.source.mkdir(parents=True,exist_ok=True)
    jobs = [(args.source/k,u,h) for k,(u,h) in OTHER.items()]
    names = ["DEMO","SMQ","BMX","MCQ","DIQ","DR1TOT","DR1IFF"]
    if args.matched_day_one or args.two_days:
        names.append("DR2TOT")
    if args.two_days:
        names.append("DR2IFF")
    for y,l in CYCLES:
        for u in [CDC.format(y,n,l) for n in names] + [MORT.format(y,y+1)]:
            jobs.append((args.source/u.split("/")[-1],u,None))
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(fetch,jobs))
    tables = lookups(args.source)
    data = pd.concat([cycle(args.source,y,l,*tables,args.two_days,args.matched_day_one) for y,l in CYCLES])
    args.out.parent.mkdir(parents=True,exist_ok=True)
    data.sort_values(list(data.columns)).to_csv(args.out,sep="\t",index=False,float_format="%.8f")


if __name__=="__main__":
    main()
