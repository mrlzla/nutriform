"""Join diet and fasting measurements before removing identifiers. No model fitting."""
from concurrent.futures import ThreadPoolExecutor

import pandas as pd

from prepare_oil_context import CDC, CYCLES, ROOT, cycle, fetch, lookups


def measurements(folder, year, letter, tables):
    people = cycle(folder, year, letter, *tables, False)
    names = {"TRIGLY" if year == 2005 else "APOB": "LBXAPB WTSAF2YR",
             "CRP": "LBXCRP", "GLU": "LBXGLU LBXIN PHAFSTHR",
             "GHB": "LBXGH", "BPX": "BPXSY1 BPXSY2 BPXSY3 BPXSY4", "BMX": "BMXWAIST"}

    def load(name):
        url = CDC.format(year, name, letter)
        path = folder / url.split("/")[-1]
        fetch((path, url, None))
        records = pd.read_sas(path).set_index("SEQN")[names[name].split()]
        if not records.index.is_unique:
            raise ValueError(f"Duplicate records in {name}")
        return records.mask(records.abs() < 1e-30, 0)

    with ThreadPoolExecutor(4) as pool:
        labs = pd.concat(list(pool.map(load, names)), axis=1)
    # CDC GLU_E analytic notes, Roche 911 to ModP plasma glucose (mg/dL).
    # GLU_F insulin already incorporates the CDC cross-assay adjustment.
    if year == 2005:
        labs["LBXGLU"] += 1.148
    # Include caloric beverages. Exclude plain water and other zero-energy items.
    items = pd.read_sas(folder / f"DR1IFF_{letter}.xpt")
    mass = items[items.DR1IKCAL > 1e-8].groupby("SEQN").DR1IGRMS.sum()
    bp = labs.filter(regex="^BPXSY")
    extra = pd.DataFrame(dict(grams=mass, waist=labs.BMXWAIST, apo=labs.LBXAPB,
                              crp_mg_l=10 * labs.LBXCRP, glucose=labs.LBXGLU, insulin=labs.LBXIN,
                              a1c=labs.LBXGH, sbp=bp.where(bp.gt(0)).mean(axis=1)))
    # Use one common fasting sample for every comparison, without known diabetes.
    people["weight"] = labs.WTSAF2YR
    good = labs.PHAFSTHR.between(8, 23) & extra.gt(0).all(axis=1)
    sample = people.join(extra.loc[good], how="inner", validate="1:1")
    sample = sample.loc[sample.weight.gt(0) & sample.diabetes.eq(0)]
    if sample.empty or sample.isna().any().any():
        raise ValueError(f"Invalid panel for {year}")
    print(year, "complete fasting panel", len(sample))
    return sample


def main():
    folder = ROOT / "sources"
    tables = lookups(folder)
    data = pd.concat([measurements(folder, y, l, tables) for y, l in CYCLES],
                     verify_integrity=True)
    data.sort_values(list(data.columns)).to_csv(ROOT / "health.tsv", index=False,
                                                sep="\t", float_format="%.8f")


if __name__ == "__main__":
    main()
