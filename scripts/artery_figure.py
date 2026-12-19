"""Make a two-panel SVG from Lean's participant-level aggregate export."""
from pathlib import Path
import re

DOC = Path(__file__).resolve().parents[1]/"docs"
report = (DOC/"artery-participants.txt").read_text()
parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="510" viewBox="0 0 1000 510" role="img">',
         '<title>Coronary calcium volume prediction error on excluded participants</title>',
         '<rect width="1000" height="510" fill="#fafaf7"/>',
         '<g font-family="system-ui, sans-serif" fill="#19383a">']


def label(x, y, text, size=16, weight=400, color="#19383a"):
    parts.append(f'<text x="{x}" y="{y}" font-weight="{weight}" font-size="{size}" fill="{color}">{text}</text>')


def bar(x, y, length, color):
    parts.append(f'<rect x="{x}" y="{y}" width="{length:.2f}" height="12" rx="3" fill="{color}"/>')


label(35,44,"How well did the model predict coronary calcium volume?",27,650)
label(35,74,"Mean absolute error in CT volume units. Shorter bars indicate smaller errors. Each panel has its own scale.")
colors = ["#667a90","#ab6328","#047461"]
for x,txt,col in zip([35,290,573],["Unchanged","Proportional growth","Mineral accumulation"],colors):
    bar(x,98,22,col)
    label(x+30,110,txt)
for x,title,sub,scale,keys in [
    (35,"Test on Gong et al.","Fit on NOCTx • 113 participants",40,[("month3","3 mo"),("month6","6 mo"),("NOCTx to Gong","12 mo")]),
    (521,"Test on NOCTx","Fit on Gong et al. • 246 participants",150,[("Gong to NOCTx","1 yr"),("year2","2 yr"),("year3","3 yr")])]:
    label(x,160,title,21,650)
    label(x,186,sub)
    for i,(tag,t) in enumerate(keys):
        y = 212+i*82
        block = report.split(tag+" volume, n=")[1].splitlines()
        count = block[0].split("->")[1].split(",")[0]
        label(x,y+21,t,16,600)
        label(x,y+43,"n = "+count,14)
        for j,k in enumerate(["unchanged","proportional","mineral"]):
            line = next(r for r in block if r.startswith("  "+k+" MAE "))
            val = float(re.search(r"MAE ([0-9.]+)",line)[1])
            width = val/scale*290
            bar(x+80,y+j*19,width,colors[j])
            label(x+88+width,y+j*19+11,f"{val:.1f}",14)
label(35,485,"The same participants can contribute at multiple times. Only 72 of 114 in NOCTx had three-year measurements.",15)
parts.append("</g></svg>")
(DOC/"artery-ct.svg").write_text("\n".join(parts))
