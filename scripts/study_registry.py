"""Read the curated study designs shared with the Lean validators."""

from collections import Counter
import csv
from pathlib import Path
import re


DIRECTORY = Path(__file__).resolve().parents[1] / "data/curated/studies"


def token(value):
    if re.fullmatch(r"[a-zA-Z0-9_-]+", value) is None:
        raise ValueError(f"invalid label {value!r}")
    return value


def natural(value):
    if re.fullmatch(r"[0-9]+", value) is None:
        raise ValueError(f"invalid nonnegative integer {value!r}")
    return int(value)


def flag(value):
    if value not in ("0", "1"):
        raise ValueError(f"invalid flag {value!r}")
    return value == "1"


def labels(value):
    return tuple(map(token, value.split("+")))


def minutes(value):
    grid = tuple(map(natural, value.split("+")))
    if len(grid) < 2 or grid[0] != 0 or any(a >= b for a, b in zip(grid, grid[1:])):
        raise ValueError(f"invalid meal grid {value!r}")
    return grid


def read(name, columns, key, directory=DIRECTORY):
    """Check exact header, row width, field types and uniqueness before using data."""
    path = directory / name
    with path.open(newline="") as stream:
        rows = csv.reader(stream, delimiter="\t", quoting=csv.QUOTE_NONE)
        if next(rows, []) != list(columns):
            raise ValueError(f"{path}:1: expected TSV columns {', '.join(columns)}")
        found = set()
        result = []
        for number, row in enumerate(rows, 2):
            if len(row) != len(columns):
                raise ValueError(f"{path}:{number}: wrong number of columns")
            try:
                entry = {field: convert(value)
                         for (field, convert), value in zip(columns.items(), row)}
            except ValueError as error:
                raise ValueError(f"{path}:{number}: {error}") from error
            identity = tuple(entry[field] for field in key)
            if identity in found:
                raise ValueError(f"{path}:{number}: duplicate key {identity}")
            found.add(identity)
            result.append(entry)
        if not result:
            raise ValueError(f"{path}: expected at least one data row")
        return result


TRIAL_ARM = ("study", "week", "arm")
TRIAL_CONTRAST = ("study", "week", "active", "control")
MEDIATION_PATH = ("study", "contrast", "day_m", "day_y", "mediator", "outcome")
ASSAY_KEY = ("study", "phase", "interval")
CLAMP_KEY = ("study", "visit")
OXFORD_KEY = ("panel", "group", "session", "stage")


def key_for(row, fields):
    return tuple(row[field] for field in fields)


def trial_design(directory=DIRECTORY):
    arms = read("trial-arms.tsv",
                dict(study=token, week=natural, arm=token, people=natural, prior_week=natural),
                TRIAL_ARM, directory)
    counts = {key_for(arm, TRIAL_ARM): arm["people"] for arm in arms}
    for arm in arms:
        study, week, name = key_for(arm, TRIAL_ARM)
        people, previous = arm["people"], arm["prior_week"]
        if week <= previous or people < 3:
            raise ValueError(f"trial-arms.tsv: invalid week or size for {(study, week, name)}")
        if previous and counts.get((study, previous, name)) != people:
            raise ValueError(f"trial-arms.tsv: no matching prior roster for {(study, week, name)}")
    designs = read("trial-contrasts.tsv",
                   dict(study=token, week=natural, active=token, control=token, family=token,
                        profiles=labels, heterogeneity=flag),
                   TRIAL_CONTRAST, directory)
    covered = set()
    seen = set()
    for contrast in designs:
        study, week, active, control = key_for(contrast, TRIAL_CONTRAST)
        comparison = (study, week, frozenset((active, control)))
        selected = {(study, week, active), (study, week, control)}
        if active == control or comparison in seen or not selected <= counts.keys():
            raise ValueError(f"trial-contrasts.tsv: invalid contrast {contrast}")
        profiles = contrast["profiles"]
        if (len(set(profiles)) != len(profiles)
                or not set(profiles) <= {"fasting","liver_lipids","muscle_adipose","metabolic"}):
            raise ValueError(f"trial-contrasts.tsv: invalid profiles {profiles}")
        seen.add(comparison)
        covered.update(selected)
    if {row["family"] for row in designs} != {"primary", "secondary"} or covered != counts.keys():
        raise ValueError("trial-contrasts.tsv: invalid families or incomplete arm coverage")
    transfer = [d for d in designs if d["heterogeneity"]]
    if (len(transfer) != 2 or len({d["study"] for d in transfer}) != 2
            or any(d["family"] != "primary" for d in transfer)):
        raise ValueError("trial-contrasts.tsv: expected two different primary studies for heterogeneity")
    return arms, designs


