"""Pin Dwibedi Table 3 source rows for an independent intervention test."""
from pathlib import Path
from hashlib import sha256
import pandas as pd
import requests

ROOT = Path(__file__).resolve().parents[1] / "data/build/causal"
URL = "https://pmc-oa-opendata.s3.amazonaws.com/PMC11879859.1/41564_2025_1932_MOESM10_ESM.xlsx"
SHA = "846998f1bf82be3094127f147e4dbaba42b98d1bf9243ab2a8c161c42f92b1ac"
PAIRS = [
    ("glucose","Fasting_glucose"), ("insulin","Fasting_insulin"),
    ("peptide","Fasting_Cpeptide"), ("reported_homa","HOMAIR"), ("fatty_liver_index","Fatty_liver_index"),
    ("bmi","BMI"), ("hba1c","HbA1c"), ("tg","Triglycerides"),
]


def main():
    ROOT.mkdir(exist_ok=True,parents=True)
    file = ROOT/"prediabetes.xlsx"
    if file.exists():
        content = file.read_bytes()
    else:
        response = requests.get(URL,timeout=60)
        response.raise_for_status()
        content = response.content
    if sha256(content).hexdigest()!=SHA:
        raise ValueError("Check Dwibedi trial workbook hash")
    if not file.exists():
        file.write_bytes(content)
    d = pd.read_excel(file,header=1)
    if not d.Subject.is_unique or d.Treatment.value_counts().to_dict()!={"BSE":44,"Placebo":45}:
        raise ValueError("Unexpected randomized arm counts")
    out = pd.DataFrame({"person":range(1,len(d)+1),"arm":d.Treatment})
    for key,field in PAIRS:
        out[key+"_before"] = d[field+"_baseline"]
        suffix = "_posttreatmen" if field in ("Fasting_insulin","Triglycerides") else "_posttreatment"
        out[key+"_after"] = d[field+suffix]
    if out.groupby("arm").glucose_after.count().to_dict()!={"BSE":35,"Placebo":39}:
        raise ValueError("Unexpected outcome availability")
    if (out.iloc[:,2:]<=0).any().any():
        raise ValueError("Nonpositive assay")
    out.to_csv(ROOT/"prediabetes.tsv",sep="\t",index=False,na_rep="NA",float_format="%.9f")
    print("Randomized",len(out),"with glucose follow-up",out.glucose_after.count())


if __name__=="__main__":
    main()
