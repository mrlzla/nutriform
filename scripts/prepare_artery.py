"""Cache public supplement snapshots and prepare numeric inputs only. No fitting."""
import argparse
import hashlib
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
from io import BytesIO
from zipfile import ZipFile, BadZipFile
import requests
import pandas as pd

ROOT = Path(__file__).resolve().parents[1] / "data/build/artery"


def plos(journal, suffix):
    return [f"https://journals.plos.org/{journal}/article/file?type=supplementary&id={tag}10.1371/journal.{suffix}"
            for tag in ("info:doi/", "")]


SOURCES = {
    "noctx.csv": ("6b751bd9b5b7a616fb88599dd11cec5d19cc0d89bb3d60e943ec61cad4703c2c",
                  plos("plosone", "pone.0244639.s004")),
    "malnutrition.xlsx": ("4d48f24e7f02b5b6e2afa54e47cecbac24dd0f4a7dd48c259f675e56be46f1dd",
                          plos("plosone", "pone.0280383.s001")),
    "beijing.xlsx": ("1beeca21e29aab2aeae6b83141a75cb2f159e9e5b55d0fb0c27a865c6156a2de",
                     plos("plosmedicine", "pmed.1005265.s004")),
    "cac_lung.xlsx": ("98e481e80b48c40c9159007d9399b2f4e767c8caa1883bdd859d25e09f2c7dbe",
                      ["https://data.mendeley.com/public-api/zip/srzn6fj2hz/download/1",
                       "https://data.mendeley.com/public-files/datasets/"
                       "srzn6fj2hz/files/3a5b7dde-7012-4c83-aceb-462ddc69a6ad/file_downloaded",
                       "https://elsevier.digitalcommonsdata.com/public-files/datasets/"
                       "srzn6fj2hz/files/3a5b7dde-7012-4c83-aceb-462ddc69a6ad/file_downloaded"]),
}


def source(folder, name):
    path = folder / name
    sha, urls = SOURCES[name]
    if not path.exists():
        for url in urls * 2:
            try:
                response = requests.get(url, timeout=20)
                response.raise_for_status()
                data = response.content
                if "/public-api/zip/" in url:
                    with ZipFile(BytesIO(data)) as archive:
                        names = [entry for entry in archive.namelist() if entry.endswith("Raw data.xlsx")]
                        if len(names) != 1:
                            continue
                        data = archive.read(names[0])
                if hashlib.sha256(data).hexdigest() == sha:
                    path.write_bytes(data)
                    break
            except (OSError, BadZipFile):
                continue
    if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() != sha:
        raise ValueError(f"{name} missing or changed. Verify the source snapshot in docs/ARTERY.md.")
    return path


def write(folder, name, frame):
    x = frame.apply(pd.to_numeric, errors="raise")
    if x.isna().any().any():
        raise ValueError("Incomplete fields in " + name)
    x.to_csv(folder/name, sep="\t", header=False, index=False, float_format="%.10f")
    print(name, len(x))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ROOT/"sources")
    parser.add_argument("--out", type=Path, default=ROOT)
    args = parser.parse_args()
    args.source.mkdir(parents=True, exist_ok=True)
    args.out.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(max_workers=4) as pool:
        files = dict(zip(SOURCES, pool.map(lambda name: source(args.source, name), SOURCES)))
    n = pd.read_csv(files["noctx.csv"], sep=";")
    x = n[["volume.0", "volume.1", "agatston.0", "agatston.1"]].dropna()
    g = pd.read_excel(files["cac_lung.xlsx"])
    y = g.iloc[:, [31,37,32,38]].apply(pd.to_numeric,errors="coerce").dropna()
    if (len(x),len(y)) != (113,246):
        raise ValueError("Unexpected one-year CT coverage")
    write(args.out, "noctx.tsv", x)
    write(args.out, "gong.tsv", y)
    # Freeze the same participants across all horizons before dropping source rows.
    # This sensitivity panel is test-only and does not change one-year training.
    cols = [f"{metric}.{i}" for metric in ("volume","agatston") for i in range(4)]
    balanced = n.dropna(subset=cols)
    if len(balanced) != 70:
        raise ValueError("Unexpected complete NOCTx trajectories")
    for yr in (1,2,3):
        write(args.out, f"balanced{yr}.tsv",
              balanced[["volume.0",f"volume.{yr}","agatston.0",f"agatston.{yr}"]])
    for yr in [2,3]:
        write(args.out, f"year{yr}.tsv",
              n[["volume.0",f"volume.{yr}","agatston.0",f"agatston.{yr}"]].dropna())
    for mo, col in [(3,33),(6,35)]:
        write(args.out,f"month{mo}.tsv",
              g.iloc[:,[31,col,32,col+1]].apply(pd.to_numeric,errors="coerce").dropna())
    raw = pd.read_excel(files["malnutrition.xlsx"])
    d = raw.loc[raw.iloc[:,2].eq(1) & raw.iloc[:,7].eq("non-culprit")]
    # Preserve within-person linkage without exporting the study identifier.
    code = pd.factorize(d.iloc[:,0])[0]+1
    if len(d) != 39 or len(set(code)) != 23 or min(code) < 1:
        raise ValueError("Unexpected matched nonculprit cohort")
    o = d.iloc[:,[36,65,66,74,69,62,72,63,85,86,94,89,82,92]].copy()
    o.insert(0,"cluster",code)
    write(args.out,"lesions.tsv",o)
    b = pd.read_excel(files["beijing.xlsx"], sheet_name=0, header=1)
    # Each input person gets the same fold for both progression endpoints.
    b = b.sample(frac=1, random_state=624).reset_index(drop=True)
    b["fold"] = b.index % 5
    for target in ("CAC_pro","PLA_pro"):
        write(args.out, target+".tsv", b[["sdLDL","CRP","fold",target]].dropna())
    v = pd.read_excel(files["beijing.xlsx"], sheet_name=1, header=1)
    # Restrict to the random subcohort, removing the extra sampled cases.
    event_fields = ["sdLDL","CRP","py_ascvd_i","ascvd_i"]
    write(args.out, "events.tsv", v.loc[v.Subcohort.eq(1),event_fields])
    write(args.out, "extra.tsv", v.loc[v.Subcohort.eq(0),event_fields])


if __name__ == "__main__":
    main()
