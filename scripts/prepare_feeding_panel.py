"""Join deidentified OSF tables and cut time windows. All fits and scoring run in Lean."""
from hashlib import sha256
from io import BytesIO
from pathlib import Path
from zipfile import ZipFile

import pandas as pd
import requests

CACHE = Path(__file__).resolve().parents[1] / "data/build/feeding"
SOURCES = {
    "UPF": ("ADLDataSAScode2.zip", "fsqb7",
            "c941c1cd33abb0cf17fb982aaec0fb23da034c94e5b86ec949a0e73704a6fbb8"),
    "LCLF": ("LCLF4SubjectsExcluded.zip", "2c3sz",
             "d4cefa7e976bb6a44ea409727416fe134bdf0339c38e6027f3cd995e3e7e67e2"),
}


def archive(study):
    name, file_id, expected = SOURCES[study]
    path = CACHE / name
    if not path.exists():
        for suffix in (["", "/"] if study == "UPF" else ["/", ""]):
            try:
                resp = requests.get(f"https://osf.io/download/{file_id}{suffix}", timeout=45)
                resp.raise_for_status()
                if sha256(resp.content).hexdigest() != expected:
                    raise ValueError(f"OSF release differs from pinned archive {name}")
                path.write_bytes(resp.content)
                break
            except requests.RequestException:
                continue
    if not path.exists() or sha256(path.read_bytes()).hexdigest() != expected:
        raise ValueError(f"Missing or changed public data for {name}")
    return ZipFile(path)


def read(z, table):
    frame = pd.read_sas(BytesIO(z.read(table+".sas7bdat")), format="sas7bdat", encoding="latin1")
    frame.columns = frame.columns.str.lower()
    return frame.rename(columns={key: "id" for key in ["study_id", "subjectid", "studyid", "subid"]}
                        ).rename(columns={"period": "diet", "dietforrate": "diet", "bw": "weight",
                                          "dayinperiod": "daysondiet", "protkcal": "protein_kcal",
                                          "chokcal": "cho_kcal"})


def require(ok, message):
    if not ok:
        raise ValueError(message)


