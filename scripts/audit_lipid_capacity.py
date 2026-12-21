#!/usr/bin/env python3
"""Recalculate biopsy transfer and its participant-level MISTY check."""

import argparse
import csv
from collections import Counter, defaultdict
from math import log, sqrt
from pathlib import Path

import numpy as np
import openpyxl
from scipy.optimize import nnls

from prepare_lipid_signals import OUTPUT, fetch, gancheva, keyed_rows, misty


def biopsy_data(offline):
    groups = defaultdict(list)
    book = openpyxl.load_workbook(fetch("gancheva.xlsx", offline), read_only=True, data_only=True)
    try:
        weight_loss = {2: 0.068, 12: 0.174, 24: 0.253, 52: 0.330}
        for _, _, _, week, outcome, dag, ceramide, *_, near_zero in gancheva(book):
            if not near_zero:
                groups[("Gancheva2019", week)].append(
                    [log(1 - weight_loss[week]), dag / 1e6, ceramide / 1e6, outcome / 1e6]
                )
    finally:
        book.close()

    book = openpyxl.load_workbook(fetch("misty.xlsx", offline), read_only=True, data_only=True)
    try:
        biopsies = keyed_rows(book, "Table 4", ["Total DAG Pre"])
        weights = keyed_rows(book, "Table 1", ["Weigh Pre", "Weight Post"])
        biopsy_ids = list(biopsies)
        participants = []
        for _, index, cohort, _, outcome, dag, ceramide, *_ in misty(book):
            identifier = biopsy_ids[index - 1]
            group, values = weights[identifier]
            if group != biopsies[identifier][0]:
                raise ValueError("MISTY weight and biopsy group codes differ")
            weight = log(values["Weight Post"] / values["Weigh Pre"])
            row = [weight, dag / 1e6, ceramide / 1e6, outcome / 1e6]
            groups[("MISTY2024", cohort)].append(row)
            participants.append(row)
    finally:
        book.close()

    # Dubé Table 1 body weight, Tables 2 and 3 total lipids, and abstract clamp Rd.
    groups[("Dube2011", "diet")] = [[log(78.9 / 86.3), log(0.876), log(1.016), -log(1.206)]]
    groups[("Dube2011", "exercise")] = [[log(82.7 / 84.4), log(0.591), log(0.639), -log(1.192)]]
    arms = [(study, np.mean(rows, axis=0)) for (study, _), rows in groups.items()]
    return arms, np.array(participants)


def predict(training, targets, width):
    counts = Counter(study for study, _ in training)
    weight = np.array([1 / (len(counts) * counts[study]) for study, _ in training])
    rows = np.array([row for _, row in training])
    x, y = rows[:, :width], rows[:, -1]
    x_mean, y_mean = weight @ x, weight @ y
    root_weight = np.sqrt(weight)
    design = np.vstack(((x - x_mean) * root_weight[:, None], sqrt(0.01) * np.eye(width)))
    outcome = np.r_[(y - y_mean) * root_weight, np.zeros(width)]
    beta, _ = nnls(design, outcome)
    return y_mean + (targets[:, :width] - x_mean) @ beta


def evaluate(training, targets):
    observed = targets[:, -1]
    return np.column_stack((observed, predict(training, targets, 1), predict(training, targets, 3)))


def absolute_errors(predictions):
    observed = predictions[:, 0]
    return np.abs(np.column_stack((observed, observed[:, None] - predictions[:, 1:])))


def study_folds(arms):
    results = {}
    for study in dict.fromkeys(study for study, _ in arms):
        training = [(source, row) for source, row in arms if source != study]
        targets = np.array([row for source, row in arms if source == study])
        results[study] = evaluate(training, targets)
    return results


def check_ledger(path, biopsy_folds):
    families = defaultdict(list)
    with path.open(newline="", encoding="utf-8") as handle:
        for row in csv.DictReader(handle):
            if row["family"].startswith("lipid-capacity-"):
                families[row["family"]].append(row)
    expected_sizes = {"hepatic": 5, "adipose": 4, "peripheral": 5, "biopsy": 8}
    actual_sizes = {family.removeprefix("lipid-capacity-"): len(rows) for family, rows in families.items()}
    if actual_sizes != expected_sizes:
        raise ValueError(f"Unexpected ledger coverage {actual_sizes}")
    for rows in families.values():
        studies = {row["study"] for row in rows}
        for row in rows:
            training = row["training"].split("|")
            if set(training) != studies - {row["study"]} or len(training) != len(studies) - 1:
                raise ValueError(f"Unexpected training membership for {row['study']}")
    biopsy_rows = families["lipid-capacity-biopsy"]
    for study, expected in biopsy_folds.items():
        observed = sorted(tuple(float(row[key]) for key in ("observed", "baseline", "extended"))
                          for row in biopsy_rows if row["study"] == study)
        np.testing.assert_allclose(observed, sorted(map(tuple, expected)), atol=2e-6, rtol=0)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true", help="Use the cached public workbooks")
    parser.add_argument("--ledger", type=Path, help="Check the shared mechanism results CSV")
    args = parser.parse_args()
    OUTPUT.mkdir(mode=0o700, parents=True, exist_ok=True)
    arms, participants = biopsy_data(args.offline)
    folds = study_folds(arms)
    independent_training = [(s, row) for s, row in arms if s != "MISTY2024"]
    for label, study_results in [("all biopsy trials", folds),
                                 ("clamp trials only", study_folds(independent_training))]:
        for study, matrix in study_results.items():
            print(label, study, *(f"{v:.6f}" for v in absolute_errors(matrix).mean(axis=0)))
    errors = absolute_errors(evaluate(independent_training, participants))
    gain = errors[:, 2] - errors[:, 1]
    print("MISTY participants", len(errors), *(f"{v:.6f}" for v in errors.mean(axis=0)),
          f"MAE change {gain.mean():.6f} ± {gain.std(ddof=1) / sqrt(len(gain)):.6f}")
    if args.ledger:
        check_ledger(args.ledger, folds)
        print("Shared ledger coverage and biopsy predictions match")


if __name__ == "__main__":
    main()
