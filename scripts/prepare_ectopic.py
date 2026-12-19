"""Prepare paired public spectroscopy and insulin measurements for Lean scoring."""

import csv
from collections import Counter
from hashlib import sha256
from math import isclose, isfinite, isnan
from numbers import Real
from pathlib import Path

import openpyxl
import requests

from prepare_feeding_panel import CACHE as FEEDING_CACHE, archive, read, require

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / "data/build/ectopic"
MISTY = "https://ndownloader.figshare.com/files/42507022"
COLD = "https://pmc-oa-opendata.s3.amazonaws.com/PMC7943816.1/41467_2021_21813_MOESM3_ESM.xlsx"
LUUK = "https://pmc-oa-opendata.s3.amazonaws.com/PMC7132133.1/pnas.1922344117.sd01.xlsx"


def workbook(name, urls, checksum):
    cached = CACHE / name
    if not cached.exists():
        for url in urls:
            if isinstance(url, Path):
                if not url.exists():
                    continue
                contents = url.read_bytes()
            else:
                try:
                    response = requests.get(url, timeout=30)
                    response.raise_for_status()
                    contents = response.content
                except requests.RequestException:
                    continue
            if sha256(contents).hexdigest() == checksum:
                cached.write_bytes(contents)
                break
    require(cached.exists() and sha256(cached.read_bytes()).hexdigest() == checksum,
            f"Missing or changed public workbook {name}")
    return openpyxl.load_workbook(cached, read_only=True, data_only=True)


def measurement(value):
    if isinstance(value, Real):
        if isnan(value):
            return None
        require(isfinite(value), "Nonfinite measurement")
        return float(value)
    if value is None or value in {"x", "N/A", "NA", "#N/A", "", "n/a", "n/a ", "-", "missing"}:
        return None
    raise ValueError(f"Unexpected measurement field type {type(value).__name__}")


def paired(study, arm, endpoint, fat_before, fat_after, ir_before, ir_after, pair_number=0):
    values = tuple(map(measurement, [fat_before, fat_after, ir_before, ir_after]))
    if None in values:
        return
    require(values[0] > 0 and values[1] > 0, "Nonpositive fat measurement")
    if endpoint not in {"liver_egp_suppression", "liver_clamp_si"}:
        require(values[2] > 0 and values[3] > 0, "Nonpositive resistance measurement")
    yield (study, arm, endpoint, pair_number, *[round(v * 1_000_000_000) for v in values])


def hall(study):
    upf = study == "UPF"
    with archive(study) as z:
        liver = read(z, "liverfat" if upf else "liver")
        intake = read(z, "dailyintake" if upf else "foodsnackday")
        labs = read(z, "bloodpartone" if upf else "labblood")
    if upf:
        lab_aliases = {"BaseLine": "BA", "Processe": "PROC", "Unproces": "UNPROC"}
        liver.diet = liver.diet.replace({"BaseLine": "BA", "UltraPro": "PROC", "Unproces": "UNPROC"})
        labs.diet = labs.diet.replace(lab_aliases)
        codes = {6: "glucose", 36: "insulin", 37: "published_homa"}
        assay, value = "flag", "observedvalue"
    else:
        liver.diet = liver.diet.replace({"Baseline": "BA"})
        codes = {"Glucose": "glucose", "Insulin": "insulin"}
        assay, value = "observationname", "value"
    markers = labs[labs[assay].isin(codes)].pivot(index=["id", "diet"], columns=assay, values=value)
    markers = markers.rename(columns=codes)
    markers["homa"] = markers.glucose * markers.insulin / 405
    if upf:
        compare = markers.dropna(subset=["homa", "published_homa"])
        require(len(compare) > 40 and (compare.homa-compare.published_homa).abs().max() < 0.00005,
                "Could not verify UPF fasting HOMA calculation")
    intake["offset"] = intake.day - intake.daysondiet
    require(set(intake.offset) == {0, 14}, "Unexpected ward diet order")
    first = intake.loc[intake.offset.eq(0), ["id", "diet"]].drop_duplicates().set_index("id").diet
    require(first.index.is_unique, "Ambiguous first diet")
    pdff = "pdff_bht2t1" if upf else "bh_mrs_pdff"
    liver["fat_pct"] = liver[pdff] * 100
    if not upf:
        # Omit the diet-labeled day-13 scan coinciding with the archive's baseline day.
        require(len(liver[liver.diet.ne("BA") & liver.daysinstudy.eq(13)]) == 1, "Changed MRI timing")
        liver = liver[liver.diet.eq("BA") | liver.daysinstudy.gt(13)]
    scans = liver.set_index(["id", "diet"]).fat_pct
    require(scans.index.is_unique, "Nonunique liver scan")
    label = "Hall2019" if upf else "Hall2021"
    for subject, diet in first.items():
        before, after = (subject, "BA"), (subject, diet)
        yield from paired(label, diet, "liver_homa1", scans.get(before), scans.get(after),
                          markers.homa.get(before), markers.homa.get(after))


