"""Plot Lean's tissue rate profiles. Each curve is relative to its own minimum."""
from pathlib import Path
from math import ceil

DOC = Path(__file__).resolve().parents[1]/"docs"
rows = [line.split()[2:] for line in (DOC/"kinetics-tissue.txt").read_text().splitlines()
        if line.startswith("  profile speed:")]
titles = ["Lipid arc", "Cap thickness", "Inflammation · PACMAN fit", "Inflammation · COLOCT fit"]
svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="590" viewBox="0 0 1000 590">',
       '<title>Speed multipliers and relative training error</title>',
       '<rect width="1000" height="590" fill="#fafaf8"/>',
       '<g font-family="system-ui,sans-serif" fill="#183439">']


def text(x, y, msg, size=15, weight=400, align="start"):
    svg.append(f'<text x="{x}" y="{y}" text-anchor="{align}" font-size="{size}" font-weight="{weight}">{msg}</text>')


text(36,43,"How tightly do the data constrain response speed?",29,650)
text(36,74,"Excess training error above the best fit. Each panel has its own vertical scale. The shaded band spans 0–5%.",16)
for j,(name,row) in enumerate(zip(titles,rows)):
    left,top = 98+479*(j%2),143+219*(j//2)
    mse = [float(t.split(":")[1]) for t in row]
    error = [100*(t/min(mse)-1) for t in mse]
    ymax = ceil(max(error)/5)*5
    def y(v):
        return top+122*(1-v/ymax)
    text(left-56,top-18,name,18,650)
    svg.append(f'<rect x="{left}" y="{y(5)}" width="352" height="{y(0)-y(5)}" fill="#d9eae1"/>')
    for v in (0,ymax/2,ymax):
        text(left-12,y(v)+5,f"{v:g}%",14,400,"end")
        svg.append(f'<path d="M {left} {y(v)} h 352" stroke="#bfd1ce"/>')
    points = " ".join(f"{left+44*i},{y(val):.3f}" for i,val in enumerate(error))
    svg.append(f'<polyline points="{points}" stroke="#146a66" fill="none" stroke-width="3"/>')
    for i,val in enumerate(error):
        color = "#b94421" if val == 0 else "#146a66"
        svg.append(f'<circle cx="{left+44*i}" cy="{y(val)}" fill="{color}" r="{6 if val==0 else 4}"/>')
    for i,s in enumerate(("1/16×","1/4×","1×","4×","16×")):
        text(left+88*i,top+147,s,14,400,"middle")
text(36,560,"Orange marks the fitted speed. Every optimum is at a search boundary, including after widening the search.",16,550)
(DOC/"kinetics-profiles.svg").write_text("\n".join(svg+['</g></svg>'])+"\n")
