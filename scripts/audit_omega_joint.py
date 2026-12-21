"""Independent participant replay and stratified delete-one-PSU sensitivity."""
import numpy as np
import pandas as pd
from scipy.special import expit
from scipy.optimize import minimize

from omega_event_stress import PANEL, DOC, read, render

MODELS = {"context":[],"diet":["dose"],"high":["high"],
          "interaction":["dose","cross"],"epa":["dose","log_epa"],"ara_epa":["dose","balance"]}


def transform(df,sample):
    d = df.copy()
    if sample=="both":
        d = d.dropna(subset=["both_KCAL"])
    if sample=="no_prior":
        d = d[d.prior==0]
    def field(name):
        return d[("both_" if sample=="both" else "")+name].to_numpy()
    k = field("KCAL")
    la = 900*field("P182")/k
    marine = np.log((1+10*(field("P205")+field("P226")))/2)
    d = d.copy()
    d["dose"] = (la-6)/5
    d["high"] = (la>=10).astype(int)
    d["cross"] = d.dose*marine
    d["log_epa"] = np.log(d.epa/50)
    d["balance"] = np.log(d.ara/d.epa/15)
    x = np.column_stack([np.ones(len(d)),(d.age-60)/10,d.male,(d.bmi-28)/5,(d.sbp-130)/20,
                         d.smoking,d.diabetes,d.prior,np.log(k/2000),(400*field("PROT")/k-16)/5,
                         (900*field("TFAT")/k-35)/10,
                         (900*(field("TFAT")-field("SFAT")-field("P182"))/k-17)/5,
                         140*field("ALCO")/k,900*field("P183")/k-.7,marine])
    return d.reset_index(drop=True),x


def weights(d,mode):
    if mode=="unweighted":
        return np.ones(len(d))
    return (d.weight/d.groupby("year").weight.transform("sum")).to_numpy()


def fit(x,y,w,binary):
    w = w/w.mean()
    penalty = np.eye(x.shape[1])
    penalty[0,0] = 0
    if not binary:
        return np.linalg.solve((x.T*w)@x+penalty,x.T@(w*y))
    def fun(b):
        z = x@b
        return (np.dot(w,np.logaddexp(0,z)-y*z)+.5*b@penalty@b,
                x.T@(w*(expit(z)-y))+penalty@b)
    result = minimize(fun,np.zeros(x.shape[1]),method="BFGS",jac=True,options={"gtol":1e-8})
    if np.max(abs(result.jac))>1e-5:
        raise ValueError(f"Check score equation {result.message}")
    return result.x


def replay(panel):
    archive = read(DOC/"omega-joint.csv")
    keys = set()
    for sample in ["day1","unweighted","both","no_prior"]:
        d,core = transform(panel,sample)
        w = weights(d,sample)
        for r in archive:
            if r["sample"]!=sample:
                continue
            year = int(r["excluded"])
            test = d.year.to_numpy()==year
            tr = ~test
            if (set(d.year[tr])!=set(map(int,r["training"].split("|"))) or
                    sum(test)!=int(r["n_test"]) or sum(tr)!=int(r["n_train"]) or
                    d.event[test].sum()!=int(r["events_test"]) or d.event[tr].sum()!=int(r["events_train"])):
                raise ValueError("Invalid cycle or event counts")
            keys.add((sample,year,r["model"],r["target"]))
            cols = MODELS[r["model"]]
            x = np.column_stack([core,d[cols]])
            binary = r["target"]=="death54"
            y = d.event.to_numpy() if binary else d.log_epa.to_numpy()
            b = fit(x[tr],y[tr],w[tr],binary)
            values = x[test]@b
            yt,wt = y[test],w[test]
            if binary:
                values = expit(values)
                pos,neg = values[yt==1],values[yt==0]
                dif = pos[:,None]-neg
                concordance = (dif>0)+.5*(dif==0)
                auc = np.average(concordance,weights=np.outer(wt[yt==1],wt[yt==0]))
                np.testing.assert_allclose(auc,float(r["auc"]),atol=5.1e-7)
            expected = [float(r[f]) for f in ["observed_mean","predicted_mean","mse","mae"]]
            actual = [np.average(v,weights=wt) for v in [yt,values,(yt-values)**2,abs(yt-values)]]
            if cols:
                actual.extend(b[15:])
                expected.extend([float(r[k]) for k in ["diet_coef","extra_coef"][:len(cols)]])
            np.testing.assert_allclose(actual,expected,atol=7e-7,rtol=0)
    if len(keys)!=120 or len(archive)!=120:
        raise ValueError("Missing or repeated model row")


def jackknife(panel):
    """Approximate sensitivity of the primary fixed fold, including training variability."""
    d,core = transform(panel,"day1")
    test = d.year.to_numpy()==2013
    year = d.year.to_numpy()
    weight = d.weight.to_numpy()
    epa = d.log_epa.to_numpy()
    event = d.event.to_numpy()
    designs = {name:np.column_stack([core,d[cols]]) for name,cols in MODELS.items()}
    def estimates(factors):
        w = weight*factors
        for c in np.unique(year):
            w[year==c] /= w[year==c].sum()
        # Zero-weight PSU rows remain in the design so the ridge multiplier stays fixed.
        results = {}
        for target,y,is_event in [("log_epa",epa,False),("death54",event,True)]:
            losses = {}
            for name in (["context","diet","high","epa","ara_epa"] if is_event else ["context","diet","high"]):
                x = designs[name]
                b = fit(x[~test],y[~test],w[~test],is_event)
                pred = x[test]@b
                losses[name] = np.average((y[test]-(expit(pred) if is_event else pred))**2,weights=w[test])
                if name!="context":
                    results[target,name,"last_slope"] = b[-1]
                    baseline = "diet" if name in ("epa","ara_epa") else "context"
                    results[target,name,"mse_gain"] = losses[baseline]-losses[name]
        return results
    point = estimates(np.ones(len(d)))
    variance = np.zeros(len(point))
    for _,stratum in d.groupby(["year","stratum"]):
        count = int(stratum.units.iloc[0])
        if count<2 or not set(stratum.psu)<=set(range(1,count+1)):
            raise ValueError("Unexpected masked variance units")
        vals = []
        for j in range(1,count+1):
            factors = np.ones(len(d))
            factors[stratum.index] = count/(count-1)
            factors[stratum.index[stratum.psu==j]] = 0
            vals.append(list(estimates(factors).values()))
        variance += (count-1)/count*np.square(vals-np.mean(vals,axis=0)).sum(axis=0)
    for (key,value),se in zip(point.items(),np.sqrt(variance),strict=True):
        yield dict(target=key[0],model=key[1],metric=key[2],
                   estimate=f"{value:.9f}",delete_psu_se=f"{se:.9f}")


if __name__=="__main__":
    panel = pd.read_table(PANEL)
    replay(panel)
    dest = PANEL.parent/"jackknife.csv"
    dest.write_text(render(jackknife(panel)))
    print("Reproduced 120 fits.",dest)
