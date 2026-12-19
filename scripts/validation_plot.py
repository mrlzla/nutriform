"""Render NutriForm's Lean validation exports without fitting any parameters."""
import csv
from fractions import Fraction
from html import escape
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'data/build'
BIN = ROOT / '.lake/build/bin/nutriform'


def rows(mode):
    raw = subprocess.check_output([BIN, 'ir', 'validate', mode], text=True)
    filename = 'validation-arms.csv' if mode == 'csv' else 'validation-grid.csv'
    (OUT / filename).write_text(raw)
    return list(csv.DictReader(raw.splitlines()))


def render(results, grid):
    svg = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1060 495" width="1060" height="495" role="img">',
           '<title>Predictions for two excluded trials and training error for the liver delivery grid</title>',
           '<rect width="100%" height="100%" fill="#f7f8f4"/>']
    ink, gray, teal, red = '#143a37', '#506466', '#087668', '#ad451b'

    def label(x, y, value, size=14, color=ink, align="start", bold=False):
        svg.append(f'<text x="{x}" y="{y}" text-anchor="{align}" fill="{color}" '
                   f'font-family="Arial,sans-serif" font-size="{size}" '
                   f'font-weight="{700 if bold else 400}">{escape(str(value))}</text>')

    def dot(x, y, color):
        svg.append(f'<circle cx="{x}" cy="{y}" r="5.5" fill="{color}"/>')

    def line(x1, y1, x2, y2, stroke='#cfdbd6', weight=1):
        svg.append(f'<path d="M{x1} {y1}L{x2} {y2}" stroke="{stroke}" stroke-width="{weight}"/>')

    label(27, 38, "How well did the model transfer?", 23, bold=True)
    label(27, 67, "Held-out liver fat change in percentage points", 15, gray)
    dot(34, 100, teal)
    label(48, 105, "Observed", color=teal)
    dot(149, 100, red)
    label(163, 105, "Fitted model", color=red)
    scale = lambda v: 218 + float(v) * 211
    for v in (0, 0.5, 1, 1.5):
        x = scale(v)
        line(x, 132, x, 395, '#90a6a1' if v == 0 else '#d3ded8')
        label(x, 418, v, color=gray, align='middle')
    for j, r in enumerate(row for row in results if row['split'] == 'test'):
        y = 163 + 65 * j
        label(27, y - 4, r['study'], 14, bold=True)
        label(27, y + 15, r['arm'] + ' oil', color=gray)
        obs, pred = Fraction(r['observed_pp']), Fraction(r['predicted_pp'])
        line(scale(obs), y, scale(pred), y, '#a9bcb7', 2)
        for v, c, offset in [(obs, teal, -12), (pred, red, 22)]:
            x = scale(v)
            dot(x, y, c)
            label(x, y + offset, f'{float(v):+.2f}', color=c, align='middle', bold=True)
    label(27, 465, "The largest miss was palm oil in LIPOGAIN-2.", 15, bold=True)
    line(608, 25, 608, 470)
    label(638, 38, "Which settings fit?", 23, bold=True)
    label(638, 67, "Training MSE · darker cells indicate lower error", 15, gray)
    label(838, 101, "Unsaturated fat delivery", 14, gray, "middle")
    label(637, 131, "SFA", 13, gray)
    values = {}
    for r in grid:
        ij = tuple(round(Fraction(r[k]) * 50) for k in ('sat_delivery', 'unsat_delivery'))
        values.setdefault(ij, []).append(Fraction(r['train_mse']))
    assert len(values) == 49 and all(len(v) == 2 and v[0] == v[1] for v in values.values())
    best = min(v[0] for v in values.values())
    for i in range(7):
        label(671, 158 + 39*i, f'{i*2}%', 13, gray, 'end')
        label(707 + 48*i, 131, f'{i*2}%', 13, gray, 'middle')
        for j in range(7):
            x, y = 684 + 48*j, 138 + 39*i
            v = values[i, j][0]
            t = float(best/v)**0.8
            rgb = tuple(round(a+(b-a)*t) for a,b in zip((240,244,240),(7,101,92)))
            stroke = red if v == best else "none"
            svg.append(f'<rect x="{x}" y="{y}" width="46" height="37" rx="3" '
                       f'fill="rgb{rgb}" stroke="{stroke}" stroke-width="2"/>')
            label(x+23, y+23, f'{float(v):.2f}', 13, 'white' if t > 0.56 else ink, 'middle', v == best)
    label(638, 439, "Both clearance values yield the same error surface.", 14, gray)
    label(638, 465, "The minimum lies on the grid boundary.", 15, bold=True)
    return '\n'.join(svg + ['</svg>'])


if __name__ == '__main__':
    OUT.mkdir(exist_ok=True, parents=True)
    (ROOT / 'docs/validation.svg').write_text(render(rows('csv'), rows('grid')))
