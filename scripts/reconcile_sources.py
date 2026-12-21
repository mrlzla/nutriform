"""Replay pinned NCBI JATS tables and a publisher DOCX supplement into a review ledger."""
import argparse
import csv
from hashlib import sha256
from io import StringIO
import math
from pathlib import Path
import re
from xml.etree import ElementTree as ET

import requests
import prepare_causal_lipids as wang

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT/"data/build/reliability"
STUDIES = ROOT/"data/curated/studies"
LEDGER = ROOT/"docs/source-reconciliation.csv"
PINS = {
    "4985840":"e5129aa2020a766eb97b7b065b9cacfba95a273e9da881808199fc02ad4ef943",
    "1368980":"c4d8396ba3a9d3405c7e9b266d628630a59e445a5f8ccb74166cb14692a4e911",
    "3701293":"02b1e211308b986ee384bcdb6b60467ba47f3e448dc107820c8ee86bc30bc304",
    "3918974":"15551e8d5f75a9018de51dc5fdcf56bed1ce138207a205200c9b71f116933c49",
    "5380896":"d5e86e4d658bd141299b3648d32748a8f36f652303cdf31b9e8d89d7ebba7de0",
    "2949959":"ee749d252069f87adbf144ea147f6a6b2dfbcd3438ff531ab7c160058436dfc3",
    "2760530":"0308adadc2f74d8c8262c4d3cb05edf944161663ac796b56de8a6ed77a26c818",
}


def require(ok, msg):
    if not ok:
        raise ValueError(msg)


def xml(pmc, offline):
    file = CACHE/(pmc+".xml")
    if file.exists():
        blob = file.read_bytes()
    else:
        require(not offline, f"Missing cached PMC{pmc}")
        obj = f"PMC{pmc}.1"
        r = requests.get(f"https://pmc-oa-opendata.s3.amazonaws.com/{obj}/{obj}.xml",timeout=60)
        r.raise_for_status()
        blob = r.content
    require(sha256(blob).hexdigest()==PINS[pmc], f"Unreviewed source change for PMC{pmc}")
    root = ET.fromstring(blob)
    if not file.exists():
        file.write_bytes(blob)
    return root


def text(x):
    return " ".join("".join(x.itertext()).replace("−","-").split())


def table(root, key, heading):
    t, = root.findall(f".//table-wrap[@id='{key}']")
    require(heading in text(t.find(".//thead")),f"Header changed in {key}")
    return [[text(c) for c in tr] for tr in t.findall(".//tbody/tr")]


def row(rows, label):
    match, = [r for r in rows if r[0]==label]
    return match


def ci(s):
    num = r"(-?\d+(?:\.\d+)?)"
    match = re.fullmatch(num+r" \("+num+" to "+num+r"\)",s)
    require(match is not None, f"Unexpected interval {s}")
    x,lo,hi = map(float,match.groups())
    require(lo<=x<=hi,"Estimate outside limits")
    return x,lo,hi


