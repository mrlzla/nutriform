"""Extract deidentified randomized diet trial records from the public releases."""
from hashlib import sha256
from io import BytesIO
from pathlib import Path
from tempfile import NamedTemporaryFile
from zipfile import ZipFile

import pandas as pd
import requests

CACHE = Path(__file__).resolve().parents[1] / "data/build/causal-diet"
SOURCES = {
    "BMJ_invar.sas7bdat": (
        "https://osf.io/download/gzua2/",
        "ee08755c5ce38cbd3c884a92c7099bc04caa267bb61300315dd2316a2a466353",
    ),
    "BMJ_fourtime.sas7bdat": (
        "https://osf.io/download/rbgvm/",
        "d294f1d493eaaeb43abbe2d909c4355bb7bbf510c72f7abf318b0fed49e03d54",
    ),
    "ketominox_serum.zip": (
        "https://repod.icm.edu.pl/api/access/datafile/88946?format=original",
        "0c3e256eb788553d9a1e96cfe92d5f3462711a9896abff07de4b832181b0de5d",
    ),
    "AJCN_dyslipoproteinemia.csv": (
        "https://osf.io/download/n6vw2/",
        "ccab9fc8e28ba307c758d9deb7e642e186946275fc2d2d7406b56ce997f6bcf8",
    ),
}
ARMS = {"1:LO": "low", "2:MOD": "moderate", "3:HI": "high"}
CARBOHYDRATE = {"low": 20, "moderate": 40, "high": 60}
FRAMINGHAM_VISITS = ("BSL", "PWL", "MID", "END")
BASELINE_LABS = {
    "BSL_glucose_fast": "bsl_glucose_mg_dl",
    "BSL_insulin_fast": "bsl_insulin_u_iu_ml",
    "BSL_insulin30": "bsl_insulin30_u_iu_ml",
    "BSL_homa": "bsl_homa_ir",
}
VISIT_MEASURES = {
    "wt": "weight_kg",
    "tg": "tg_mg_dl",
    "hdl": "hdl_mg_dl",
    "leptin": "leptin_ng_ml",
    "ag15": "ag15_ug_ml",
    "lpir_new": "lpir",
    "consumed": "intake_kcal_day",
    "tee": "tee_kcal_day",
    "ree": "ree_kcal_day",
}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def source(name):
    url, digest = SOURCES[name]
    path = CACHE / name
    if path.exists():
        payload = path.read_bytes()
    else:
        response = requests.get(url, timeout=(10, 60))
        response.raise_for_status()
        payload = response.content
    require(sha256(payload).hexdigest() == digest, f"Unexpected release for {name}")
    if not path.exists():
        with NamedTemporaryFile(dir=CACHE, delete=False) as temp:
            temp.write(payload)
        Path(temp.name).replace(path)
    return path


