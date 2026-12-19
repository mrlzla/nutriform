"""Prepare complete fasting, two-hour glucose, and SSPG rows from Stanford CGMDB."""

import csv
import hashlib
import io
from decimal import Decimal
from pathlib import Path
from subprocess import check_output
from tempfile import NamedTemporaryFile


BUILD = Path(__file__).resolve().parents[1] / "data/build/stanford-ir"
URL = "https://web.stanford.edu/group/genetics/cgmdb/data/data_meta.csv"
SHA256 = "6a0be2e4778ec3229abaec42a8a7f4560e89c0978c9936d9d6dd5423a94449fd"
FIELDS = ("fasting glucose", "fasting insulin", "OGTT120", "SSPG")
HEADER = ("person", "fasting_g", "fasting_i", "g120", "sspg")


def prepare(build):
    build.mkdir(parents=True, exist_ok=True)
    cache = build / "cgmdb_data_meta.csv"
    if cache.exists():
        data = cache.read_bytes()
    else:
        data = check_output(["curl", "-fsSL", "--retry", "2", "--max-time", "30", URL])
    if hashlib.sha256(data).hexdigest() != SHA256:
        raise ValueError(f"SHA-256 mismatch for {cache.name}")
    if not cache.exists():
        with NamedTemporaryFile(dir=build, delete=False) as handle:
            temporary = Path(handle.name)
            handle.write(data)
        temporary.replace(cache)

    subjects = set()
    complete = []
    reader = csv.DictReader(io.StringIO(data.decode("utf-8-sig"), newline=""))
    for row in reader:
        subject = row["id"].strip()
        if not subject or subject in subjects:
            raise ValueError("Missing or duplicate CGMDB subject identifier")
        subjects.add(subject)
        values = tuple(row[field].strip() for field in FIELDS)
        if any(value in {"", "NA"} for value in values):
            continue
        measurements = tuple(Decimal(value) for value in values)
        if any(not value.is_finite() or value <= 0 for value in measurements):
            raise ValueError("Invalid CGMDB measurement")
        complete.append(measurements)

    output = build / "cgmdb.tsv"
    with NamedTemporaryFile(mode="w", encoding="utf-8", newline="", dir=build, delete=False) as handle:
        temporary = Path(handle.name)
        writer = csv.writer(handle, delimiter="\t", lineterminator="\n")
        writer.writerow(HEADER)
        writer.writerows((person, *row) for person, row in enumerate(complete, start=1))
    temporary.replace(output)
    print(f"Stanford CGMDB: {len(complete)} complete participants out of {len(subjects)}")
    print(output)


if __name__ == "__main__":
    prepare(BUILD)
