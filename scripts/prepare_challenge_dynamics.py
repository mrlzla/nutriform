"""Prepare glucose and measured C-peptide curves from two public human challenges."""

import sqlite3
from hashlib import sha256
from pathlib import Path

import pandas as pd
import requests

from prepare_hall_ir import source

BUILD = Path(__file__).resolve().parents[1] / "data/build"
CACHE = BUILD / "challenge-dynamics"
BATH_URL = "https://researchdata.bath.ac.uk/1366/17/Parallel%20RCT%20Master%20data_03.07.2024.xlsx"
COMMON = [0, 30, 120]
BATH_TIMES = [0, 15, 30, 45, 60, 90, 120]


def bath_source():
    path = CACHE / "bath.xlsx"
    expected = "5d421bab02f36009d1de7eac0ff28e511aea93ceabbb47ee0d11851630ab5b2b"
    if path.exists():
        data = path.read_bytes()
    else:
        for attempt in range(3):
            try:
                response = requests.get(BATH_URL, timeout=(6, 60))
                response.raise_for_status()
                data = response.content
                break
            except requests.RequestException:
                if attempt == 2:
                    raise
    if sha256(data).hexdigest() != expected:
        raise ValueError("Changed Bath workbook")
    if not path.exists():
        path.write_bytes(data)
    return path


def hall():
    with sqlite3.connect(f"{source(14).as_uri()}?mode=ro", uri=True) as db:
        ids = pd.read_sql_query("SELECT userID FROM clinical", db).userID
    if len(ids) != 57 or not ids.is_unique:
        raise ValueError("Unexpected Hall participant roster")
    assay = pd.read_csv(source(17), sep="\t")
    assay = assay[assay.userID.isin(ids) & assay.parameter.isin(["OGTT", "Measured_C"])
                  & assay.timepoint_mins.isin(COMMON)]
    wide = assay.pivot(index=["userID", "date"], columns=["parameter", "timepoint_mins"], values="value")
    complete = wide.dropna().reset_index()
    if complete.userID.duplicated().any():
        raise ValueError("More than one complete Hall challenge for a participant")
    for number, (_, row) in enumerate(complete.iterrows(), 1):
        for minute in COMMON:
            yield "hall-ogtt", number, minute, row[("OGTT", minute)] / 18.0156, row[("Measured_C", minute)]


def bath():
    workbook = pd.read_excel(bath_source(), sheet_name="Sheet1", header=None)
    columns = {}
    for col in workbook.columns:
        assay = str(workbook.at[5, col]).strip()
        if (str(workbook.at[4, col]).strip() != "Baseline" or assay not in ("Glucose", "C-peptide")
                or pd.notna(workbook.at[1, col])):
            continue
        unit = workbook.at[6, col]
        if unit != {"Glucose": "mmol/L", "C-peptide": "pg/mL"}[assay]:
            raise ValueError(f"Unexpected Bath unit {unit} for {assay}")
        minute = 0 if workbook.at[3, col] == "Fasting" else int(str(workbook.at[2, col]).split()[0])
        key = assay, minute
        if key in columns:
            raise ValueError(f"Duplicate Bath baseline assay {key}")
        columns[key] = col
    records = workbook.iloc[7:].set_index(1)
    if len(records) != 60 or not records.index.is_unique or records.index.hasnans:
        raise ValueError("Unexpected Bath participant roster")
    g = records[[columns[("Glucose", t)] for t in BATH_TIMES]].copy()
    g.columns = BATH_TIMES
    c = records[[columns[("C-peptide", t)] for t in [0, 30, 60, 120]]].copy()
    c.columns = [0, 30, 60, 120]
    g = g.apply(pd.to_numeric, errors="coerce")
    c = c.apply(pd.to_numeric, errors="coerce") * (1000 / 3020.3)
    complete = g[COMMON].notna().all(axis=1) & c[COMMON].notna().all(axis=1)
    for number, participant in enumerate(records.index[complete], 1):
        for minute in BATH_TIMES:
            glucose = g.at[participant, minute]
            if pd.notna(glucose):
                peptide = c.at[participant, minute] if minute in c.columns else float("nan")
                yield "bath-meal", number, minute, glucose, peptide


def main():
    CACHE.mkdir(parents=True, exist_ok=True)
    records = pd.DataFrame([*hall(), *bath()], columns=["study", "person", "minute", "glucose", "c_peptide"])
    if records.duplicated(["study", "person", "minute"]).any():
        raise ValueError("Duplicate challenge times")
    if (records.glucose <= 0).any() or (records.c_peptide.dropna() <= 0).any():
        raise ValueError("Expected positive measured concentrations")
    counts = records.groupby("study").person.nunique().to_dict()
    if counts != {"bath-meal": 49, "hall-ogtt": 40}:
        raise ValueError(f"Unexpected number of complete profiles: {counts}")
    records.to_csv(CACHE / "curves.tsv", sep="\t", index=False, na_rep="NA", float_format="%.9f")
    print("Complete 0/30/120 min glucose and C-peptide profiles:", counts)


if __name__ == "__main__":
    main()
