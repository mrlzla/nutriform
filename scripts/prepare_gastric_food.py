#!/usr/bin/env python3
"""Reconstruct the paired MRI t50 endpoints in Camps et al. (2021), Figure 3."""

import argparse
import csv
import hashlib
import statistics
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image


FIGURE_URL = "https://cdn.ncbi.nlm.nih.gov/pmc/blobs/5e4a/8643590/65a44847e2ce/nxab295fig3.jpg"
FIGURE_SHA256 = "0125e3c99c839f9fa7a8b663a7ec3ba17aad32b4f8803b0acadd85fb52d92a41"
BUILD = Path(__file__).resolve().parents[1] / "data/build/gastric_food"


def digitize(figure):
    """Find the dark lines and their intersections with the two treatment columns."""
    with Image.open(figure) as image:
        pixels = np.asarray(image.convert("L"), dtype=float)
    if pixels.shape != (499, 757):
        raise ValueError(f"Expected the 757 × 499 publisher figure, got {pixels.shape}")

    # Search integer row coordinates at x=268 (formula) and x=591 (breast milk).
    # Average the darkness along each candidate line, excluding endpoint symbols.
    left = np.arange(180, 355)[:, None, None]
    right = np.arange(117, 411)[None, :, None]
    columns = np.arange(282, 578)[None, None, :]
    fractions = (columns - 268) / (591 - 268)
    rows = left + fractions * (right - left)
    row_below = rows.astype(int)
    ratio = rows - row_below
    scores = (255 - (1 - ratio) * pixels[row_below, columns]
              - ratio * pixels[row_below + 1, columns]).mean(axis=2)

    # Twelve solid lines encode the subset with similar initial volumes. Local
    # suppression removes alternative pixel paths along each detected stroke.
    remaining = scores.copy()
    solid = []
    for _ in range(12):
        l, r = np.unravel_index(remaining.argmax(), remaining.shape)
        if remaining[l, r] < 180:
            raise ValueError("Could not recover all twelve solid paths")
        solid.append((l + 180, r + 117))
        remaining[max(l - 3, 0):l + 4, max(r - 4, 0):r + 5] = 0
    if remaining.max() >= 180:
        raise ValueError("Unexpected additional solid path")

    # The dashed paths connect to two open markers above all filled right-hand
    # markers. Restrict the search to their marker neighborhoods.
    dashed = []
    for start, stop in [(117, 129), (186, 204)]:
        candidates = scores[150:175, start - 117:stop - 117]
        l, r = np.unravel_index(candidates.argmax(), candidates.shape)
        if candidates[l, r] < 80:
            raise ValueError("Could not recover a dashed path")
        dashed.append((l + 330, r + start))

    # The 0 and 200 minute ticks sit at y=454 and y=22, respectively.
    def minutes(y):
        return round((454 - y) * 200 / (454 - 22), 2)

    return [(minutes(l), minutes(r), int((l, r) in solid)) for l, r in solid + dashed]


def summarize(pairs):
    # Fold-over energy slope from the independent 2016 shake study, min/kcal.
    energy_slope = ((69.5 - 26.5) + (81.9 - 41)) / (2 * 400)
    energy_prediction = energy_slope * (134 - 139.8)
    for label, rows in [("all", pairs), ("within_20_ml", [p for p in pairs if p[2]])]:
        formula, breast, _ = zip(*rows)
        contrasts = [f - b for f, b in zip(formula, breast)]
        yield [label, len(rows), statistics.mean(formula), statistics.mean(breast),
               statistics.mean(contrasts), statistics.stdev(contrasts),
               sum(value > 0 for value in contrasts),
               statistics.mean(abs(v) for v in contrasts),
               statistics.mean(abs(v - energy_prediction) for v in contrasts)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--figure", type=Path, default=BUILD / "milk-figure3.jpg")
    args = parser.parse_args()
    BUILD.mkdir(parents=True, exist_ok=True)
    if not args.figure.exists():
        with urllib.request.urlopen(FIGURE_URL, timeout=30) as response:
            args.figure.write_bytes(response.read())
    if hashlib.sha256(args.figure.read_bytes()).hexdigest() != FIGURE_SHA256:
        raise ValueError("Figure checksum differs from the digitized publisher image")
    pairs = digitize(args.figure)
    all_rows, subset = list(summarize(pairs))
    if any(abs(value - reported) > 0.6 for value, reported in
           zip(all_rows[2:4] + subset[2:4], [81.0, 75.9, 85.8, 65.8])):
        raise ValueError("Digitized means did not reproduce the published group means")

    with (BUILD / "milk-pairs.csv").open("w", newline="") as out:
        writer = csv.writer(out)
        writer.writerow(["formula_t50_min", "breast_milk_t50_min", "within_20_ml"])
        writer.writerows(pairs)
    with (BUILD / "milk-summary.csv").open("w", newline="") as out:
        writer = csv.writer(out)
        writer.writerow(["sample", "n", "formula_mean", "breast_mean", "contrast_mean",
                         "contrast_sd", "n_positive", "zero_mae", "energy_mae"])
        writer.writerows([row[:2] + [round(v, 2) for v in row[2:]] for row in [all_rows, subset]])
    print(BUILD / "milk-summary.csv")


if __name__ == "__main__":
    main()
