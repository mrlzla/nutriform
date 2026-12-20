"""Prepare public-use NHANES inputs for Lean. No model fitting or outcome scoring."""
import argparse
from hashlib import sha256
from tempfile import NamedTemporaryFile
from pathlib import Path
from urllib.request import urlopen
import pandas as pd

ROOT = Path(__file__).resolve().parents[1] / "data/build/nhanes"
LAB = "https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/{}/DataFiles/{}_{}.xpt"
LMF = ("https://ftp.cdc.gov/pub/Health_Statistics/NCHS/datalinkage/linked_mortality/"
       "NHANES_{}_{}_MORT_2019_PUBLIC.dat")


MANIFEST = Path(__file__).resolve().parents[1] / "data/curated/sources/nhanes-vascular.sha256"


def read_hashes(path):
    hashes = {}
    for number, line in enumerate(path.read_text(encoding="ascii").splitlines(), 1):
        digest, name = line.split()
        if (name in hashes or len(digest) != 64 or
                any(c not in "0123456789abcdef" for c in digest)):
            raise ValueError(f"{path}:{number}: invalid or duplicate source digest")
        hashes[name] = digest
    return hashes


HASHES = read_hashes(MANIFEST)


def validate(path, data):
    actual = sha256(data).hexdigest()
    if actual != HASHES[path.name]:
        raise ValueError(f"{path}: SHA-256 mismatch (got {actual}). Check the CDC release and cache.")
    if len(data) < 10000 or (path.suffix == ".xpt" and not data.startswith(b"HEADER RECORD")):
        raise ValueError(f"{path}: unexpected CDC file format")


def fetch(folder, url):
    path = folder / url.rsplit("/", 1)[1]
    if path.name not in HASHES:
        raise ValueError(f"No pinned digest for {path.name}")
    if path.exists():
        validate(path, path.read_bytes())
        return path
    for attempt in range(3):
        try:
            with urlopen(url, timeout=60) as response:
                data = response.read()
            break
        except OSError:
            if attempt == 2:
                raise
    validate(path, data)
    tmp = NamedTemporaryFile(dir=folder, delete=False)
    try:
        with tmp:
            tmp.write(data)
        Path(tmp.name).replace(path)
    finally:
        Path(tmp.name).unlink(missing_ok=True)
    return path


def by_sequence(frame):
    indexed = frame.set_index("SEQN")
    if not indexed.index.is_unique:
        raise ValueError("Duplicate record in NHANES input")
    return indexed


def cycle(folder, year, letter):
    def read(name, columns):
        df = pd.read_sas(fetch(folder, LAB.format(year, name, letter)), encoding=None)
        # SAS transport zeros can decode as tiny positive numbers in pandas.
        v = by_sequence(df)[columns.split()]
        return v.mask(v.abs() < 1e-30, 0)

    d = read("DEMO", "RIDAGEYR RIAGENDR SDMVSTRA SDMVPSU")
    design = d.groupby("SDMVSTRA").SDMVPSU.nunique()
    systolic = "BPXSY1 BPXSY2 BPXSY3 BPXSY4"
    prev = "MCQ160C MCQ160E MCQ160F"
    for name, variables in [("APOB", "WTSAF2YR LBXAPB"), ("BPX", systolic),
                            ("SMQ", "SMQ020 SMQ040"), ("BMX", "BMXBMI"),
                            ("GHB", "LBXGH"), ("MCQ", prev)]:
        d = d.join(read(name, variables))
    mort = pd.read_fwf(fetch(folder, LMF.format(year, year+1)),
                       colspecs=[(0,6),(14,15),(15,16),(16,19),(45,48)],
                       names=["SEQN","eligible","dead","cause","months"], na_values=["."])
    d = d.join(by_sequence(mort))
    if d.eligible.isna().any():
        raise ValueError("Incomplete linkage file")
    age = d.RIDAGEYR.between(40,79)
    apo = age & d.WTSAF2YR.gt(0) & d.LBXAPB.gt(0)
    eligible = apo & d.eligible.eq(1)
    if not d.loc[eligible, "dead"].isin([0,1]).all():
        raise ValueError("Missing vital status")
    known = eligible & d.months.ge(0) & (d.dead.eq(0) | d.cause.between(1,10))
    bps = d[systolic.split()]
    history = d[prev.split()]
    never = d.SMQ020.eq(2)
    smoker = d.SMQ020.eq(1) & d.SMQ040.isin([1,2])
    valid = never | smoker | (d.SMQ020.eq(1) & d.SMQ040.eq(3))
    x = pd.DataFrame(dict(year=year, stratum=d.SDMVSTRA, psu=d.SDMVPSU,
                          units=d.SDMVSTRA.map(design), weight=d.WTSAF2YR,
                          age=d.RIDAGEYR, sex=d.RIAGENDR, apob=d.LBXAPB,
                          sbp=bps.where(bps.gt(0)).mean(axis=1),
                          smoking=smoker.astype(int).where(valid), a1c=d.LBXGH,
                          bmi=d.BMXBMI, prior=history.eq(1).any(axis=1).astype(int).where(
                              history.isin([1,2]).all(axis=1)),
                          months=d.months, cause=d.cause.where(d.dead.eq(1),0)))
    x = x.loc[known].dropna().copy()
    if year < 2011:
        x["crp"] = 10 * read("CRP", "LBXCRP").LBXCRP
        fasting = read("GLU", "LBXGLU LBXIN PHAFSTHR")
        subset = (read("DIQ", "DIQ010").DIQ010.isin([2,3]) &
                  fasting.PHAFSTHR.between(8,23) & fasting.LBXGLU.gt(0) & fasting.LBXIN.gt(0))
        x["glucose"] = fasting.LBXGLU.where(subset)
        x["insulin"] = fasting.LBXIN.where(subset)
    print(year, "aged 40-79 / measured / eligible / known status / complete / censored before 60",
          int(age.sum()), int(apo.sum()), int(eligible.sum()), int(known.sum()), len(x),
          int((x.months.lt(60) & x.cause.eq(0)).sum()))
    # Export no identifier. Sort on analytic fields to avoid preserving the source order.
    return x


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ROOT / "source")
    parser.add_argument("--out", type=Path, default=ROOT / "vascular.tsv")
    args = parser.parse_args()
    args.source.mkdir(parents=True, exist_ok=True)
    data = pd.concat([cycle(args.source, 2007+2*i, letter) for i, letter in enumerate("EFGH")])
    args.out.parent.mkdir(parents=True, exist_ok=True)
    data.sort_values(list(data.columns)).to_csv(args.out, sep="\t", index=False,
                                               float_format="%.8f", na_rep="NA")


if __name__ == "__main__":
    main()
