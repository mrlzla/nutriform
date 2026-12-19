"""Plot the historical series and pooled survey associations from Lean."""
import csv
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"
BIN = ROOT / ".lake/build/bin/nutriform"
teal, rust, ink, gray = "#076e64","#b35129","#18363b","#486365"


def start(title, height):
    return [f'<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="{height}" viewBox="0 0 1000 {height}">',
            f'<title>{title}</title><rect width="1000" height="{height}" fill="#f9faf7"/>',
            '<g font-family="system-ui, sans-serif">',text(38,46,title,28,ink,660)]


def text(x,y,label,size=16,color=gray,weight=400,anchor="start"):
    return f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-size="{size}" font-weight="{weight}" fill="{color}">{label}</text>'


def line(x,y,x1,y1,color="#ccd9d6",width=1):
    return f'<path d="M{x} {y} L{x1} {y1}" stroke="{color}" stroke-width="{width}"/>'


def save(name, parts):
    (DOC/name).write_text("\n".join(parts+["</g></svg>"])+"\n")


def history():
    data = subprocess.check_output([BIN,"diet","validate","oil-context","history"],text=True).splitlines()
    points = [s.split(" | ") for s in data[1:10]]
    parts = start("US cooking-oil supply kept rising after heart deaths peaked",625)
    parts.append(text(38,79,"Period averages, 1909–1999. Each chart has its own vertical scale."))
    for offset,col,cap,color,label in [(145,1,32,teal,"Salad and cooking oils available • lb per person per year"),
                                      (370,2,600,rust,"Age-adjusted heart-disease deaths • annual rate per 100,000")]:
        parts.append(text(38,offset-23,label,19,color,640))
        for tick in (0,cap/2,cap):
            y=offset+146*(1-tick/cap)
            parts.extend([line(86,y,950,y),text(70,y+5,f"{tick:g}",14,anchor="end")])
        for i,row in enumerate(points):
            x=115+i*100
            val=float(row[col])
            y=offset+146*(1-val/cap)
            parts.append(f'<rect x="{x-26}" y="{y}" width="52" height="{offset+146-y}" fill="{color}"/>')
            inside = offset+146-y > 34
            parts.append(text(x,y+21 if inside else y-9,f'{val:.1f}' if col==1 else f'{val:.0f}',15,
                              "#ffffff" if inside else color,600,"middle"))
            if col==2:
                parts.append(text(x,542,row[0],14,ink,500,"middle"))
    parts.extend([text(38,579,"The oil series includes non-seed oils. Mortality also depends on survival after an event.",16,ink,550),
                  text(38,605,"USDA Table 1c and CDC/NCHS 6rkc-nb2q. Death registration expanded through 1933 and coding changed over time.",14)])
    save("oil-history.svg",parts)


def association():
    parts=start("Seed-oil estimates across dietary adjustments",475)
    parts.append(text(38,78,"Odds of death from heart disease within eight years per additional 10 g of recipe oil per 2,000 kcal."))
    pos = lambda x: 585+950*(x-1)
    for i in range(-2,3):
        x=pos(1+0.1*i)
        parts.extend([line(x,128,x,382,"#718985" if i==0 else "#d7e1df",2 if i==0 else 1),
                      text(x,404,f"{1+0.1*i:.1f}",14,gray,500,"middle")])
    parts.append(text(38,111,"NHANES 2005–2010 • adults aged 40–79",16,teal,600))
    for j,(source,model,label) in enumerate([
        ("one","oil","Oil + background factors"),
        ("one","joint","Add processing categories"),
        ("one","full","Add nutrients and food groups"),
        ("matched","full","Same two-day sample, day 1 only"),
        ("two","full","Same sample, both days")]):
        with (DOC/f"oil-odds-{source}.csv").open() as f:
            r=next(r for r in csv.DictReader(f) if r["sample"]=="pooledHeart" and r["model"]==model and r["term"]=="oil10g")
        v,l,u=[float(r[k]) for k in ("odds_ratio","normal_low","normal_high")]
        y=157+j*48+(15 if j>=3 else 0)
        color=teal if j<3 else rust
        parts.extend([text(38,y+5,label,16,ink,500),line(pos(l),y,pos(u),y,color,3),
                      f'<circle cx="{pos(v)}" cy="{y}" r="6" fill="{color}"/>',
                      text(965,y+5,f"{v:.2f} ({l:.2f}–{u:.2f})",16,color,620,"end")])
    parts.extend([line(38,278,965,278),text(38,444,"Survey-weighted estimates with approximate 95% intervals. All cross 1, the value for no association.",16)])
    save("oil-associations.svg",parts)


if __name__=="__main__":
    history()
    association()
