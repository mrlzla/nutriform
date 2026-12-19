"""Prepare published tracer suppression and Oxford glucose disposal series."""
import csv
from hashlib import sha256
from pathlib import Path
import subprocess

from openpyxl import load_workbook

BUILD = Path(__file__).resolve().parents[1] / "data/build/clamp-ir"
PMC = "https://pmc-oa-opendata.s3.amazonaws.com/"
FILES = {
    "oxford_s3.xlsx": (PMC+"PMC7619395.1/EMS217802-supplement-Supplementary_Data_S1.xlsx",
                       "ac06c68a998a15d9799fdfab0303897f84475d81bfe85fcf39fce630f62183c4"),
    "aging_s3.xlsx": (PMC+"PMC8346468.1/41467_2021_24956_MOESM4_ESM.xlsx",
                      "eb75b48f4f007cd25ab1a0394f031f49f32280e8ec369d4cda6a67e06d455ae5"),
    "cold.xlsx": (PMC+"PMC7943816.1/41467_2021_21813_MOESM3_ESM.xlsx",
                  "8456feba81c3f72aad9241d41b893635d9b9240ee237e429b2c2fd1ec03b2226"),
    "peg.xlsx": ("https://f1000research-files.f1000.com/datasets/11359/"
                 "d0f49f7f-701e-4232-b26d-4fcfa23f0ca6_Raw_metabolic_data_deidentified.xlsx",
                 "e4f858d417b5dfca23b6c632c86b91b17267c5cc7b0d650ea9eadce00535ec54"),
}


def book(name):
    url, digest = FILES[name]
    path = BUILD / name
    data = path.read_bytes() if path.exists() else subprocess.check_output(
        ["curl", "-fsSL", "--retry", "4", "--max-time", "50", url])
    if sha256(data).hexdigest() != digest:
        raise ValueError(f"Unexpected workbook {name}")
    if not path.exists():
        path.write_bytes(data)
    return load_workbook(path, data_only=True)


def oxford():
    w = book("oxford_s3.xlsx")
    egp, rd, insulin = [w[f"Fig. {i}"] for i in [1,2,5]]
    liver, disposal = [], []
    for group, offset in [("MASLD",0), ("control",6)]:
        for i in range(3,15):
            # Paired changes within Fig. 1F/G/H verify the baseline and low draws.
            basal, night, low, night_low, high, night_high = [
                egp.cell(i, 61+offset+j).value for j in range(6)]
            changes = [low-basal,night_low-night,night_low-low]
            reported = [egp.cell(i,j).value for j in
                        [79+offset//3,80+offset//3,74+offset//6]]
            if any(abs(a-b)>0.0001 for a,b in zip(changes,reported)):
                raise ValueError("Unverified Oxford EGP order")
            if min(basal,night)<=0 or min(low,night_low,high,night_high)<0:
                raise ValueError("Unexpected Oxford EGP")
            person = len(disposal)+1
            for dose, amount in [(10,low),(50,high)]:
                liver.append(["Oxford",person,dose,100*(1-amount/basal)])
            # Fig. 2E is the corresponding Rd divided by insulin in mU/L.
            # Check all six stages before using the matching Fig. 5A insulin.
            values = [rd.cell(i,18+offset+j).value for j in range(6)]
            levels = [insulin.cell(i,1+offset+j).value for j in range(6)]
            for j,(r,h) in enumerate(zip(values,levels)):
                ratio = rd.cell(i,36+offset+j).value
                if min(r,h,ratio)<=0 or abs(6*r/h/ratio-1)>0.004:
                    raise ValueError("Unverified Oxford insulin alignment")
            if abs(values[5]-values[4]-rd.cell(i,31+offset//6).value)>0.001:
                raise ValueError("Unexpected Oxford day/night order")
            disposal.append([person,group,*levels,*values])
    return liver,disposal


def other_studies():
    w = book("aging_s3.xlsx")
    by_person = {}
    for panel in ["Figure 2","Figure 5"]:
        for row in list(w[panel].values)[2:]:
            who, group, _, _, suppression = row[:5]
            if group not in (1,2,4) or suppression is None:
                continue
            if by_person.setdefault(who,suppression) != suppression:
                raise ValueError("Conflicting repeated older participant")
    if len(by_person)!=50:
        raise ValueError("Check aging study inclusion")
    for n,e in enumerate(by_person.values(),1):
        yield ["Aging",n,40,e]
    s = book("cold.xlsx")["Figure 5"]
    for n in range(1,10):
        if s.cell(n+6,1).value!=n:
            raise ValueError("Unexpected pre-acclimation block")
        yield ["Cold",n,10,s.cell(n+6,3).value]
    s = book("peg.xlsx")["Sheet1"]
    for n in range(1,5):
        a,b,e = [s.cell(i,n+1).value for i in (29,30,31)]
        if abs(100*(1-b/a)-e)>0.001:
            raise ValueError("Inconsistent Lee suppression percentage")
        yield ["Lee",n,40,e]


def save(path, columns, rows):
    with (BUILD/path).open("w", newline="") as f:
        writer = csv.writer(f, delimiter="\t", lineterminator="\n")
        writer.writerow(columns)
        for row in rows:
            writer.writerow([f"{x:.9f}" if isinstance(x,float) else x for x in row])


def main():
    BUILD.mkdir(parents=True,exist_ok=True)
    liver,disposal = oxford()
    liver.extend(other_studies())
    save("suppression.tsv", ["study","person","dose","egp_suppression_pct"], liver)
    save("disposal.tsv", ["person","group"]+[f"{v}_{s}_{t}" for v in ("insulin","rd")
         for s in ("basal","low","high") for t in ("day","night")],disposal)
    print(f"{len(liver)} EGP stages in four studies, {len(disposal)} Oxford day/night pairs")


if __name__ == "__main__":
    main()