def cold():
    local = ROOT / "data/build/clamp-ir/cold.xlsx"
    with_workbook = workbook("cold.xlsx", [local, COLD],
                             "8456feba81c3f72aad9241d41b893635d9b9240ee237e429b2c2fd1ec03b2226")
    try:
        figure = list(with_workbook["Figure 5"].values)
        clamp = list(with_workbook["Supplemental Table 3"].values)
    finally:
        with_workbook.close()
    require(figure[5][4] == figure[23][3] == "IHL (%)", "Unexpected Remie figure layout")
    figure_pre = {int(r[0]): (r[4], r[1], r[2]) for r in figure[6:15]}
    figure_post = {int(r[0]): (r[3], r[1], r[2]) for r in figure[24:33]}
    clamp_pre = {int(r[0]): r for r in clamp[6:15]}
    clamp_post = {int(r[0]): r for r in clamp[23:32]}
    require(set(figure_pre) == set(figure_post) == set(clamp_pre) == set(clamp_post) and
            len(figure_pre) == 9, "Remie subject lists differ")
    for subject, (fp, si0, egp0) in figure_pre.items():
        fq, si1, egp1 = figure_post[subject]
        baseline, followup = clamp_pre[subject], clamp_post[subject]
        # Clamp fasting glucose is in mmol/L and fasting insulin in mU/L.
        homa0 = baseline[1] * baseline[4] / 22.5
        homa1 = followup[1] * followup[4] / 22.5
        label, arm = "Remie2021", "cold"
        yield from paired(label, arm, "liver_homa1", fp, fq, homa0, homa1, subject)
        yield from paired(label, arm, "liver_egp_suppression", fp, fq, egp0, egp1, subject)
        yield from paired(label, arm, "liver_clamp_si", fp, fq, si0, si1, subject)


def luukkonen():
    w = workbook("luukkonen.xlsx", [LUUK],
                 "eea380e58744c3496294eceaff24412fdbd7f8918136bb014c543e9f5d73ce16")

    def slots(sheet, row, name, headers=True):
        before = slice(2, 12)
        after = slice(13, 23)
        if headers:
            require(sheet[row-2][before] == ("Before",)*10 and sheet[row-2][after] == ("After",)*10,
                    f"Unaligned Luukkonen headers for {name}")
        require(sheet[row-1][1] == name, f"Unexpected Luukkonen row for {name}")
        data = sheet[row-1]
        return list(zip(data[before], data[after], strict=True))

    try:
        fig2, fig3, fig4, fig5, table1 = (list(w[s].values) for s in
                                        ("Fig 2", "Fig 3", "Fig 4", "Fig 5", "Table 1"))
    finally:
        w.close()
    fats = slots(fig3, 3, "IHTG")
    homa = slots(fig4, 28, "HOMA-IR")
    glucose = slots(fig4, 3, "Glucose")
    insulin = slots(fig4, 18, "Insulin")
    egp = slots(fig5, 3, "EGP")
    require(slots(fig2, 19, "Body weight", False) == slots(table1, 6, "Body weight (kg)", False),
            "Luukkonen body-weight order differs across sheets")
    require(all(isclose(g*i/405, h, abs_tol=0.02) for gs, ins, hs in zip(glucose, insulin, homa, strict=True)
                for g, i, h in zip(gs, ins, hs, strict=True)), "Luukkonen HOMA order or units changed")
    for slot, pairs in enumerate(zip(fats, homa, egp, strict=True), start=1):
        (f0, f1), (h0, h1), (g0, g1) = pairs
        label, arm = "Luukkonen2020", "ketogenic"
        yield from paired(label, arm, "liver_homa1", f0, f1, h0, h1, slot)
        yield from paired(label, arm, "liver_basal_egp", f0, f1, g0, g1, slot)


def misty():
    w = workbook("misty.xlsx", [MISTY],
                 "e073fde8ac9a735ef07cc99c0abb39b0aa26f6b7f02cdd694685af001ca15a08")
    try:
        imcl = list(w["Table 2"].values)
        blood = list(w["Table 5"].values)
    finally:
        w.close()
    require(imcl[0][2:4] == ("IMCL fLM pre", "IMCL fLM post") and
            imcl[0][5:7] == ("IMCL fSL pre", "IMCL fSL post") and
            blood[0][26:28] == ("HOMA2 PRE", "HOMA2 POST"), "Unexpected MISTY layout")
    scans = {r[0]: r for r in imcl[1:]}
    analytes = {r[0]: r for r in blood[1:]}
    require(set(scans) == set(analytes) and len(scans) == 56, "MISTY subject lists differ")
    for key, r in scans.items():
        b = analytes[key]
        require(r[1] == b[1] and r[1] in (0, 1), "MISTY group mismatch")
        arm = ("athlete_deconditioning", "diabetes_training")[r[1]]
        for endpoint, cols in [("muscle_homa2", r[2:4]), ("muscle_saturation_homa2", r[5:7])]:
            yield from paired("Mezincescu2024", arm, endpoint, *cols, *b[26:28])


def main():
    CACHE.mkdir(parents=True, exist_ok=True)
    FEEDING_CACHE.mkdir(parents=True, exist_ok=True)
    rows = [*hall("UPF"), *hall("LCLF"), *cold(), *luukkonen(), *misty()]
    path = CACHE / "paired.tsv"
    with path.open("w", newline="") as handle:
        writer = csv.writer(handle, delimiter="\t", lineterminator="\n")
        writer.writerow(["study", "arm", "endpoint", "pair_number", "fat_before_nano", "fat_after_nano",
                         "response_before_nano", "response_after_nano"])
        writer.writerows(rows)
    for (study, endpoint), n in sorted(Counter((r[0], r[2]) for r in rows).items()):
        print(study, endpoint, n)


if __name__ == "__main__":
    main()
