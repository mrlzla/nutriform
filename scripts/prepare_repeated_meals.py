"""Build local standardized challenge traces, without names, dates or source IDs.

Python selects logged visits and aligns the sensor grid. Lean computes all
outcomes, repeat pairs and predictions. See docs/REPEATED_MEALS.md.
"""
import ast
import csv
import hashlib
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import tempfile

import numpy as np
import pandas as pd
import requests

ROOT = Path(__file__).resolve().parents[1]/"data/build/repeated"
REV = "104a20706c36a052111c63fe8ec5984d5725df2a"
FY = f"https://raw.githubusercontent.com/digitalepidemiologylab/postprandial-glucose-traits-analyses/{REV}/Data/meal_ppgr.zip"
HALL = "https://journals.plos.org/plosbiology/article/file?id=10.1371/journal.pbio.2005143.s015&type=supplementary"
DUKE = ["https://physionet-open.s3.amazonaws.com/", "https://physionet.org/files/"]
FOLDER = "big-ideas-glycemic-wearable/1.1.2/"


def pinned(name, digest, urls):
    path = ROOT/name
    path.parent.mkdir(parents=True,exist_ok=True)
    if path.exists():
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Cached release changed for {name}")
        return path
    for url in urls*3:
        try:
            r = requests.get(url,timeout=(8,90))
            r.raise_for_status()
            if hashlib.sha256(r.content).hexdigest() != digest:
                raise ValueError(f"Source version differs for {name}")
            path.write_bytes(r.content)
            return path
        except requests.RequestException:
            continue
    raise OSError(f"Could not retrieve {name}")


def grid(minutes, values, max_gap):
    """Trapezoid support points, in mg/dL, every 15 min; no extrapolation."""
    x = np.asarray(minutes, dtype=float)
    y = np.asarray(values, dtype=float)
    if len(x) != len(y) or len(x) < 2 or not (np.isfinite(x).all() and np.isfinite(y).all()):
        return None
    if x[0]>0 or x[-1]<120 or (np.diff(x)<=0).any() or np.diff(x).max()>max_gap:
        return None
    if y.min()<=0 or y.max()>600 or np.ptp(y)==0:
        return None
    return np.interp(np.arange(0,121,15),x,y)


def epfl():
    path = pinned("Data_meal_ppgr.zip","3772f1631e74bf1550893756e1ef63928d88e73d6393b283ae60a791eb041c3a",[FY])
    cols = ["subject_key","eaten_at","combined_name","is_standardized_meal","standardized_meal_id",
            "carb_eaten","fat_eaten","protein_eaten","time_since_last_meal","time_to_next_meal",
            "ppgr_array","ppgr_time_array"]
    d = pd.read_csv(path,usecols=cols)
    d = d.loc[d.is_standardized_meal.eq(1)]
    # Retain exact modal composition for each challenge, not other variants.
    protocol = {"A":("glucose",50,0,0), "B":("bread",53.79,0.88,9.35),
                "C":("bread_butter",54,25.57,9.56)}
    for r in d.itertuples():
        if r.standardized_meal_id not in protocol:
            continue
        label,*amounts = protocol[r.standardized_meal_id]
        if not np.allclose([r.carb_eaten,r.fat_eaten,r.protein_eaten],amounts,rtol=0,atol=1e-6):
            continue
        expected = {"A":["Glucose drink 50g"],"B":["White bread"],"C":["Butter","White bread"]}
        foods = ast.literal_eval(r.combined_name)
        if sorted(f for f in foods if f!="Tag standardised meal") != expected[r.standardized_meal_id]:
            continue
        if not (r.time_since_last_meal>=8 and r.time_to_next_meal>=2):
            continue
        g = grid(ast.literal_eval(r.ppgr_time_array),ast.literal_eval(r.ppgr_array),20)
        if g is not None:
            yield r.subject_key,label,pd.Timestamp(r.eaten_at),g


