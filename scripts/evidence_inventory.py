"""Inventory public claim metadata and its exact retrospective transfer links."""
import argparse
from collections import defaultdict
import csv
from decimal import Decimal
import io
import json
from pathlib import Path
import re
from urllib.parse import urlsplit


DOC = Path(__file__).resolve().parents[1] / "docs"
DESIGNS = {
    "randomized trial": "eligible design for primary trial transfer",
    "randomized crossover": "eligible design for primary trial transfer",
    "review of randomized trials": "secondary synthesis, excluded from primary trial transfer",
    "cohort association": "observational association, excluded from primary trial transfer",
}
TRIALS = {"randomized trial", "randomized crossover"}
RATIO_UNITS = {"RR", "HR", "rate ratio", "ratio of means"}
UNITS = RATIO_UNITS | {"%", "percentage points", "mg/dL", "mmol/L", "nmol/L", "kg"}
OUTCOMES = {"biomarker", "clinical event", "body weight", "skin response"}
LDL_CONVERSIONS = {"toh", "vegan-habitual"}
# Claims and transfer exports round independently to six decimal places.
EXPORT_TOLERANCE = Decimal("0.000001")
NUM = r"-?(?:\d+(?:\.\d+)?|\.\d+)"
VALUE = re.compile(rf"({NUM}) ([^()]+?)(?: \(95% CI \[({NUM}), ({NUM})\]\))?")
FIELDS = (
    "evidence_id", "topic", "cohort", "cohort_companion_ids", "design",
    "trial_transfer_eligibility", "outcome", "endpoint", "scope", "source",
    "locator", "estimate", "unit", "interval_status", "ci_lower", "ci_upper",
    "registry_report", "fixed_cohort_role", "fixed_record_role", "transfer_family",
    "fixed_training_cohort_count", "sole_fixed_calibration_input", "paper_check",
    "fixed_transfer_stress_audit", "opposite_forecast_direction", "registry_note",
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def csv_rows(file):
    with file.open(encoding="utf-8", newline="") as source:
        return list(csv.DictReader(source))


def source_key(url):
    """Check the URL shape and normalize only known identifier forms."""
    parsed = urlsplit(url)
    require(
        not any(c.isspace() for c in url) and parsed.scheme == "https"
        and parsed.hostname and parsed.netloc.lower() == parsed.hostname
        and parsed.path not in ("", "/"),
        f"Invalid source URL {url!r}",
    )
    host, path = parsed.hostname, parsed.path.rstrip("/")
    if host == "pubmed.ncbi.nlm.nih.gov":
        require(re.fullmatch(r"/[0-9]+", path), f"Invalid PubMed locator {url}")
    if host == "pmc.ncbi.nlm.nih.gov":
        require(re.fullmatch(r"/articles/PMC[0-9]+", path), f"Invalid PMC locator {url}")
    if host == "doi.org":
        require(re.fullmatch(r"/10\.\d{4,9}/.+", path), f"Invalid DOI locator {url}")
        path = path.lower()
    return host, path


def parse_value(record):
    evidence_id = record["id"]
    match = VALUE.fullmatch(record["value"])
    require(match, f"{evidence_id}: unrecognized estimate or interval")
    value, unit, lower, upper = match.groups()
    require(unit in UNITS, f"{evidence_id}: unrecognized unit {unit}")
    nums = [Decimal(token) for token in (value, lower, upper) if token is not None]
    require(unit not in RATIO_UNITS or min(nums) > 0, f"{evidence_id}: nonpositive ratio")
    point_only = record["report"].startswith("point estimate only")
    require(point_only == (lower is None), f"{evidence_id}: interval status disagreement")
    if lower is not None:
        estimate, lo, hi = nums
        require(lo <= hi, f"{evidence_id}: reversed interval")
        require(lo <= estimate <= hi, f"{evidence_id}: estimate outside interval")
    return value, unit, lower, upper


def collect_claims(topics):
    claims, families, cohorts, sources = {}, {}, defaultdict(list), {}
    cohort_spellings = {}
    for topic in topics:
        title = topic["title"]
        for family, _, _, split, *_ in topic["tests"]:
            require(split == "fixed" and family not in families, f"Invalid topic family {family}")
            families[family] = title
        for record in topic["records"]:
            evidence_id, cohort = record["id"], record["cohort"]
            require(evidence_id.strip() == evidence_id and evidence_id and evidence_id not in claims,
                    f"Missing or duplicate evidence ID {evidence_id!r}")
            require(cohort.strip() == cohort and cohort, f"{evidence_id}: missing cohort")
            # Ambiguous spellings require review instead of an automatic alias join.
            spelling = "".join(c for c in cohort.casefold() if c.isalnum())
            require(spelling and cohort_spellings.setdefault(spelling, cohort) == cohort,
                    f"{evidence_id}: ambiguous cohort spelling {cohort!r}")
            require(record["design"] in DESIGNS and record["outcome"] in OUTCOMES,
                    f"{evidence_id}: unknown design or outcome")
            scope = record["scope"].split(" · ")
            require(len(scope) == 4 and all(part.strip() for part in scope),
                    f"{evidence_id}: missing scope component")
            require(record["locator"].strip(), f"{evidence_id}: missing source locator")
            source = source_key(record["source"])
            require(sources.setdefault(source, cohort) == cohort,
                    f"{evidence_id}: source assigned to multiple cohorts")
            value, unit, lower, upper = parse_value(record)
            claims[evidence_id] = dict(record, topic=title, endpoint=scope[-1], estimate=value,
                                       unit=unit, ci_lower=lower, ci_upper=upper)
            cohorts[cohort].append(evidence_id)
    return claims, families, cohorts


def numeric(value):
    parsed = Decimal(value)
    require(parsed.is_finite(), f"Nonfinite transfer value {value}")
    return parsed


def compare_transfer_value(record, row):
    value, unit = Decimal(record["estimate"]), record["unit"]
    if record["id"] in LDL_CONVERSIONS and unit == "mmol/L" and row["unit"] == "mg/dL":
        value, unit = value / Decimal("0.0259"), "mg/dL"
    require(unit == row["unit"] and abs(value - numeric(row["observed"])) <= EXPORT_TOLERANCE,
            f"{record['id']}: exported transfer value or unit disagrees with claim")
    null = int(unit in RATIO_UNITS)
    require(numeric(row["null"]) == null, f"{record['id']}: wrong transfer null")


def collect_transfer(holdouts, claims, families):
    fixed, rotate, scale = {}, {}, {}
    for row in holdouts:
        family, cohort = row["family"], row["excluded_cohort"]
        split = row["split"]
        require(split in {"fixed", "rotate"}, f"Unknown split {split}")
        rows = fixed if split == "fixed" else rotate
        require(cohort not in rows, f"{split}: duplicate excluded cohort {cohort}")
        record = claims.get(row["evidence_id"])
        require(record is not None and record["cohort"] == cohort
                and families.get(family) == record["topic"],
                f"{split}: claim, cohort or topic mismatch for {cohort}")
        require(record["design"] in TRIALS, f"{cohort}: ineligible transfer design")
        compare_transfer_value(record, row)
        endpoint_scale = (row["unit"], record["outcome"])
        require(scale.setdefault(family, endpoint_scale) == endpoint_scale,
                f"{family}: mixed transfer outcome class or scale")
        training = row["training_cohorts"].split(" / ")
        require(all(training) and len(training) == len(set(training)) and cohort not in training,
                f"{split}: duplicate training or split overlap for {cohort}")
        rows[cohort] = dict(row, training=tuple(training))

    training_by_family, members, roles = {}, defaultdict(set), {}
    for cohort, row in fixed.items():
        family, training = row["family"], row["training"]
        require(training_by_family.setdefault(family, training) == training,
                f"{family}: inconsistent fixed training set")
        members[family].update((cohort, *training))
        for name, role in [(cohort, "test"), *((c, "training") for c in training)]:
            require(roles.setdefault(name, (family, role)) == (family, role),
                    f"{name}: cross-family duplication or fixed-split leakage")

    require(training_by_family.keys() == families.keys(), "Missing or unknown fixed transfer family")
    require(rotate.keys() == roles.keys(), "Rotation must cover exactly the fixed transfer cohorts")
    for cohort, row in rotate.items():
        family, role = roles[cohort]
        require(row["family"] == family and set(row["training"]) == members[family] - {cohort},
                f"{cohort}: rotation uses the wrong family or training cohorts")
        if role == "test":
            fields = ("evidence_id", "observed", "unit", "null")
            require(all(row[f] == fixed[cohort][f] for f in fields),
                    f"{cohort}: fixed and rotating endpoints disagree")
    return fixed, rotate, roles, training_by_family


def stress_links(audit, fixed):
    """Attach the transfer diagnostic only when the fixed comparison matches."""
    statuses = {}
    for entry in audit:
        cohort = entry["excluded"]
        row = fixed.get(cohort)
        require(row is not None and cohort not in statuses
                and all(entry[field] == row[field] for field in ("family", "unit"))
                and entry["training"] == row["training_cohorts"]
                and numeric(entry["observed"]) == numeric(row["observed"])
                and numeric(entry["forecast"]) == numeric(row["cautious"])
                and numeric(entry["null"]) == numeric(row["null"]),
                f"Stale, unmatched or duplicate fixed transfer diagnostic for {cohort}")
        null = numeric(row["null"])
        opposite = (numeric(row["observed"]) - null) * (numeric(row["cautious"]) - null) < 0
        require(entry["opposite_direction"] == str(int(opposite))
                and entry["single_source"] == str(int(len(row["training"]) == 1)),
                f"Inconsistent fixed transfer diagnostic for {cohort}")
        statuses[cohort] = "yes" if opposite else "no"
    require(statuses.keys() == fixed.keys(), "Missing fixed transfer diagnostic")
    return statuses


def inventory(topics, holdouts, audit):
    claims, families, cohorts = collect_claims(topics)
    fixed, rotate, roles, training = collect_transfer(holdouts, claims, families)
    statuses = stress_links(audit, fixed)
    for evidence_id, record in claims.items():
        cohort = record["cohort"]
        family, cohort_role = roles.get(cohort, ("", "none"))
        record_role = cohort_role if cohort in rotate and rotate[cohort]["evidence_id"] == evidence_id else "none"
        n_train = len(training[family]) if family else None
        opposite = statuses[cohort] if record_role == "test" else ""
        yield {
            "evidence_id": evidence_id, "topic": record["topic"], "cohort": cohort,
            "cohort_companion_ids": " / ".join(sorted(set(cohorts[cohort]) - {evidence_id})),
            "design": record["design"], "trial_transfer_eligibility": DESIGNS[record["design"]],
            "outcome": record["outcome"], "endpoint": record["endpoint"], "scope": record["scope"],
            "source": record["source"], "locator": record["locator"],
            "estimate": record["estimate"], "unit": record["unit"],
            "interval_status": "entered 95% CI" if record["ci_lower"] is not None else "point only",
            "ci_lower": record["ci_lower"], "ci_upper": record["ci_upper"],
            "registry_report": record["report"], "fixed_cohort_role": cohort_role,
            "fixed_record_role": record_role, "transfer_family": family,
            "fixed_training_cohort_count": n_train,
            "sole_fixed_calibration_input": "yes" if record_role == "training" and n_train == 1 else "no",
            "paper_check": "unknown",
            "fixed_transfer_stress_audit": "paper-transfer.csv" if opposite else "no exact match",
            "opposite_forecast_direction": opposite, "registry_note": record["note"],
        }


def render(doc=DOC):
    topics = json.loads((doc / "claims.json").read_text(encoding="utf-8"))
    rows = inventory(topics, csv_rows(doc / "claim-holdouts.csv"), csv_rows(doc / "paper-transfer.csv"))
    output = io.StringIO(newline="")
    writer = csv.DictWriter(output, fieldnames=FIELDS, lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    return output.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Check the published inventory")
    args = parser.parse_args()
    output = render()
    if args.check:
        if output != (DOC / "evidence-inventory.csv").read_text(encoding="utf-8"):
            parser.exit(1, "The published evidence inventory differs from the inputs.\n")
    else:
        print(output, end="")


if __name__ == "__main__":
    main()
