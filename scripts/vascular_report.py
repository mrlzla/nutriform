"""Package the Lean validation exports as one offline comparison of the eight new tests."""
import csv
from html import escape
import io
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data/build"
TITLES = {
    "coronary-ivus-pav": ("Coronary imaging", "LDL-C exposure and plaque"),
    "ApoB duration": ("Coronary events", "ApoB difference and duration"),
    "ApoB plaque contrast": ("Coronary imaging", "ApoB exposure and plaque"),
    "Hard-cheese matrix vs equal-fat null": ("Dairy", "Hard cheese vs butter"),
    "Hard-cheese matrix vs dose-independent fitted contrast": ("Dairy", "Does the amount of dairy fat help?"),
    "Dairy calcium": ("Dairy", "Calcium and fecal fat loss"),
    "sunflower-oil-tpc": ("Oil chemistry", "Total polar compounds"),
    "sunflower-oil-anisidine": ("Oil chemistry", "Secondary oxidation"),
}


def read(mode):
    raw = subprocess.check_output([ROOT / ".lake/build/bin/nutriform", "diet", "validate", mode],
                                  cwd=ROOT, text=True)
    return list(csv.DictReader(io.StringIO(raw)))


def panel(score, rows):
    group, title = TITLES[score["module"]]
    cells = {key: escape(value) for key, value in score.items()}
    width = max(float(score[key]) for key in ("baseline_mae", "model_mae")) or 1
    def bar(key, style):
        x = float(score[key]) / width
        return f'<div class="bar"><span class="{style}" style="width:{100*x:.2f}%"></span></div>'
    trials = []
    for r in rows:
        tds = "".join(f"<td>{escape(r[key])}</td>" for key in
                      ("split", "study", "arm", "observed", "baseline", "model", "low", "high"))
        trials.append("<tr>" + tds + "</tr>")
    return f"""
    <details data-group="{group}">
      <summary><span class="title"><small>{group}</small>{title}<em>{cells['unit']}</em></span>
        <span class="bars">{bar("baseline_mae","base")}{bar("model_mae","new")}</span>
        <span class="nums"><b>{cells['baseline_mae']}</b><b>{cells['model_mae']}</b></span>
        <span class="finding">{cells['comparison']}<em>Closer in {cells['studies_improved']} of {cells['test_studies']} studies</em></span>
      </summary>
      <section><p><strong>{cells['endpoint']}</strong></p>
      <p>Baseline — {cells['baseline_name']}<br>Model — {cells['model_name']}</p>
      <p>{cells['assumptions']}</p>
      <div class="table"><table><thead><tr><th>Split</th><th>Study</th><th>Arm</th><th>Observed</th><th>Baseline</th><th>Model</th><th>Low</th><th>High</th></tr></thead>
      <tbody>{''.join(trials)}</tbody></table></div></section>
    </details>"""


def main():
    scores = [x for x in read("csv") if x["module"] in TITLES]
    arms = [x for x in read("rows") if x["module"] in TITLES]
    if len(scores) != len(TITLES) or len(arms) != 75:
        raise ValueError("Check endpoint coverage before building the report")
    panels = []
    for s in scores:
        rows = [r for r in arms if r["module"] == s["module"]]
        if sum(r["split"] == "test" for r in rows) != int(s["test_rows"]):
            raise ValueError(s["module"])
        panels.append(panel(s, rows))
    OUT.mkdir(exist_ok=True, parents=True)
    (OUT / "vascular.html").write_text(Path(__file__).with_name("vascular.html").read_text()
                                       .replace("__PANELS__", "\n".join(panels)))


if __name__ == "__main__":
    main()
