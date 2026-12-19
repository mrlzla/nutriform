"""Prepare the filtered Stanford venous OGTT and SSPG panel for Lean."""

import csv
import hashlib
import io
from collections import Counter, defaultdict
from decimal import Decimal
from pathlib import Path
from subprocess import check_output
from tempfile import NamedTemporaryFile
from zipfile import ZipFile


BUILD = Path(__file__).resolve().parents[1] / "data/build/stanford-ir"
ARCHIVE = "metabolic_subphenotypes_db.zip"
METABOLIC = "filtered_metabolic_tests.csv"
GLUCOSE = "filtered_ogtt_glucose_timeseries_ctru_athome_venous_cgm_03222026.csv"
REPOSITORY = (
    "https://raw.githubusercontent.com/aametwally/Metabolic_Subphenotype_Predictor/"
    "94d647944c001dfa34492fd593b6e4804c1f45c4/data/"
)
SOURCES = {
    ARCHIVE: (
        "https://storage.googleapis.com/gbsc-gcp-project-ipop_public/"
        f"metabolic_subphenotype_db/{ARCHIVE}",
        "cad0570f918271851ef96004538f27ff3da3ca77bae04882a2f1b43b5fd42432",
    ),
    METABOLIC: (
        REPOSITORY + METABOLIC,
        "192b5f876b96cf6c0f256f9664f83528dca523187c3e32b68497eb827ad77033",
    ),
    GLUCOSE: (
        REPOSITORY + GLUCOSE,
        "5b5965b529da263bae426f40cb1e8d9a33de8747a4813113cb99694c2f614484",
    ),
}
INITIAL_VISIT = "venous_without_matching_cgm_and_without_planned_athome_cgm"
VALIDATION_VISIT = "venous_with_matching_cgm_and_with_planned_athome_cgm"
VENOUS_TIMES = {-10, 0, 10, 15, 20, 30, 40, 50, 60, 75, 90, 105, 120, 135, 150, 180}
HEADER = (
    "subject", "cohort", "time_min", "glucose_mg_dl", "insulin_uU_ml", "cpeptide_ng_ml",
    "sspg_mg_dl", "homa_ir", "matsuda", "homa_glucose_mg_dl",
)


def source_bytes(name):
    url, digest = SOURCES[name]
    path = BUILD / name
    if path.exists():
        data = path.read_bytes()
    else:
        data = check_output(["curl", "-fsSL", "--retry", "2", "--max-time", "30", url])
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f"SHA-256 mismatch for {path.name}")
    if not path.exists():
        with NamedTemporaryFile(dir=BUILD, delete=False) as handle:
            temp = Path(handle.name)
            handle.write(data)
        temp.replace(path)
    return data


def csv_rows(data):
    return csv.DictReader(io.StringIO(data.decode("utf-8-sig"), newline=""))


def positive_number(value):
    number = Decimal(value)
    if not number.is_finite() or number <= 0:
        raise ValueError("Invalid concentration or index in Stanford data")
    return number


def prepare():
    with ZipFile(io.BytesIO(source_bytes(ARCHIVE))) as archive:
        source = archive.read("metabolic_subphenotypes_db/initial_cohort_metabolic_phenotypes.csv")
    initial = {row["SubjectID"]: row for row in csv_rows(source)}

    # The current filtered release determines which participants are eligible.
    targets = {}
    for row in csv_rows(source_bytes(METABOLIC)):
        key = (row["SubjectID"], row["exp_type"])
        if key in targets:
            raise ValueError("Duplicate Stanford metabolic visit")
        target = positive_number(row["sspg"])
        if row["sspg_2_classes"] != ("IR" if target >= 120 else "IS"):
            raise ValueError("Stanford SSPG and study class disagree")
        targets[key] = target

    subjects = {subject for subject, _ in targets}
    visits = {
        subject: INITIAL_VISIT if subject in initial else VALIDATION_VISIT
        for subject in subjects
    }
    if any((subject, visit) not in targets for subject, visit in visits.items()):
        raise ValueError("Stanford subject missing metabolic record for their cohort visit")
    for (subject, visit), target in targets.items():
        if target != targets[subject, visits[subject]]:
            raise ValueError("Conflicting SSPG across Stanford visits")
        if subject in initial and target != positive_number(initial[subject]["SSPG"]):
            raise ValueError("Conflicting SSPG across Stanford releases")

    curves = defaultdict(dict)
    for row in csv_rows(source_bytes(GLUCOSE)):
        if row["SampleLocation_ExtractionMethod"] != "CTRU_Venous":
            continue
        subject = row["SubjectID"]
        if row["ExperimentType"] != visits[subject]:
            continue
        minute = int(row["Timepoint"])
        if minute not in VENOUS_TIMES or minute in curves[subject]:
            raise ValueError("Unexpected or duplicate Stanford venous sample time")
        curves[subject][minute] = positive_number(row["Glucose"])
    if set(curves) != subjects or any({0, 120} - curve.keys() for curve in curves.values()):
        raise ValueError("Incomplete Stanford venous subject coverage")

    people = Counter()
    observations = Counter()
    rows = []
    for subject in sorted(subjects):
        cohort = "metwally_initial" if subject in initial else "metwally_validation"
        people[cohort] += 1
        curve = curves[subject]
        homa_ir, matsuda, homa_glucose = "NA", "NA", "NA"
        if subject in initial:
            markers = initial[subject]
            homa_ir = positive_number(markers["HOMA_IR"])
            matsuda = positive_number(markers["Matsuda_Index"])
            homa_glucose = curve[0]
            glucose_mmol_l = (homa_glucose / 18).quantize(Decimal("0.01"))
            # HOMA-B / HOMA-IR cancels fasting insulin and checks the glucose join.
            expected_ratio = 450 / (glucose_mmol_l * (glucose_mmol_l - Decimal("3.5")))
            reported_ratio = positive_number(markers["HOMA_B"]) / homa_ir
            if abs(expected_ratio / reported_ratio - 1) > Decimal("0.01"):
                raise ValueError("Stanford HOMA does not match the selected venous baseline")
        for minute, glucose in sorted(curve.items()):
            rows.append((
                people[cohort], cohort, minute, glucose, "NA", "NA",
                targets[subject, visits[subject]], homa_ir, matsuda, homa_glucose,
            ))
            observations[cohort] += 1

    output = BUILD / "ogtt.tsv"
    with NamedTemporaryFile(mode="w", encoding="utf-8", newline="", dir=BUILD, delete=False) as handle:
        temp = Path(handle.name)
        writer = csv.writer(handle, delimiter="\t", lineterminator="\n")
        writer.writerow(HEADER)
        writer.writerows(rows)
    temp.replace(output)
    for cohort, count in sorted(people.items()):
        print(f"{cohort}: {count} participants, {observations[cohort]} venous samples")
    print(output)


if __name__ == "__main__":
    BUILD.mkdir(parents=True, exist_ok=True)
    prepare()
