"""Extract only extra visits needed for published summaries. Never enter forecasts."""
import pandas as pd
from prepare_mediation import OUT, require, bath_source


def extract():
    d = pd.read_excel(OUT/"breakfast.xlsx", sheet_name="Sheet1").dropna(subset=["Participant Code"])
    require(d.columns[54] == "Week 6 Physical Activity Thermogenesis (kcal/d)" and
            d["Participant Code"].is_unique, "Check Betts last visit")
    late = pd.DataFrame({"person":range(1,len(d)+1),"assigned":d["Treatment Group"].eq("Fasting").astype(int),
                         "week6":d.iloc[:,54]})
    raw = pd.read_excel(bath_source(), sheet_name="Sheet1", header=None)
    paee = {}
    for c, label, name in [(435,"Baseline","baseline"),(441,"Week 4","week4"),(447,"Week 12","week12")]:
        require(list(raw.iloc[3:7,c]) == ["Physical activity energy expenditure",label,
                "TOTAL (kcal/day)","kcal/d"], f"Check PAEE header at {label}")
        paee[name] = pd.to_numeric(raw.iloc[7:,c], errors="raise")
    activity = pd.DataFrame({"person":range(1,len(raw)-6),"arm":raw.iloc[7:,2],**paee})
    for name, frame in [("breakfast-late",late), ("bath-paee",activity)]:
        frame.to_csv(OUT/f"{name}.tsv", sep="\t", index=False, na_rep="NA", float_format="%.9f")


if __name__ == "__main__":
    extract()
