"""Freeze a reproducible snapshot of aggregate conclusions, with no individual data."""
import csv
import hashlib
import json
from pathlib import Path
import subprocess

from mediation_papers import INPUTS

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT/"docs/conclusion-records.json"
PRIVATE = [f"data/build/{p}.tsv" for p in INPUTS]
REGISTRY = "data/curated/studies/mediation-paths.tsv"
FILES = {
    "questions": ["NutriForm/ClaimLibrary.lean","NutriForm/ClaimGuides.lean",
                  "NutriForm/Validation/ClaimTransfer.lean","docs/claims.json",
                  "docs/claim-holdouts.csv","docs/claim-scores.csv","docs/claim-models.csv"],
    "mediation": [REGISTRY,"data/curated/studies/mediation-replication.tsv","data/curated/studies/mediation-fit.tsv","docs/MEDIATION_PLAN.md",
                  "NutriForm/Validation/SequentialMediation.lean","NutriForm/Validation/MediationTransport.lean",
                  "NutriForm/Validation/MediationScreen.lean","NutriForm/Validation/DecimalFormat.lean","NutriForm/Records.lean",
                  "scripts/prepare_mediation.py","scripts/mediation_screen.py","scripts/mediation_power.py","scripts/mediation_papers.py",
                  "scripts/prepare_paper_checks.py","docs/mediation-sequential.csv","docs/mediation-screen.csv",
                  "docs/mediation-papers.csv","docs/mediation-transport.csv", *PRIVATE],
    "tissue": ["NutriForm/Insulin/Artery.lean","NutriForm/Validation/Artery.lean",
               "NutriForm/Validation/SerialPlaque.lean","NutriForm/Validation/TissueKinetics.lean",
               "NutriForm/Validation/TissueUncertainty.lean","docs/uncertainty-tissue.csv"]
}


def digest(file):
    return hashlib.sha256((ROOT/file).read_bytes()).hexdigest()


def read(file):
    with (ROOT/file).open(newline="") as src:
        return list(csv.DictReader(src, delimiter="\t" if file.endswith(".tsv") else ","))


def require(ok, message):
    if not ok:
        raise ValueError(message)


def index(rows, fields):
    result = {tuple(r[k] for k in fields):r for r in rows}
    require(len(rows)==len(result), f"Duplicate key {fields}")
    return result


def questions():
    topics = json.loads((ROOT/"docs/claims.json").read_text())
    scores = read("docs/claim-scores.csv")
    trials = read("docs/claim-holdouts.csv")
    scored = index(scores, ["family","split"])
    evidence = index([r for t in topics for r in t["records"]],["id"])
    require((len(topics),len(evidence))==(7,53),"Claim catalog changed")
    for topic in topics:
        ids = [r["id"] for r in topic["records"]]
        tests = []
        for test in topic["tests"]:
            summary = scored[test[0],test[3]]
            require(list(summary.values()) == test, "Stale question scores")
            held = [r for r in trials if (r["family"],r["split"])==(test[0],test[3])]
            require(len(held)==int(summary["n_test"]), "Missing trial")
            for r in held:
                require(r["evidence_id"] in ids and r["excluded_cohort"] not in
                        r["training_cohorts"].split(" / "), "Invalid evidence link or exclusion")
                require(evidence[r["evidence_id"],]["cohort"]==r["excluded_cohort"],"Cohort mismatch")
            tests.append({"summary":summary,"excluded":held})
        yield {"title":topic["title"],"conclusion":topic["answer"],"assumptions":topic["limit"],
               "unanswered":topic["gap"],"registry_ids":ids, "transfer_tests":tests,
               "checks_passed":["unique evidence IDs","matched score rows","excluded cohort absent from training"]}


