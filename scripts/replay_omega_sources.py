"""Opt-in replay of the phospholipid, red-cell and independent LA feeding data."""
import argparse
from hashlib import sha256
from io import BytesIO
from pathlib import Path
import re
import subprocess
from xml.etree import ElementTree as ET
from zipfile import ZipFile

import requests

from mechanism_audit import ROOT, data

CACHE = ROOT/"data/build/omega-sources"
PINS = {
    "9406118.xml":("9406118","PMC9406118.1.xml","02fe033e6bbb2383c0b42be0c415045ab911e2394f0edc9b66acaf95a7517ee2"),
    "13259401.xml":("13259401","PMC13259401.1.xml","1f75bf9a062a22fc4e505e25b80e34f0aa050eae44147f695104de6e70aefb3d"),
    "sergeant.zip":("13259401","nutrients-18-01814-s001.zip","f7f81bbc9a430caccafeba0118197d2a7231f83fff5e7364eb32ae9838413817"),
    "migraine.pdf":("8244542","ramc061407.ww.pdf","685af587eba2b1b419ddb9169bc01dab0c62a9f28e676bff82449c52c38754cc"),
}


def source(key,offline):
    pmc,name,digest = PINS[key]
    path = CACHE/key
    if offline or path.exists():
        blob = path.read_bytes()
    else:
        response = requests.get(f"https://pmc-oa-opendata.s3.amazonaws.com/PMC{pmc}.1/{name}",timeout=45)
        response.raise_for_status()
        blob = response.content
    if sha256(blob).hexdigest()!=digest:
        raise ValueError(f"Unreviewed source change at {key}")
    if not path.exists():
        path.write_bytes(blob)
    return blob


def pdf(blob):
    s = subprocess.check_output(["pdftotext","-layout","-","-"],input=blob).decode()
    return " ".join(s.split())


def final(s, endpoint_only):
    match = re.search(r"^([0-9.]+)" if endpoint_only else r"→\s*([0-9.]+)",s)
    if match is None:
        raise ValueError(f"Unrecognized composition cell {s}")
    return float(match.group(1))


def replay(offline):
    CACHE.mkdir(parents=True,exist_ok=True)
    root = ET.fromstring(source("9406118.xml",offline))
    table = root.find(".//table-wrap[@id='T1']")
    rows = [[" ".join("".join(c.itertext()).split()) for c in r] for r in table.findall(".//tr")]
    # Pair indices include the heading. The plasma rows for Mantzioris span fewer cells.
    pairs = [(1,2),(5,6),(5,7),(9,8),(8,10),(27,28),(35,36),(40,39),(46,45),(52,53),(25,24),(48,49)]
    registered = data()
    for r,(control,active) in zip(registered[:-1],pairs,strict=True):
        for j,i in enumerate((control,active)):
            if r["study"]=="Mantzioris":
                dosing = rows[i][-7:-5]
                outcome = rows[i+2][-2:]
            else:
                dosing = rows[i][3:5]
                outcome = rows[i][8:10]
            expected = [float(r[name+str(j)]) for name in ("ala","la","epa","dha")]
            actual = list(map(float,dosing))+[final(s,r["study"]=="Raatz") for s in outcome]
            if actual!=expected:
                raise ValueError((r["study"],i,expected,actual))
    text = " ".join("".join(ET.fromstring(source("13259401.xml",offline)).itertext()).split())
    if not all(s in text for s in ("~1% energy","2.5% EN","10% EN")):
        raise ValueError("Check Sergeant diet targets")
    with ZipFile(BytesIO(source("sergeant.zip",offline))) as z:
        page = pdf(z.read("nutrients-4265303-supplementary.pdf"))
    for name,value in [("EPA",registered[-1]["epa1"]),("DHA",registered[-1]["dha1"]),
                       ("ARA/EPA","1.39"),("5-HETE/5-HEPE","1.53")]:
        if f"{name} 12 (High-LA) - (Low-LA) {value} " not in page:
            raise ValueError(f"Check supplemental week 12 estimate for {name}")
    migraine = pdf(source("migraine.pdf",offline))
    for entry in ("1341 (778 to 2216)","1484 (804 to 2367)","80 (29 to 174)",
                  "0.44 (0.34 to 0.56) 0.84 (0.6 to 1.1) 0.84 (0.56 to 1.1)",
                  "3.4 (2.9 to 4.1) 5.5 (4.2 to 5.8) 5.0 (4.0 to 6.3)"):
        if entry not in migraine:
            raise ValueError(f"Check migraine supplement entry {entry}")
    print("Matched 12 paired composition rows, Sergeant diet labels and week 12 ratios, and migraine achieved intake and red-cell medians.")


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline",action="store_true")
    replay(parser.parse_args().offline)
