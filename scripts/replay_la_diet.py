"""Verify the dietary LA outcome contrasts against the Farvid supplement."""

import argparse
import csv
from hashlib import sha256
from pathlib import Path
import re
import subprocess
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[1]
TABLE = ROOT / "data/curated/studies/la-diet-events.tsv"
ADVANCE_PDF = "https://r.jordan.im/download/seed-oil/farvid2014.pdf"
SUPPLEMENT = (
    "https://pmc.ncbi.nlm.nih.gov/articles/instance/4334131/bin/"
    "NIHMS623206-supplement-supplemental_material.pdf"
)
FIRST_FIGURE_PAGE = {
    "f2d6afb11d309f594fc7d5a97acf00aa01d01d28a001269ae3197d631cc3b8e1": 46,
    "36053ebec0ad80dcb3d7831d6284e9eab3085e405afd8cd07921a56f6c0abba9": 16,
}
COLUMNS = ["endpoint", "cohort", "effect", "lo", "hi", "source", "locator"]
FIGURES = [("chd_incidence", 16, "S7"), ("chd_death", 17, "S8")]
ESTIMATE = re.compile(
    r"^[ \t]*([A-Z]+-[FM]) \(\d+\)[ \t]+(\d+\.\d+) "
    r"\((\d+\.\d+), (\d+\.\d+)\)[ \t]+\d+\.\d+[ \t]*$",
    re.MULTILINE,
)


def replay(pdf_path):
    if pdf_path is None:
        with urlopen(ADVANCE_PDF, timeout=30) as response:
            pdf = response.read()
    else:
        pdf = pdf_path.read_bytes()
    first_page = FIRST_FIGURE_PAGE.get(sha256(pdf).hexdigest())
    if first_page is None:
        raise ValueError("The source differs from both checked PDFs")

    expected_rows = [COLUMNS]
    for endpoint, official_page, figure in FIGURES:
        page = first_page + official_page - FIGURES[0][1]
        page_text = subprocess.check_output(
            ["pdftotext", "-layout", "-f", str(page), "-l", str(page), "-", "-"],
            input=pdf,
        ).decode("utf-8")
        if f"Figure {figure}." not in page_text:
            raise ValueError(f"Figure {figure} was missing on PDF page {page}")
        estimates = ESTIMATE.findall(page_text)
        if len(estimates) != 10:
            raise ValueError(f"Figure {figure} returned {len(estimates)} estimates")
        for cohort, effect, lo, hi in estimates:
            expected_rows.append(
                [endpoint, cohort, effect, lo, hi,
                 f"{SUPPLEMENT}#page={official_page}", f"Figure {figure} / {cohort}"]
            )

    with TABLE.open(encoding="utf-8", newline="") as handle:
        rows = list(csv.reader(handle, delimiter="\t"))
    if rows != expected_rows:
        raise ValueError("The dietary LA TSV differs from the pinned figures")
    print(f"Verified {len(expected_rows) - 1} dietary LA contrasts against Figures S7 and S8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pdf", type=Path, help="Use a local copy of either checked PDF")
    replay(parser.parse_args().pdf)
