"""Harmonize CDC public examinations and diet recalls with 2019 mortality linkage.

Download/preparation only. No regression, classification or risk scoring here.
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import pandas as pd
from prepare_oil_context import CDC, MORT, ROOT as OIL, fetch

ROOT = OIL.parent / "longrisk"
N3 = "https://wwwn.cdc.gov/nchs/data/nhanes3/"
COHORTS = [(2003, "C"), (2005, "D"), (2007, "E"), (2009, "F")]
FOODS = ["kcal", "saturated", "fiber", "sodium"]


def path(url):
    name = url.split("/")[-1]
    cached = OIL / "sources" / name
    return cached if cached.is_file() else ROOT / name


def sources():
    for table in ["adult", "exam", "lab", "examdr"]:
        yield N3 + ("2a/" if table == "examdr" else "1a/") + table + ".dat"
    yield MORT.split("NHANES_")[0] + "NHANES_III_MORT_2019_PUBLIC.dat"
    for year, letter in COHORTS:
        yield MORT.format(year, year+1)
        for t in (["DEMO","SMQ","DIQ","BMX","BPX","DR1TOT","DR2TOT"] +
                  (["L13","L10"] if year == 2003 else ["TCHOL","HDL","GHB"])):
            yield CDC.format(year,t,letter)


def fixed(table, fields):
    # One-based inclusive columns from CDC's release-specific SAS input files.
    with (ROOT / (table+".dat")).open("rb") as f:
        rows = [[line[lo-1:hi].strip() for lo,hi in fields.values()] for line in f]
    return pd.DataFrame(rows,columns=list(fields)).apply(pd.to_numeric,errors="raise").set_index("id")


def third():
    d = fixed("adult",dict(id=(1,5),sex=(15,15),age=(18,19),psu=(43,43),
                           stratum=(44,45),wt=(61,69),dx=(1561,1561),ever=(2281,2281),now=(2285,2285)))
    exam = fixed("exam",dict(id=(1,5),bp=(1423,1425),bmi=(1524,1527)))
    lab = fixed("lab",dict(id=(1,5),tc=(1598,1600),hdl=(1622,1624),a1c=(1861,1864)))
    # The original examination file's diet columns are superseded by release 2A.
    diet = fixed("examdr",dict(id=(1,5),status=(6,6),kcal=(40,44),saturated=(57,61),
                               fiber=(82,86),sodium=(177,181)))
    for other in (exam,lab,diet):
        d = d.join(other,validate="1:1")
    for col in ["bp","tc","hdl"]:
        d[col] = d[col].mask(d[col].eq(888))
    for col in ["bmi","a1c"]:
        d[col] = d[col].mask(d[col].eq(8888))
    return d


def recent(y,letter):
    def read(name):
        d = pd.read_sas(path(CDC.format(y,name,letter))).set_index("SEQN")
        if not d.index.is_unique:
            raise ValueError(f"Duplicated source row in {name}")
        d = d.select_dtypes(include="number")
        return d.mask(d.abs().lt(1e-30),0)
    demo = read("DEMO")
    sm = read("SMQ")
    bp = read("BPX")[[f"BPXSY{i}" for i in range(1,5)]]
    t = read("DR1TOT")
    t2 = read("DR2TOT")
    d = pd.DataFrame(dict(age=demo.RIDAGEYR,sex=demo.RIAGENDR,psu=demo.SDMVPSU,
                          stratum=demo.SDMVSTRA,wt=t.WTDRD1,dx=read("DIQ").DIQ010,
                          ever=sm.SMQ020,now=sm.SMQ040,bmi=read("BMX").BMXBMI,
                          bp=bp.where(bp.gt(0)).mean(axis=1),
                          a1c=read("L10" if y==2003 else "GHB").LBXGH,
                          tc=read("L13" if y==2003 else "TCHOL").LBXTC,
                          hdl=read("L13").LBXHDD if y==2003 else read("HDL").LBDHDD,
                          status=t.DR1DRSTZ))
    for col,code in zip(FOODS,["KCAL","SFAT","FIBE","SODI"]):
        d[col] = t["DR1T"+code]
        d[col+"2"] = t2["DR2T"+code]
    d["wt2"] = t2.WTDR2D.where(t2.DR2DRSTZ.eq(1) & t2.DR2TKCAL.gt(0))
    return d


def cohort(y,frame):
    legacy = y == 1988
    filename = ("NHANES_III_MORT_2019_PUBLIC.dat" if legacy
                else f"NHANES_{y}_{y+1}_MORT_2019_PUBLIC.dat")
    mortality = pd.read_fwf(path(filename),colspecs=[(0,6),(14,15),(15,16),(16,19),(45,48)],
          names=["id","eligible","dead","cause","months"],na_values=["."]).set_index("id")
    d = frame.join(mortality,validate="1:1")
    if d.eligible.isna().any():
        raise ValueError("Incomplete linkage")
    d["units"] = d.stratum.map(d.groupby("stratum").psu.nunique())
    good = d.age.between(30,79) & d.wt.gt(0) & d.status.eq(1) & d.kcal.gt(0)
    known = d.eligible.eq(1) & d.months.ge(0) & (d.dead.eq(0) | (d.dead.eq(1) & d.cause.between(1,10)))
    valid = d.ever.eq(2) | (d.ever.eq(1) & d.now.isin([1,2] if legacy else [1,2,3]))
    valid &= d.dx.isin([1,2] if legacy else [1,2,3])
    d["smoker"] = (d.ever.eq(1) & (d.now.eq(1) if legacy else d.now.isin([1,2]))).astype(int)
    d["diabetes"] = d.dx.eq(1).astype(int)
    d["male"] = d.sex.eq(1).astype(int)
    d["cause"] = d.cause.where(d.dead.eq(1),0)
    d["year"] = y
    columns = ["year","stratum","psu","units","wt","age","male","smoker","diabetes",
               "bmi","bp","tc","hdl","a1c","months","cause"] + FOODS
    w = d.loc[good & valid & known].dropna(subset=columns).copy()
    two = ["wt2"]+[c+"2" for c in FOODS]
    if legacy:
        w[two] = 0.
    else:
        missing = w.wt2.isna() | w.wt2.le(0) | w[two].isna().any(axis=1)
        w.loc[missing,two] = 0.
    if not w.loc[w.dead.eq(0),"months"].ge({2003:168,2009:96}.get(y,120)).all():
        raise ValueError("A survivor has insufficient follow-up")
    print(y, "eligible diet", good.sum(), "complete", len(w), "paired", w.wt2.gt(0).sum())
    return w[columns+two]


def main():
    ROOT.mkdir(exist_ok=True,parents=True)
    with ThreadPoolExecutor(5) as pool:
        list(pool.map(fetch,[(path(u),u,None) for u in sources()]))
    panels = [cohort(1988,third())] + [cohort(y,recent(y,l)) for y,l in COHORTS]
    all_data = pd.concat(panels,ignore_index=True)
    all_data.sort_values(list(all_data.columns)).to_csv(ROOT/"cohort.tsv",sep="\t",index=False,
                                                        float_format="%.8f")


if __name__ == "__main__":
    main()