def panel(study):
    first = study == "UPF"
    n = 20 if first else 16
    with archive(study) as z:
        b = read(z, "baseline").set_index("id")
        d = read(z, "dailyintake" if first else "foodsnackday")
        w = read(z, "deltabw")
        fat = read(z, "deltafm" if first else "deltabc")
        glucose = read(z, "ogttindex" if first else "insulinindex")
        labs = read(z, "bloodpartone" if first else "labblood")
        activity = read(z, "accelerometry" if first else "physicalactivity")
        chamber = read(z, "chamber" if first else "chamberhip")
        survey = read(z, "hungrysatiety")
    require(b.index.is_unique and len(b) == n and set(d.id) == set(b.index), "Inconsistent roster")
    # Six weight-only records outside the LCLF release's complete baseline roster.
    w = w[w.id.isin(b.index)]
    keys = ["id", "diet"]
    require(not w.duplicated(keys+["daysondiet"]).any() and len(w) == n*28, "Weight windows")
    require(not d.duplicated(["id", "date"]).any() and
            not d.duplicated(keys+["daysondiet"]).any(), "Nonunique days")
    require(set(d.diet) == ({"PROC", "UNPROC"} if first else {"LC", "LF"}), "Unexpected diets")
    require(((d.day-d.daysondiet).isin([0, 14])).all(), "Period alignment")
    d["period"] = 1 + (d.day-d.daysondiet)/14
    require(d.groupby(keys).period.nunique().eq(1).all(), "Diet switch within period")
    aliases = {"Ultraproc": "PROC", "Unproc": "UNPROC", "Processed": "PROC", "Unprocessed": "UNPROC"}
    for x in [fat, glucose, survey]:
        x["diet"] = x.diet.replace(aliases)

    def visit(a, cutoff):
        # Match by date and participant, checking diet labels independently.
        rows = a.drop(columns=["daysondiet"], errors="ignore").merge(
            d[["id", "date", "diet", "daysondiet"]], on=["id", "date"],
            suffixes=("_record", ""), validate="m:1")
        require(rows.diet.eq(rows.diet_record).all(), "Misaligned measurement")
        return rows.loc[rows.daysondiet <= cutoff]

    def intake(lo, hi):
        group = d[d.daysondiet.between(lo,hi)].groupby(keys).ei
        require(group.count().min() >= (hi-lo+1)-int(lo <= 9 <= hi and not first), "Incomplete intake")
        return group.mean()

    early = d[d.daysondiet <= 7].groupby(keys)
    out = early[["period", "ei", "sodium", "protein_kcal", "cho_kcal"]].mean()
    out = out.join(b[["sex", "age", "weight", "fm", "ree"]], on="id", validate="m:1")
    require(set(out.sex) <= {"Male", "Fema", "Female"}, "Unknown sex")
    out["male"] = out.pop("sex").eq("Male").astype(int)
    out["met"] = visit(activity, 7).groupby(keys).avgdailymet.mean()
    out["rq"] = visit(chamber, 7).groupby(keys).totalrq.mean()
    ratings = visit(survey, 11)
    out["hunger"] = ratings.groupby(keys).hungryave.mean()
    out["fullness"] = ratings.groupby(keys).fullnessave.mean()
    out["ei11"] = intake(1,11)
    out["later"] = intake(12,14)
    out["week2"] = intake(8,14)
    out["bridge"] = intake(8,13)
    for day in [7,14]:
        out[f"w{day}"] = w[w.daysondiet.eq(day)].set_index(keys).deltabw
    if first:
        out["fat"] = fat.set_index(keys).deltafm141
    else:
        out["fat"] = fat[fat.dexavisit.eq(3)].set_index(keys).deltafm
    out["matsuda"] = glucose.set_index(keys).matsuda
    require(len(out) == 2*n and out.groupby(level=0).period.sum().eq(3).all(), "Incomplete crossover")
    require(out.drop(columns=["fat","met","rq","hunger","fullness"]).notna().all().all(), "Missing core")
    require(out.fat.isna().sum() == int(first), "Unexpected fat scans")
    require(out.hunger.isna().equals(out.fullness.isna()), "Incomplete rating pair")
    # Match the two releases by their own lab dictionaries. Never replace
    # a missing assay by a detection limit or a population mean.
    if first:
        col, value = "flag", "observedvalue"
        codes = {6: "glucose", 36: "insulin", 33: "crp"}
        labs["diet"] = labs.diet.replace({"BaseLine": "BA", "Processe": "PROC", "Unproces": "UNPROC"})
    else:
        col, value = "observationname", "value"
        codes = {"Glucose": "glucose", "Insulin": "insulin", "CRP,High Sensitivity, Comprehensive": "crp"}
    results = labs[labs[col].isin(codes)].pivot(index=keys, columns=col, values=value).rename(columns=codes)
    order = ["glucose", "insulin", "crp"]
    baseline = results.xs("BA", level="diet")[order]
    require(set(baseline.index) == set(b.index), "Missing baseline lab roster")
    out = out.join(baseline.add_prefix("base_"), on="id", validate="m:1")
    out = out.join(results[order], validate="1:1")
    out["study"] = study
    out["person"] = out.groupby(level=0).ngroup()+1
    print(study, "people", n, "diet-days", len(d), "observed by period", out[
        ["week2","fat","matsuda","hunger","met","rq"]].count().to_dict())
    return out.reset_index(drop=True).sort_values(["person","period"])


def main():
    CACHE.mkdir(parents=True, exist_ok=True)
    records = pd.concat([panel(study) for study in SOURCES])
    records.to_csv(CACHE / "panel.tsv", sep="\t", index=False, na_rep="NA", float_format="%.8f")


if __name__ == "__main__":
    main()
