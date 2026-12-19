"""Prepare private local inputs for the Lean eating-behavior benchmarks."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import pandas as pd

from prepare_feeding_panel import SOURCES, archive, read, require
from prepare_oil_context import CDC, CYCLES, ROOT as OIL_CACHE, fetch

CACHE = Path(__file__).resolve().parents[1] / "data/build/eating"


def data_file(year, suffix, name):
    filename = f"{name}_{suffix}.xpt"
    previous = OIL_CACHE / "sources" / filename
    return previous if previous.is_file() else CACHE / filename


def read_xpt(year, suffix, name, columns, index=True):
    frame = pd.read_sas(data_file(year, suffix, name), format="xport")[["SEQN", *columns]]
    # Some XPT zero values decode to positive subnormal-scale numbers.
    frame = frame.mask(frame.abs() < 1e-30, 0)
    if not index:
        return frame
    require(frame.SEQN.is_unique, f"Duplicate participant in {name}")
    return frame.set_index("SEQN")


def recall_inputs(year, suffix, day, ids):
    prefix = f"DR{day}"
    nutrients = read_xpt(year, suffix, f"{prefix}TOT", [prefix + "TKCAL"])
    lines = read_xpt(year, suffix, f"{prefix}IFF", [
        prefix + field for field in ["DRSTZ", "IKCAL", "IFDCD", "_020"]
    ] + ["WTDR2D"], index=False)
    lines.columns = ["SEQN", "status", "kcal", "food", "time", "weight"]
    lines = lines.loc[lines.SEQN.isin(ids) & lines.status.eq(1) & lines.weight.gt(0)]
    require(lines.kcal.notna().all() and lines.kcal.ge(0).all(), "Invalid food-line energy")
    lines = lines.loc[lines.kcal.gt(0)].copy()
    lines["valid"] = lines.time.ge(0) & lines.time.lt(86400) & lines.food.gt(0)
    complete = lines.groupby("SEQN").valid.all()
    lines = lines.loc[lines.SEQN.map(complete)]
    lines["late"] = lines.kcal.where(lines.time.ge(20 * 3600), 0)
    lines["time"] = lines.time / 3600
    rows = lines.groupby("SEQN").agg(energy=("kcal", "sum"), late=("late", "sum"),
                                     variety=("food", "nunique"), first=("time", "min"),
                                     last=("time", "max"), occasions=("time", "nunique"),
                                     weight=("weight", "first"))
    # Individual-food and total files should agree to the rounded kcal.
    require(rows.energy.sub(nutrients[prefix + "TKCAL"]).loc[rows.index].abs().le(1).all(),
            f"Meal and daily totals differ in {year} recall {day}")
    rows["late"] = rows.late.div(rows.energy)
    return rows.add_suffix(str(day))


def recall_cycle(year, suffix):
    demo = read_xpt(year, suffix, "DEMO", ["RIDAGEYR", "RIAGENDR", "INDFMPIR"])
    security = read_xpt(year, suffix, "FSQ", ["FSDHH"])
    cohort = demo.join(security)
    cohort = cohort.loc[cohort.RIDAGEYR.ge(20) & cohort.INDFMPIR.notna() & cohort.FSDHH.between(1, 4)]
    a = recall_inputs(year, suffix, 1, cohort.index)
    b = recall_inputs(year, suffix, 2, cohort.index)
    cohort = cohort.join(a, how="inner").join(b, how="inner")
    require(cohort.weight1.eq(cohort.weight2).all() and cohort.RIAGENDR.isin([1, 2]).all(),
            "Inconsistent recall sampling weights or sex codes")
    print(year, "adults", len(cohort), "low or very low security", cohort.FSDHH.ge(3).sum())
    return pd.DataFrame(dict(year=year, weight=cohort.weight1, age=cohort.RIDAGEYR,
                             male=cohort.RIAGENDR.eq(1).astype(int), income=cohort.INDFMPIR,
                             insecurity=cohort.FSDHH.ge(3).astype(int), energy=cohort.energy1,
                             first=cohort.first1, last=cohort.last1, occasions=cohort.occasions1,
                             late=cohort.late1, variety=cohort.variety1, energy2=cohort.energy2,
                             late2=cohort.late2, variety2=cohort.variety2))


def ward_inputs(study):
    upf = study == "UPF"
    with archive(study) as z:
        daily = read(z, "dailyintake" if upf else "foodsnackday")
        ratings = read(z, "pleasantfamilar" if upf else "foodmoodbyday")
        pace = read(z, "eatrate" if upf else "eatingratedaily")
    keys = ["id", "diet"]
    require(not daily.duplicated(keys + ["daysondiet"]).any(), "Duplicate diet day")
    phase2 = daily.loc[daily.day.gt(14)].copy()
    periods = phase2[keys].drop_duplicates()
    require(len(periods) == (20 if upf else 16) and periods.id.is_unique, "Incomplete second period")
    phase2["protein"] = phase2.protein_kcal / phase2.ei
    early = phase2.loc[phase2.daysondiet.le(11)].groupby(keys)[["ei", "protein"]].mean()
    late = phase2.loc[phase2.daysondiet.ge(12)].groupby(keys).ei
    require(late.size().eq(3).all(), "Incomplete target window")
    early["target"] = late.mean()

    if upf:
        # Published protocol places both second-period survey days on days 1–2.
        ratings["diet"] = ratings.diet.replace({"Ultraproc": "PROC", "Unproc": "UNPROC"})
        ratings = ratings.merge(periods, on=keys, validate="m:1")
        # UPF release encodes sums across the three meals.
        ratings[["pleasant", "familiar"]] /= 3
        pace["diet"] = pace.foodtype.replace({"Processed": "PROC", "Unprocessed": "UNPROC"})
        pace = pace.rename(columns={"time": "day"})
    else:
        visits = phase2[["id", "date", "diet", "daysondiet"]]
        ratings = ratings.merge(visits, on=["id", "date", "diet"], validate="m:1")
        ratings = ratings.loc[ratings.daysondiet.le(11)]
    # A row with exactly three contributing meals has a comparable daily mean.
    complete = ratings.npleasant.eq(3) & ratings.nfamiliar.eq(3)
    ratings = ratings.loc[complete]
    require(ratings.pleasant.between(0, 100).all() & ratings.familiar.between(0, 100).all(),
            "Palatability ratings outside the scale")
    rated = ratings.groupby(keys)[["pleasant", "familiar"]].mean()
    pace = pace.loc[pace.day.isin([1, 2, 3, 5, 7, 8, 9, 10])]
    require(not pace.duplicated(keys + ["day"]).any(), "Duplicate eating-rate day")
    rate = pace.groupby(keys).massratedaily.agg(["mean", "count"])
    on_days = early.join(rated).join(rate)
    rows = on_days.loc[on_days["count"].ge(3)].dropna().rename(columns={"mean": "rate"})
    rows["study"] = study
    print(study, "second-period complete rows", len(rows), "of", len(periods))
    return rows[["study", "ei", "protein", "pleasant", "familiar", "rate", "target"]]


def save(rows, name):
    pd.concat(rows).to_csv(CACHE / name, sep="\t", index=False, float_format="%.8f")


def main():
    CACHE.mkdir(parents=True, exist_ok=True)
    (CACHE.parent / "feeding").mkdir(parents=True, exist_ok=True)
    needed = ["DEMO", "FSQ", "DR1TOT", "DR1IFF", "DR2TOT", "DR2IFF"]
    with ThreadPoolExecutor(max_workers=4) as executor:
        list(executor.map(fetch, [(data_file(year, suffix, name), CDC.format(year, name, suffix), None)
                                  for year, suffix in CYCLES for name in needed]))
    save([recall_cycle(*cycle) for cycle in CYCLES], "recall.tsv")
    save([ward_inputs(study) for study in SOURCES], "ward.tsv")


if __name__ == "__main__":
    main()
