"""Build deidentified NHANES day-one / two-day panels from pinned CDC files."""
import argparse
from hashlib import sha256
from pathlib import Path
import numpy as np
import pandas as pd
import requests

from prepare_vascular_cohorts import LAB, LMF, read_hashes, by_sequence

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/"data/build/omega-joint"
PINS = read_hashes(ROOT/"data/curated/sources/omega-joint.sha256")
CYCLES = [(2003,"C"),(2011,"G"),(2013,"H")]
NUTRIENTS = ["KCAL","PROT","TFAT","SFAT","ALCO","P182","P183","P205","P226"]


def source(url,offline):
    name = url.split("/")[-1]
    path = OUT/"source"/name
    if path.exists() or offline:
        content = path.read_bytes()
    else:
        response = requests.get(url,timeout=60)
        response.raise_for_status()
        content = response.content
    if sha256(content).hexdigest()!=PINS[name]:
        raise ValueError(f"{name} changed. Check the CDC release.")
    if not path.exists():
        path.write_bytes(content)
    return path


def cycle(year,k,offline):
    def load(name,fields):
        df = pd.read_sas(source(LAB.format(year,name,k),offline),encoding=None)
        x = by_sequence(df)[fields.split()]
        return x.mask(x.abs()<1e-30,0)
    d = load("DEMO","RIDAGEYR RIAGENDR SDMVSTRA SDMVPSU")
    groups = d.groupby("SDMVSTRA").SDMVPSU.nunique()
    lab = (load("SSFA","WTSAF2YR SSEPA_N SSARA_N SSLNA_N SSDHA_N") if year==2003 else
           load("FAS","WTFAS2YR LBXEPA LBXARA LBXLNA LBXDHA"))
    lab.columns = ["weight","epa","ara","la","dha"]
    d = d.join(lab)
    history = "MCQ160C MCQ160E MCQ160F"
    bp = "BPXSY1 BPXSY2 BPXSY3 BPXSY4"
    for tag,fields in [("BMX","BMXBMI"),("SMQ","SMQ020 SMQ040"),("BPX",bp),
                       ("MCQ",history),("DIQ","DIQ010")]:
        d = d.join(load(tag,fields))
    lmf = pd.read_fwf(source(LMF.format(year,year+1),offline),
                      colspecs=[(0,6),(14,15),(15,16),(16,19),(45,48)],
                      names=["SEQN","eligible","dead","cause","months"],na_values=["."])
    d = d.join(by_sequence(lmf))
    if d.eligible.isna().any():
        raise ValueError("Incomplete linkage")
    prior = d[history.split()]
    b = d[bp.split()]
    ever = d.SMQ020.eq(1)
    smoke = (ever & d.SMQ040.isin([1,2])).astype(float).where(
        d.SMQ020.eq(2) | (ever & d.SMQ040.isin([1,2,3])))
    age = d.RIDAGEYR.between(40,79)
    measured = age & d[lab.columns].gt(0).all(axis=1)
    known = measured & d.eligible.eq(1) & ((d.dead.eq(0) & d.months.ge(54)) |
             (d.dead.eq(1) & d.cause.between(1,10) & d.months.ge(0)))
    core = pd.DataFrame(dict(year=year,stratum=d.SDMVSTRA,psu=d.SDMVPSU,units=d.SDMVSTRA.map(groups),
        age=d.RIDAGEYR,male=d.RIAGENDR.eq(1).astype(int),bmi=d.BMXBMI,
        sbp=b.where(b>0).mean(axis=1),smoking=smoke,
        diabetes=d.DIQ010.eq(1).astype(int).where(d.DIQ010.isin([1,2,3])),
        prior=prior.eq(1).any(axis=1).astype(int).where(prior.isin([1,2]).all(axis=1)),
        event=(d.dead.eq(1) & d.months.le(54) & d.cause.isin([1,5])).astype(int))).join(lab)
    core = core.loc[known].dropna()

    def day(i):
        pre = f"DR{i}T"
        status = f"DR{i}DRSTZ"
        t = load(pre+"OT"," ".join([status]+[pre+n for n in NUTRIENTS]))
        t = t.loc[t[status].eq(1)].drop(columns=status).rename(columns=lambda c:c[4:]).dropna()
        return t.loc[t.KCAL.gt(0) & t.ge(0).all(axis=1)]

    one,two = day(1),day(2)
    x = core.join(one,how="inner")
    both = (one+two).dropna()/2
    x = x.join(both.add_prefix("both_")).sort_values(list(core.columns)+NUTRIENTS)
    if not x.index.is_unique or not np.isfinite(x[core.columns.tolist()+NUTRIENTS]).all().all():
        raise ValueError("Incomplete joint record")
    print(year,"aged 40-79, assayed, linked, core, recall 1, two recalls, events",
          int(age.sum()),int(measured.sum()),int(known.sum()),len(core),len(x),
          int(x.both_KCAL.count()),int(x.event.sum()))
    return x


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline",action="store_true")
    (OUT/"source").mkdir(parents=True,exist_ok=True)
    opt = parser.parse_args()
    panel = pd.concat([cycle(y,k,opt.offline) for y,k in CYCLES])
    panel.to_csv(OUT/"panel.tsv",sep="\t",index=False,float_format="%.8f",na_rep="NA")