def stanford():
    path = pinned("hall015.tsv","fc2173e903216dd119652284a5ee0b196fd365f7796432fe67c85993592096c9",[HALL])
    d = pd.read_table(path)
    d["time"] = pd.to_datetime(d.time)
    for (who,meal),a in d.groupby(["userID","Meal"]):
        # The study describes -30 through +150. Without both boundaries
        # there is no independently identified meal anchor in the release.
        if a.time.max()-a.time.min() != pd.Timedelta(minutes=180):
            continue
        at = a.time.min()+pd.Timedelta(minutes=30)
        t = (a.time-at).dt.total_seconds()/60
        x = pd.DataFrame({"t":t,"glucose":pd.to_numeric(a.GlucoseValue,errors="coerce")})
        x = x[x.t.between(0,120)]
        if x.glucose.isna().any():
            continue
        curve = x.groupby("t").glucose.mean()
        g = grid(curve.index,curve.to_numpy(),15)
        if g is not None:
            yield who,meal.split()[0],at,g


def duke():
    def get(f,sha):
        return pinned(f,sha,[base+FOLDER+f for base in DUKE])
    manifest = get("SHA256SUMS.txt","61ca1494b74a53160e26a4b37f0b785f14f28f7fe3427a42e354c40e658cab1a")
    files = {f:sha for sha,f in (line.split() for line in manifest.read_text().splitlines())}
    need = [f for f in files if "Dexcom_" in f or "Food_Log_" in f]
    if len(need)!=32:
        raise ValueError("Check Duke roster")
    with ThreadPoolExecutor(5) as pool:
        list(pool.map(lambda f:get(f,files[f]),need))
    for i in range(1,17):
        key = f"{i:03}"
        folder = ROOT/key
        food = pd.read_csv(folder/f"Food_Log_{key}.csv",header=None,encoding="utf-8-sig",dtype=str)
        # 003 has no column headings or end-time field.
        item, kcal = (3,7) if i==3 else (4,8)
        food["start"] = pd.to_datetime(food[2],format="mixed",errors="coerce")
        if (food.start.isna() & food[2].notna()).sum() != int(i!=3):
            raise ValueError("Unparsed food timestamps")
        cgm = pd.read_csv(folder/f"Dexcom_{key}.csv",encoding="utf-8-sig")
        cgm = cgm.loc[cgm["Event Type"]=="EGV"]
        series = pd.Series(pd.to_numeric(cgm["Glucose Value (mg/dL)"],errors="coerce").to_numpy(),
                           index=pd.to_datetime(cgm.iloc[:,1],format="mixed")).groupby(level=0).mean()
        for at,occasion in food.groupby("start"):
            if not (4<=at.hour<12):
                continue
            foods = occasion[item].fillna("").str.lower().str.strip()
            if not foods.str.fullmatch(r"(?:std|standard) (?:breakfast|bfast)|(?:frosted|corn) ?flakes?").any():
                continue
            if not foods.isin(["standard breakfast","std breakfast","std bfast","frosted flake",
                               "frosted flakes","corn flakes","cornflakes","milk","natrel lactose free 2 percent"]).all():
                continue
            if not (occasion[kcal].astype(float).sum() in [230,280]):
                continue
            offset = (food.start-at).dt.total_seconds()/60
            if ((offset!=0)&(offset>-480)&(offset<120)).any():
                continue
            x = np.asarray((series.index-at).total_seconds()/60)
            mask = (x>=-10)&(x<=130)
            g = grid(x[mask],series.values[mask],10.1)
            if g is not None:
                # The two logged portions are not combined into one treatment.
                yield key,"cereal"+str(int(occasion[kcal].astype(float).sum())),at,g


def main():
    ROOT.mkdir(exist_ok=True,parents=True)
    rows = []
    for cohort,read in [("FoodYou",epfl),("Stanford",stanford),("Duke",duke)]:
        records = list(read())
        people = {}
        for who,label,at,g in sorted(records,key=lambda item:(item[0],item[2])):
            person,origin = people.setdefault(who,(len(people)+1,at))
            rows.append([cohort,person,label,round((at-origin).total_seconds()/60),
                         *[f"{v:.6f}" for v in g]])
        print(cohort,len(people),"participants with",len(records),"eligible visits before pairing")
        if not records:
            raise ValueError(f"Missing study {cohort}")
    with tempfile.NamedTemporaryFile(mode="w",dir=ROOT,delete=False,newline="") as file:
        w = csv.writer(file,delimiter="\t",lineterminator="\n")
        w.writerow(["study","person","food","minute",*[f"g{i}" for i in range(0,121,15)]])
        w.writerows(rows)
    Path(file.name).replace(ROOT/"visits.tsv")


if __name__=="__main__":
    main()