def framingham():
    baseline = pd.read_sas(source("BMJ_invar.sas7bdat"), encoding="latin1")
    visits = pd.read_sas(source("BMJ_fourtime.sas7bdat"), encoding="latin1")
    lipids = pd.read_csv(source("AJCN_dyslipoproteinemia.csv"), dtype={"studyid": str})

    roster = baseline.loc[baseline.randomized.eq(1)].set_index("studyid").sort_index()
    visits = visits.loc[visits.randomized.eq(1)].copy()
    require(roster.index.is_unique and roster.index.notna().all(), "Invalid Framingham roster")
    require(roster.arm.value_counts().to_dict() == {"1:LO": 57, "2:MOD": 53, "3:HI": 54},
            "Unexpected randomized arm counts")
    require(set(visits.studyid) == set(roster.index), "Visit and roster identifiers differ")
    require(set(lipids.studyid) <= set(roster.index), "Unknown ancillary lipid identifier")
    for frame, expected_counts in (
        (visits, {"BSL": 164, "PWL": 164, "MID": 154, "END": 148}),
        (lipids, {"BSL": 147, "PWL": 147, "END": 147}),
    ):
        require(frame.arm.eq(frame.studyid.map(roster.arm)).all(), "Assignment mismatch")
        require(not frame.duplicated(["studyid", "timepoint"]).any(), "Repeated participant visit")
        require(frame.timepoint.value_counts().to_dict() == expected_counts, "Unexpected visit counts")
    visits = visits.set_index(["studyid", "timepoint"])
    lipids = lipids.set_index(["studyid", "timepoint"])
    require(lipids.index.isin(visits.index).all(), "Ancillary lipid visit missing from main study")
    require(lipids.lpir_new.between(0, 100).all(), "LP-IR outside original scale")
    visits = visits.join(lipids[["lpir_new"]], validate="1:1")

    outcome_fields = list(VISIT_MEASURES)
    outcomes = visits[outcome_fields].unstack("timepoint")
    columns = pd.MultiIndex.from_tuples(
        (measure, visit) for visit in FRAMINGHAM_VISITS for measure in outcome_fields
    )
    outcomes = outcomes.reindex(columns=columns)
    outcomes.columns = [f"{visit.lower()}_{VISIT_MEASURES[measure]}" for measure, visit in columns]

    panel = roster[list(BASELINE_LABS)].rename(columns=BASELINE_LABS).join(
        outcomes, validate="1:1"
    )
    panel.insert(0, "carb_pct", roster.arm.map(ARMS).map(CARBOHYDRATE))
    panel.insert(0, "arm", roster.arm.map(ARMS))
    panel.insert(0, "person", range(1, len(panel) + 1))
    return panel.reset_index(drop=True)


def keto_minox():
    arms = {"KD": "keto", "SD": "standard"}
    analytes = {"LEU": "leucine", "ILE": "isoleucine", "VAL": "valine"}
    summaries = []
    with ZipFile(source("ketominox_serum.zip")) as archive:
        for visit, standard_count in (("T0", 34), ("T2", 33)):
            workbook = f"Amino_acids_serum/Amino_acids_serum_{visit}.xlsx"
            observations = pd.read_excel(
                BytesIO(archive.read(workbook)), usecols=["GROUP", *analytes]
            ).rename(columns=analytes)
            require(observations.GROUP.value_counts(dropna=False).to_dict()
                    == {"KD": 32, "SD": standard_count}, f"Unexpected KETO-MINOX {visit} counts")
            measurements = observations[list(analytes.values())].apply(pd.to_numeric)
            # Archive concentrations in nmol/mL have the same values in µmol/L.
            measurements.insert(0, "bcaa", measurements.sum(axis=1, min_count=len(analytes)))
            long = measurements.assign(arm=observations.GROUP.map(arms)).melt(
                id_vars="arm", var_name="measure", value_name="concentration"
            )
            summary = long.groupby(["arm", "measure"], as_index=False).concentration.agg(
                n="count", mean_umol_l="mean", sd_umol_l="std"
            )
            summary.insert(1, "visit", visit)
            summaries.append(summary)
    return pd.concat(summaries, ignore_index=True).sort_values(["arm", "visit", "measure"])


def main():
    CACHE.mkdir(parents=True, exist_ok=True, mode=0o700)
    panel = framingham()
    panel.to_csv(CACHE / "framingham.tsv", sep="\t", index=False, na_rep="NA")
    print(f"Framingham randomized participants: {panel.arm.value_counts().to_dict()}")
    print("Paired PWL and END measurements:")
    for measure in VISIT_MEASURES.values():
        complete = panel[[f"pwl_{measure}", f"end_{measure}"]].notna().all(axis=1)
        print(f"  {measure}: {int(complete.sum())}")
    keto_summary = keto_minox()
    keto_summary.to_csv(CACHE / "keto-means.tsv", sep="\t", index=False, na_rep="NA")
    print(f"KETO-MINOX arm-by-visit summaries: {len(keto_summary)}")


if __name__ == "__main__":
    main()