def joint_paths(paths, directory=DIRECTORY):
    plans = read("joint-mediation.tsv",
                 dict(study=token, contrast=token, day_m=natural, day_y=natural,
                      mediators=labels, outcome=token),
                 ("study", "contrast", "day_m", "day_y", "mediators", "outcome"), directory)
    seen = set()
    for row in plans:
        prefix = key_for(row, MEDIATION_PATH[:4])
        mediators = row["mediators"]
        identity = (*prefix, frozenset(mediators), row["outcome"])
        if len(set(mediators)) != len(mediators) or identity in seen:
            raise ValueError(f"joint-mediation.tsv: repeated mediator or pathway {row}")
        if not 0 < row["day_m"] < row["day_y"]:
            raise ValueError(f"joint-mediation.tsv: invalid visit order {row}")
        for mediator in mediators:
            path = (*prefix, mediator, row["outcome"])
            if path not in paths:
                raise ValueError(f"joint-mediation.tsv: unregistered mediation pathway {path}")
        seen.add(identity)
    return plans


ASSAY_INTERVALS = {"entry-first": (0, 1), "entry-second": (0, 2), "first-second": (1, 2)}


def pancreas_assays(directory=DIRECTORY):
    assays = read("pancreas-assays.tsv",
                  dict(study=token, phase=token, interval=token, people=natural,
                       frozen_source=flag, person_holdout=flag), ASSAY_KEY, directory)
    frozen = {row["study"] for row in assays if row["frozen_source"]}
    baseline = {(row["study"], row["phase"]): row for row in assays
                if row["interval"] == "entry-first"}
    if len(frozen) < 2:
        raise ValueError("pancreas-assays.tsv: need at least two cohorts for frozen calibration")
    for row in assays:
        study, phase, interval = key_for(row, ASSAY_KEY)
        first = baseline.get((study, phase))
        if (row["people"] < 2 or interval not in ASSAY_INTERVALS or first is None
                or row["person_holdout"] != first["person_holdout"]
                or (row["frozen_source"] and (phase, interval) != ("fasting", "entry-first"))
                or (not row["person_holdout"] and (phase != "fasting" or study not in frozen))):
            raise ValueError(f"pancreas-assays.tsv: invalid calibration or scoring group {row}")
    for source in baseline.values():
        if source["person_holdout"] and (
            source["people"] < 3 or not any(
                row["study"] == source["study"] and row["phase"] == source["phase"]
                and row["interval"] != "entry-first" for row in assays
            )
        ):
            raise ValueError(f"pancreas-assays.tsv: missing training or later visits for {source}")
    return assays


def pancreas_clamps(directory=DIRECTORY):
    rows = read("pancreas-clamps.tsv",
                dict(study=token, visit=token, people=natural, dose_increment=natural),
                CLAMP_KEY, directory)
    entries = {row["study"]: row for row in rows if row["visit"] == "entry"}
    if len(entries) != 2:
        raise ValueError("pancreas-clamps.tsv: need two entry cohorts")
    for row in rows:
        first = entries.get(row["study"])
        if (row["visit"] not in ("entry", "second", "third") or first is None
                or not 1 <= row["people"] <= first["people"]
                or row["dose_increment"] == 0 or row["dose_increment"] != first["dose_increment"]):
            raise ValueError(f"pancreas-clamps.tsv: invalid visit {row}")
    if any(not any(row["study"] == study and row["visit"] != "entry" for row in rows)
           for study in entries):
        raise ValueError("pancreas-clamps.tsv: need follow-up for both entry cohorts")
    return rows


def pancreas_oxford(directory=DIRECTORY):
    rows = read("pancreas-oxford.tsv",
                dict(panel=token, group=token, session=token, stage=token,
                     people=natural, linked_people=natural), OXFORD_KEY, directory)
    reference_keys = {(row["group"], row["stage"]) for row in rows if row["panel"] == "reference"}
    followup_groups = {row["group"] for row in rows if row["panel"] == "weight"}
    if not reference_keys or len(followup_groups) != 1:
        raise ValueError("pancreas-oxford.tsv: need a reference panel and one follow-up cohort")
    for row in rows:
        panel, group, session, stage = key_for(row, OXFORD_KEY)
        if (row["people"] == 0 or stage not in ("basal", "low", "high")
                or (panel == "reference" and (session != "paired" or row["linked_people"] != 0))
                or (panel == "weight" and (session not in ("day", "night")
                    or not 0 < row["linked_people"] <= row["people"]
                    or (group, stage) not in reference_keys))
                or panel not in ("reference", "weight")):
            raise ValueError(f"pancreas-oxford.tsv: invalid panel group {row}")
    return rows


def adipose_meals(directory=DIRECTORY):
    studies = read("adipose-meals.tsv",
                   dict(study=token, people=natural, glycerol_check=flag, minutes=minutes),
                   ("study",), directory)
    if (len(studies) != 2 or any(row["people"] < 2 for row in studies)
            or len({row["minutes"] for row in studies}) != 1):
        raise ValueError("adipose-meals.tsv: need two cohorts on one common meal grid")
    return studies


def validate_counts(groups, fields, records, name):
    """Check observed group membership and roster sizes against the design."""
    expected = {key_for(row, fields): row["people"] for row in groups}
    actual = Counter(key_for(row, fields) for row in records)
    for identity in expected.keys() | actual.keys():
        if actual[identity] != expected.get(identity, 0):
            raise ValueError(f"{name}: {identity}: expected {expected.get(identity, 0)} "
                             f"records, found {actual[identity]}")