def pathways():
    key = ["study","contrast","day_m","day_y","mediator","outcome"]
    registry = index(read(REGISTRY),key)
    fits = index(read("docs/mediation-sequential.csv"),key)
    screen = index(read("docs/mediation-screen.csv"),key)
    tests = index(read("docs/mediation-transport.csv"),["test",*key[1:]])
    papers = read("docs/mediation-papers.csv")
    require(len(registry)==94 and registry.keys()==fits.keys()==screen.keys(),"Path family changed")
    require(len(tests)==24 and tests.keys() <= registry.keys(),"Unmatched excluded forecast")
    for k, row in registry.items():
        fit, audit = fits[k], screen[k]
        require(int(fit["used_active"])+int(fit["used_reference"])==int(audit["n"]), "Case mismatch")
        checks = ["unique path in registry, fit and screen","complete-case count agrees"]
        held = tests.get(k)
        if held:
            require(held["test"] not in held["train"].split("+"),"Study leakage")
            checks.append("test study absent from listed training studies")
        flags = sorted(set(r["status"] for r in papers if r["study"]==k[0] and r["status"]!="match"))
        if audit["timing_flag"]=="1":
            flags.append("uncertain CGM window")
        if audit["no_overlap"]=="1":
            flags.append("disjoint arm ranges")
        yield {"registry_row":row,"indirect_log_change":float(fit["indirect"]),
               "rho_zero":float(fit["rho_zero"]), "complete":int(audit["n"]),
               "roster":int(audit["roster"]), "study_and_path_flags":flags, "checks_passed":checks,
               "by_adjusted":float(audit["by_adjusted"]), "bh_adjusted":float(audit["bh_adjusted"]),
               "passes_by_005":float(audit["by_adjusted"])<=.05, "observable_forecast":held,
               "forecast_scope":"Measured outcome only" if held else "No matching transport test"}


def ranges():
    source = read("docs/uncertainty-tissue.csv")
    fields = ["target","split","study","arm","visit"]
    grids = {g:index([r for r in source if r["grid"]==g],fields) for g in ("primary","wide")}
    require(len(source)==44 and grids["primary"].keys()==grids["wide"].keys(),"Missing rate grid")
    for k, row in grids["primary"].items():
        result = {}
        for grid, table in grids.items():
            r = table[k]
            require((r["observed"],r["years"])==(row["observed"],row["years"]),"Unpaired observations")
            bounds = [float(r[f]) for f in ("grid_lo","plausible_lo","plausible_hi","grid_hi")]
            require(bounds==sorted(bounds),"Rate ranges not nested")
            result[grid] = {"all":[bounds[0],bounds[3]],"near":bounds[1:3],
                            "inside_all":bounds[0]<=float(row["observed"])<=bounds[3]}
        yield {"registry_row":dict(zip(fields,k)), "years":float(row["years"]),
               "observed":float(row["observed"]), "rate_ranges":result,
               "checks_passed":["matched observed change and follow-up","near range inside full grid"]}


def snapshot(revision, private):
    return {"analysis_commit":revision, "schema":1,
            "questions": {"assumptions":"Tests apply to matched endpoints only. Narrative scope can be broader.",
                          "records":list(questions())},
            "mediation": {"assumptions":"Exploratory at rho=0. Linear Gaussian errors for the component tests. Causal interpretation also requires support, consistency, correct timing and no residual mediator-outcome confounding.",
                          "records":list(pathways())},
            "tissue": {"assumptions":"Measured exposure, paired rate changes and refitted scale. Angles in degrees, cap in micrometres. No fitted event hazard.",
                       "records":list(ranges())},
            "sha256":{area:{f:private[f] if f in PRIVATE else digest(f) for f in files}
                      for area, files in FILES.items()}}


if __name__=="__main__":
    def git(*args):
        return subprocess.check_output(["git",*args],cwd=ROOT,text=True).strip()
    revision = git("rev-parse","HEAD")
    public = [f for files in FILES.values() for f in files if f not in PRIVATE]
    require(not git("status","--porcelain","--",*public),"Commit analysis inputs before freezing results")
    result = snapshot(revision,{f:digest(f) for f in PRIVATE})
    (ROOT/"data/build/conclusion-records.json").write_text(json.dumps(result,indent=2,ensure_ascii=False)+"\n")
