"""Enumerate hypothetical comparator reversals in the study-level direction vote."""

import csv
from collections import Counter
from decimal import Decimal
from itertools import product
from pathlib import Path
import sys


SOURCE = Path(__file__).resolve().parents[1] / "docs" / "claim-holdouts.csv"
NULL_BY_UNIT = {
    "RR": 1,
    "rate ratio": 1,
    "ratio of means": 1,
    "kg": 0,
    "mg/dL": 0,
    "mmol/L": 0,
    "percentage points": 0,
}
FLIP_PERCENTS = (0, 5, 10, 15, 20)


def split_cohorts(rows):
    """Use each rotated observation once, with its role verified in the fixed split."""
    rotate = {}
    fixed = {}
    for row in rows:
        cohort = row["excluded_cohort"]
        split = row["split"]
        ledger = {"rotate": rotate, "fixed": fixed}[split]
        if not cohort or cohort in ledger:
            raise ValueError(f"Missing or duplicate {split} cohort: {cohort!r}")
        ledger[cohort] = row

    families = {}
    for cohort, row in rotate.items():
        families.setdefault(row["family"], {})[cohort] = row

    observed_fields = ("family", "evidence_id", "unit", "observed", "null")
    for cohort, row in fixed.items():
        if cohort not in rotate or any(row[key] != rotate[cohort][key] for key in observed_fields):
            raise ValueError(f"Fixed observation disagrees with rotation: {cohort}")

    for family, observations in families.items():
        excluded = observations.keys() & fixed.keys()
        training = observations.keys() - excluded
        if not excluded or not training:
            raise ValueError(f"Missing fixed split role in {family}")
        for cohort, row in observations.items():
            peers = observations.keys() - {cohort}
            if sorted(row["training_cohorts"].split(" / ")) != sorted(peers):
                raise ValueError(f"Invalid rotation training set: {cohort}")
        for cohort in excluded:
            if sorted(fixed[cohort]["training_cohorts"].split(" / ")) != sorted(training):
                raise ValueError(f"Invalid fixed training set: {cohort}")
        units = {row["unit"] for row in observations.values()}
        if len(units) != 1:
            raise ValueError(f"Mixed units in {family}")
        training_votes = [vote(row) for cohort, row in observations.items() if cohort in training]
        excluded_votes = [vote(row) for cohort, row in observations.items() if cohort in excluded]
        yield family, training_votes, excluded_votes


def vote(row):
    observed, null = Decimal(row["observed"]), Decimal(row["null"])
    expected_null = NULL_BY_UNIT[row["unit"]]
    if null != expected_null or not observed.is_finite() or (expected_null == 1 and observed <= 0):
        raise ValueError(f"Invalid observed value or null: {row['excluded_cohort']}")
    return int(observed > null) - int(observed < null)


def majority(votes):
    """Return a direction only if more than half of all cohorts support it."""
    for sign, label in ((1, "higher"), (-1, "lower")):
        if 2 * votes.count(sign) > len(votes):
            return label
    return "tie"


def summarize(family, training_votes, excluded_votes):
    votes = training_votes + excluded_votes
    count = len(votes)
    baseline = majority(votes)
    omissions = Counter(majority(votes[:i] + votes[i + 1:]) for i in range(count))

    outcomes = Counter()
    for flips in product((False, True), repeat=count):
        reversed_votes = [(-sign if flip else sign) for sign, flip in zip(votes, flips)]
        outcomes[majority(reversed_votes), sum(flips)] += 1
    minimum = ""
    if baseline != "tie":
        minimum = min(flips for direction, flips in outcomes if direction != baseline)

    for percent in FLIP_PERCENTS:
        masses = Counter()
        for (direction, flips), multiplicity in outcomes.items():
            masses[direction] += multiplicity * percent**flips * (100 - percent)**(count - flips)
        # Each mask has denominator 100**count. Write its total mass as an exact decimal.
        probabilities = {
            direction: format(Decimal(f"{masses[direction]}e-{2 * count}"), "f")
            for direction in ("higher", "lower", "tie")
        }
        yield {
            "family": family,
            "flip_percent": percent,
            "n_cohorts": count,
            "higher_votes": votes.count(1),
            "lower_votes": votes.count(-1),
            "null_votes": votes.count(0),
            "baseline_disagreement": int(1 in votes and -1 in votes),
            "baseline_direction": baseline,
            "fixed_training_direction": majority(training_votes),
            "fixed_excluded_direction": majority(excluded_votes),
            "loo_higher": omissions["higher"],
            "loo_lower": omissions["lower"],
            "loo_tie": omissions["tie"],
            "min_flips_to_lose_majority": minimum,
            "p_preserve_baseline": probabilities[baseline] if baseline != "tie" else "",
            "p_higher": probabilities["higher"],
            "p_lower": probabilities["lower"],
            "p_tie": probabilities["tie"],
        }


def export(source, output):
    rows = [
        result
        for family, training, excluded in split_cohorts(csv.DictReader(source))
        for result in summarize(family, training, excluded)
    ]
    writer = csv.DictWriter(output, fieldnames=rows[0].keys(), lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)


if __name__ == "__main__":
    with SOURCE.open(newline="") as source:
        export(source, sys.stdout)
