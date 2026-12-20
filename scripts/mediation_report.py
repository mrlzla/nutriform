"""Offline mediation viewer. Only aggregate outputs enter this file."""
from pathlib import Path
import csv
import json
import math
import struct

ROOT = Path(__file__).resolve().parents[1]
TABLES = ["sequential","joint","transport","bridge","ward","clamp"]


def unpack(bits):
    value = struct.unpack(">d", int(bits).to_bytes(8, "big"))[0]
    if not math.isfinite(value):
        raise ValueError("Nonfinite mediation parameter")
    return value


def attach_fits(rows):
    key = ("study", "contrast", "day_m", "day_y", "mediator", "outcome")
    with (ROOT / "data/curated/studies/mediation-fit.tsv").open(newline="") as src:
        fits = csv.DictReader(src, delimiter="\t")
        for row, fit in zip(rows, fits, strict=True):
            if any(row[k] != fit[k] for k in key):
                raise ValueError("Mediation table and packaged fit disagree")
            for name in ("a", "beta", "ratio", "total"):
                row[name] = unpack(fit[name + "_bits"])
            row["indirect"] = row["a"] * row["beta"]


def build():
    data = {}
    for key in TABLES:
        with (ROOT / f"docs/mediation-{key}.csv").open(newline="") as src:
            data[key] = list(csv.DictReader(src))
    attach_fits(data["sequential"])
    fields = ("study","contrast","day_m","day_y","mediator","outcome")
    def identity(row):
        return tuple(row[k] for k in fields)
    with (ROOT / "docs/mediation-screen.csv").open(newline="") as src:
        screen = list(csv.DictReader(src))
    by_key = {identity(row): row for row in screen}
    if len(screen) != len(by_key) or len(screen) != len(data["sequential"]):
        raise ValueError("Incomplete or duplicated multiplicity results")
    for row in data["sequential"]:
        result = by_key.pop(identity(row))
        for field in ("p_joint","by_adjusted","bh_adjusted","hc3_by_adjusted","timing_flag"):
            row[field] = result[field]
    payload = json.dumps(data,ensure_ascii=False,separators=(",",":")).replace("<","\\u003c")
    return Path(__file__).with_name("mediation.html").read_text().replace("__DATA__",payload)


if __name__=="__main__":
    path = ROOT / "data/build/mediation.html"
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(build())
    print(path)
