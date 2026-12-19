"""Join Glucotypes S5 and S8 by participant, keeping original files private."""
from hashlib import sha256
from pathlib import Path
import sqlite3

import pandas as pd
import requests

ROOT = Path(__file__).resolve().parents[1] / "data/build/physiology"
DIGESTS = {
    14: "fa1a43cc870bc4bc98f6af47b5e59e1168d77ec9664a3187cad2b9e623911ad6",
    17: "082470c6d9c3a7add37169b85dd1fbed34a4bdedd0e314d0780d8661a63df168",
}


def source(i):
    path = ROOT / f"hall{i}"
    ROOT.mkdir(exist_ok=True, parents=True)
    if path.exists():
        data = path.read_bytes()
    else:
        url = ("https://journals.plos.org/plosbiology/article/file?"
               f"id=10.1371/journal.pbio.2005143.s0{i}&type=supplementary")
        for attempt in range(5):
            try:
                response = requests.get(url, timeout=(6, 60))
                response.raise_for_status()
                data = response.content
                break
            except requests.RequestException:
                if attempt == 4:
                    raise
    if sha256(data).hexdigest() != DIGESTS[i]:
        raise ValueError(f"Unexpected Hall supplement s0{i}")
    if not path.exists():
        path.write_bytes(data)
    return path


def prepare():
    # S8 includes participants outside the final S5 study roster, multiple
    # hormone dates and missing draws. The OGTT glucose visit defines the day.
    with sqlite3.connect(source(14).as_uri()+"?mode=ro", uri=True) as db:
        roster = pd.read_sql_query("SELECT userID,SSPG,FBG,insulin FROM clinical", db)
    roster = roster.set_index("userID").apply(pd.to_numeric, errors="coerce")
    s = pd.read_table(source(17)).dropna(subset=["value"])
    s = s[s.userID.isin(roster.index)]
    measured = s[s.parameter == "SSPG"].set_index("userID")
    pd.testing.assert_series_equal(measured.value.sort_index().astype(float),
                                   roster.SSPG.dropna().sort_index().astype(float),
                                   check_names=False)
    grid = s.pivot(index=["userID", "date"], columns=["parameter","timepoint_mins"], values="value")
    grid.columns = [f"{k}_{int(t)}" for k,t in grid.columns]
    draws = ["OGTT_0","OGTT_30","OGTT_120"]
    eligible = grid.dropna(subset=draws).reset_index().set_index("userID")
    rows = eligible.join(roster.dropna(subset=["SSPG"]), how="inner", validate="1:1").sort_index()
    dates = pd.to_datetime(measured.date.reindex(rows.index), format="%Y-%m-%d", errors="coerce")
    gap = (dates-pd.to_datetime(rows.date)).dt.days.abs()
    # Clinical fasting insulin and OGTT insulin at t=0 are distinct fields.
    # Preserve both. In S8 the 'FBG' and 'insulin' labels use a placeholder
    # time of 120. Never interpret them as post-load concentrations.
    out = rows[draws+["SSPG","Insulin_uuml_0","FBG","insulin"]].copy()
    out.columns = ["g0","g30","g120","sspg","insulin0","fasting_g","fasting_i"]
    out["gap_days"] = gap.astype("Int64")
    if len(roster) != 57 or len(out) != 38 or out.insulin0.count() != 28:
        raise ValueError("Check Hall release and matched test counts")
    out = out.reset_index(drop=True)
    out.insert(0,"person", range(1,len(out)+1))
    return out


def main():
    out = prepare()
    out.to_csv(ROOT/"hall.tsv", sep="\t", index=False, na_rep="NA")
    print(f"Hall 2018: {len(out)} complete glucose + SSPG, {out.insulin0.count()} with same-day "
          f"OGTT insulin, {out.fasting_i.count()} with clinical fasting insulin, "
          f"{out.gap_days.le(180).sum()} with documented separation up to 180 days")


if __name__ == "__main__":
    main()