def extract(offline):
    # Table adapters depend on reviewed identifiers, headers, units and exact file versions.
    roots = {id:xml(id,offline) for id in PINS}
    out = []
    def add(id,cohort,field,value):
        out.append((id,cohort,field,value))
    h = table(roots["4985840"],"OPENHRT2016000409TB1","CHD deaths Int/Ctrl")
    for pos,name,label in [(0,"Rose-corn","Rose Corn"),(1,"Low-fat-MI","Low-fat Diet"),
                           (2,"MRC-soya","MRC Soya"),(4,"Oslo","Oslo"),(5,"Sydney","Sydney"),
                           (6,"DART-fat","DART Fat"),(8,"STARS","STARS")]:
        r = h[pos]
        require(r[0].startswith(label) and r[2]=="S","CHD trial mapping changed")
        n,m = map(int,re.match(r"(\d+)/(\d+)",r[1]).groups())
        a,b = map(int,re.match(r"(\d+)/(\d+)",r[6]).groups())
        require(0<a<=n and 0<b<=m,"Invalid deaths")
        add("4985840",name,"effect",(a/n)/(b/m))
        if name not in ("Oslo","Sydney"):
            add("4985840",name,"se",math.sqrt(1/a-1/n+1/b-1/m))
    for pmc,name,key,header,label,col,factor in [
        ("3701293","GEICO","tbl3","adjustedb","LDL cholesterol (mg/dl)",8,1),
        ("3918974","Eco-Atkins","BMJOPEN2013003505TB3","Between-treatment","LDL-C",5,.0259)]:
        for k,v in zip(["effect","lo","hi"],ci(row(table(roots[pmc],key,header),label)[col])):
            add(pmc,name,k,v/factor)
    ld = row(table(roots["5380896"],"tbl4","0–6"),"LDL")[2]
    x,w = map(float,re.fullmatch(r"(-?[\d.]+) \(([\d.]+)\)",ld).groups())
    for k,v in zip(["effect","lo","hi"],[x,x-w,x+w]):
        add("5380896","BROAD",k,v/.0259)
    f = table(roots["2949959"],"T2","Low-Fat DietLow-Carbohydrate Diet")
    require(f[0][0]=="Weight, kg" and f[3][0]=="12 mo","Foster visit changed")
    (x,l,h),(y,u,v) = map(ci,f[3][1:3])
    add("2949959","Foster-2010","effect",x-y)
    add("2949959","Foster-2010","se",math.hypot(h-l,v-u)/3.92)
    f = table(roots["1368980"],"T6","Week 12")
    require(f[3][0].startswith("LDL Cholesterol") and [r[1] for r in f[3:5]]==["VLCARB","VLF"],
            "Noakes lipid or comparator changed")
    (x,a),(y,b) = [tuple(map(float,re.fullmatch(r"(-?[\d.]+) ± ([\d.]+)[ab]",r[-1]).groups()))
                   for r in f[3:5]]
    add("1368980","Noakes","effect",x-y)
    add("1368980","Noakes","se",math.hypot(a,b))
    abstract = text(roots["2760530"].find(".//abstract"))
    cases = re.search(r"I = (\d+), C = (\d+)",abstract)
    rates = re.findall(r"([\d.]+) per 1000 person-years",abstract)
    require(cases and len(rates)==2 and "Intervention-group" in abstract,"Newcastle rate labels changed")
    add("2760530","EDIPS-Newcastle","effect",float(rates[0])/float(rates[1]))
    add("2760530","EDIPS-Newcastle","se",math.sqrt(sum(1/int(n) for n in cases.groups())))
    return out


def replay(offline):
    CACHE.mkdir(exist_ok=True,parents=True)
    records = {}
    for p in STUDIES.glob("reliability-*.tsv"):
        with p.open() as src:
            for r in csv.DictReader(src,delimiter="\t"):
                require(r["cohort"] not in records,"Duplicate cohort")
                records[r["cohort"]] = r
    with (ROOT/"docs/claim-holdouts.csv").open() as src:
        for r in csv.DictReader(src):
            if r["split"]=="rotate":
                require(r["excluded_cohort"] not in records,"Duplicate legacy cohort")
                records[r["excluded_cohort"]] = {"effect":r["observed"]}
    buf = StringIO()
    w = csv.writer(buf,lineterminator="\n")
    w.writerow(["source","cohort","field","extracted","registered","status"])
    for pmc,key,field,value in extract(offline):
        expected = float(records[key][field])
        ok = abs(expected-value)<=1.1e-6
        w.writerow(["PMC"+pmc,key,field,f"{value:.8f}",expected,"match" if ok else "review"])
    # The existing Wang adapter pins both the publication XML and the original DOCX.
    wang.OUTPUT.mkdir(parents=True,exist_ok=True)
    arms,special = wang.arm_table(wang.fetch("wang-s2.docx",offline))
    pool = wang.pooled_table(wang.fetch("wang.xml",offline))
    for key,_,arm_label,pool_label in wang.ENDPOINTS:
        if pool_label is None:
            continue
        n,m = tuple(map(int,special)) if arm_label.endswith("a") else (23,24)
        for i,visit in enumerate(["baseline","followup"]):
            a,b = (int(wang.mean_tenths(arms[arm_label][j+i])) for j in (1,4))
            v = int(wang.mean_tenths(pool[pool_label][1+i]))
            ok = abs(a*n+b*m-v*(n+m))<=n+m
            w.writerow(["PMC13472412+S2","Wang",key+"_"+visit,f"{(a*n+b*m)/(10*(n+m)):.8f}",
                        v/10,"match" if ok else "review"])
    return buf.getvalue()


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true")
    args = parser.parse_args()
    report = replay(args.offline)
    target = CACHE/"source-reconciliation.csv"
    target.write_text(report)
    print(target)
    if not LEDGER.exists() or LEDGER.read_text()!=report:
        raise SystemExit("Unreviewed reconciliation. Inspect candidate before updating the registry.")
