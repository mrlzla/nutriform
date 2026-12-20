"""Plot measured changes and rate sensitivity in the existing excluded-study forecasts."""
import csv
from html import escape
from pathlib import Path

DOCS = Path(__file__).resolve().parents[1]/"docs"
SOURCE = DOCS/"uncertainty-tissue.csv"
FIGURE = DOCS/"tissue-ranges.svg"
PANELS = [
    ("maxArc","Maximum lipid arc · degrees",range(-100,21,20)),
    ("minCap","Minimum cap thickness · µm",range(-20,141,20)),
    ("macrophageArc","Macrophage arc · degrees",range(-30,1,5))]


def rows():
    with SOURCE.open(newline="") as src:
        return list(csv.DictReader(src))


def draw():
    data = rows()
    out = ['<svg xmlns="http://www.w3.org/2000/svg" width="1120" height="1122" viewBox="0 0 1120 1122" role="img" aria-labelledby="title summary">',
           '<title id="title">Plaque changes on excluded study arms</title>',
           '<desc id="summary">Each dot is an observed change. Bars show ranges across nine kinetic speeds and the subset close to the training optimum. The ranges miss all twelve cap changes.</desc>',
           '<rect width="1120" height="1122" fill="#fafbf9"/>',
           '<g font-family="Arial, sans-serif" fill="#173844">']
    def label(x,y,s,size=15,anchor="start",weight=400):
        out.append(f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-size="{size}" font-weight="{weight}">{escape(s)}</text>')
    def line(x1,y1,x2,y2,color="#d8e2e2",width=1):
        out.append(f'<path d="M{x1:.2f} {y1} L{x2:.2f} {y2}" stroke="{color}" stroke-width="{width}" stroke-linecap="round"/>')
    def dot(x,y):
        out.append(f'<circle cx="{x:.2f}" cy="{y}" r="5" stroke="white" stroke-width="1.5" fill="#bc4417"/>')
    label(30,44,"How much can changing the rates explain?",29,weight=700)
    label(30,73,"Changes in excluded study arms, conditional on measured exposure. Each panel has its own scale.",17)
    for x, color, width, title in [(32,"#9dbac9",10,"All nine speeds"),(249,"#006765",5,"Within 5% of best training MSE")]:
        line(x,105,x+35,105,color,width)
        label(x+50,110,title)
    dot(597,105)
    label(612,110,"Observed change")
    label(1090,110,"Ranges are sensitivity scenarios",15,"end")
    y = 154
    for target, title, ticks in PANELS:
        selected = [d for d in data if d["grid"]=="primary" and d["target"]==target]
        label(30,y,title,19,weight=700)
        label(970,y,"Near-best range",14,"end",600)
        label(1090,y,"Observed",14,"end",600)
        def x(v):
            return 287+510*(float(v)-ticks[0])/(ticks[-1]-ticks[0])
        for tick in ticks:
            label(round(x(tick),2),y+23,str(tick),13,"middle")
            line(x(tick),y+32,x(tick),y+30+32*len(selected),"#93aaac" if tick==0 else "#e2e9e9")
        y += 46
        for d in selected:
            arm = {"ali":"alirocumab","evo":"evolocumab"}.get(d["arm"],d["arm"])
            visit = " · visit "+d["visit"] if d["study"] in ("ESCORT","Adage-Joto") else ""
            label(30,y+5,d["study"]+" · "+arm+visit,14)
            for key, color, width in [("grid","#9dbac9",10),("plausible","#006765",5)]:
                lo, hi = float(d[key+"_lo"]), float(d[key+"_hi"])
                line(x(lo),y,x(hi),y,color,width)
            dot(x(d["observed"]),y)
            label(970,y+5,f"{lo:.4f} to {hi:.4f}" if abs(lo)+abs(hi)<.01 else f"{lo:.2f} to {hi:.2f}",14,"end")
            label(1090,y+5,f'{float(d["observed"]):.2f}',15,"end",600)
            y += 32
        y += 31
    label(30,1100,"Short bars can collapse to a point. Extra digits show small changes near zero. Data from NutriForm excluded-study tissue forecasts.",14)
    out.append("</g></svg>")
    return "\n".join(out)+"\n"


if __name__ == "__main__":
    print(draw(),end="")
