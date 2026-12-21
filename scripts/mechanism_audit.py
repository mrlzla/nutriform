"""Independent omega refits and study-level directional sensitivity on public aggregates."""
from collections import defaultdict
import csv
from itertools import product
from pathlib import Path
import math
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT/"docs"
DATA = ROOT/"data/curated/studies"
RATES = (0,5,10,15,20)


def read(path):
    with path.open(newline="") as src:
        return list(csv.DictReader(src,delimiter="\t" if path.suffix==".tsv" else ","))


def data():
    return read(DATA/"omega-response.tsv")


def arm(a,l):
    x,z = np.log((a+.5)/1.5),np.log((l+3)/8)
    return np.array([x,z,x*z,np.log(a/l),np.log(a/(1+a+l/6))])


def omega(rows):
    x = np.array([arm(float(r["ala1"]),float(r["la1"]))-
                  arm(float(r["ala0"]),float(r["la0"])) for r in rows])
    y = np.array([[math.log(float(r[k+"1"])/float(r[k+"0"])) for k in ("epa","dha")] for r in rows])
    return x,y


def refits(rows):
    # One common mask over source study identities. Each fold uses only
    # non-target entries of that mask; validation outcomes never change.
    x,y = omega(rows)
    studies = sorted(set(r["study"] for r in rows if r["matrix"]=="PL"))
    masks = np.array(list(product([0,1],repeat=len(studies))))
    fitted = {}
    for i,r in enumerate(rows):
        idx = [j for j,s in enumerate(rows) if s["matrix"]=="PL" and s["study"]!=r["study"]]
        group = [studies.index(rows[j]["study"]) for j in idx]
        w = np.array([1/group.count(k) for k in group])
        signed = 1-2*masks[:,group]
        fitted[i] = {}
        for name,cols in [("precursor",[0]),("ratio",[3]),("competition",[4]),
                          ("additive",[0,1]),("interaction",[0,1,2])]:
            design = x[idx][:,cols]
            inverse = np.linalg.solve((design.T*w)@design+.1*np.eye(len(cols)), design.T*w)
            fitted[i][name] = (signed*(x[i,cols]@inverse))@y[idx]
    return masks,y,fitted


def training_stress():
    rows = data()
    masks,y,fitted = refits(rows)
    counts = masks.sum(axis=1)
    for endpoint,key in enumerate(["epa","dha"]):
        for matrix in ["PL","RBC","plasma"]:
            sub = sorted({r["study"] for r in rows if r["matrix"]==matrix})
            scores = {}
            for model in fitted[0]:
                loss = []
                for study in sub:
                    loss.append(np.mean([abs(fitted[i][model][:,endpoint]-y[i,endpoint])
                        for i,r in enumerate(rows) if r["study"]==study and r["matrix"]==matrix],axis=0))
                scores[model] = np.mean(loss,axis=0)
            for pct in RATES:
                p = pct/100
                prob = p**counts*(1-p)**(masks.shape[1]-counts)
                if abs(prob.sum()-1)>1e-10:
                    raise ValueError("Invalid reversal probability")
                improve = scores["interaction"] < scores["additive"]-1e-10
                yield dict(endpoint=key,matrix=matrix,pct=pct,studies=len(sub),
                           **{name:f"{values@prob:.8f}" for name,values in scores.items()},
                           probability_lower_mae=f"{prob@improve:.8f}")


def evidence():
    # Exploratory directional questions specified separately from predictive gains.
    # Goyens is the sole PL study with a matched-ALA pair. Liou reports an EPA
    # direction at 3.8 vs 10.5 E% LA. Never infer EPA from its ARA/EPA ratio.
    groups = defaultdict(lambda:defaultdict(list))
    for r in data():
        if r["study"] in ("Goyens","Sergeant") and r["ala0"]==r["ala1"]:
            groups["higher-LA-lower-EPA"][r["study"]].append(float(r["epa0"])-float(r["epa1"]))
        if r["matrix"]=="PL" and float(r["ala1"])>float(r["ala0"]):
            for outcome in ("epa","dha"):
                groups["higher-ALA-higher-"+outcome][r["study"]].append(
                    math.log(float(r[outcome+"1"])/float(r[outcome+"0"])))
    groups["higher-LA-lower-EPA"]["Liou"].append(1)  # only sign used
    for r in read(DATA/"salt-response.tsv"):
        # Sodium-targeted and substitution arms only. Potassium-only arms
        # and the Berry fruit/vegetable arms answer a separate question.
        if r["study"]=="Berry-2010" or r["contrast"]=="potassium-vs-placebo":
            continue
        groups["sodium-and-sbp-same-direction"][r["study"]].append(
            float(r["delta_urine_na"])*float(r["delta_sbp_mmhg"]))
    for r in read(DOC/"mechanism-results.csv"):
        key = r["family"]
        if key in ("oil-heating","oil-refining"):
            groups[key+"-lower-tocopherols"][r["study"]].append(-float(r["observed"]))
        if key=="nonstatin-apo" and r["study"]!="dal-OUTCOMES":
            groups["nonstatin-lower-apo-lower-events"][r["study"]].append(-float(r["observed"]))
        if key=="statin-apo":
            groups["excluded-statin-lower-apo-lower-events"][r["study"]].append(-float(r["observed"]))
    for question,values in groups.items():
        signs = [int(np.sign(np.mean(v))) for v in values.values()]
        n = len(signs)
        for pct in RATES:
            count = 0
            for mask in product([0,1],repeat=n):
                wins = sum(s*(-1)**m>0 for s,m in zip(signs,mask,strict=True))
                if 2*wins>n:
                    count += pct**sum(mask)*(100-pct)**(n-sum(mask))
            stable = n>1 and 2*(signs.count(1)-1)>n-1
            yield dict(question=question,pct=pct,cohorts="|".join(values),studies=n,
                       supporting=signs.count(1),neutral=signs.count(0),opposing=signs.count(-1),
                       majority_probability=f"{count/100**n:.9f}",
                       passes=int(stable and 10*count >= 9*100**n))


def export(rows):
    from io import StringIO
    out = StringIO()
    values = list(rows)
    writer = csv.DictWriter(out,fieldnames=list(values[0]),lineterminator="\n")
    writer.writeheader()
    writer.writerows(values)
    return out.getvalue()


if __name__=="__main__":
    folder = ROOT/"data/build"
    folder.mkdir(exist_ok=True,parents=True)
    for name,fn in [("omega-refits",training_stress),("mechanism-directions",evidence)]:
        path = folder/(name+".csv")
        path.write_text(export(fn()))
        print(path)
