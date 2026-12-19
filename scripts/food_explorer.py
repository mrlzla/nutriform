"""Pack Lean's serving calculations into an offline comparison viewer."""
import base64
import gzip
import html
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data/build"


def main():
    data = subprocess.check_output([ROOT / ".lake/build/bin/nutriform", "food", "export"], cwd=ROOT)
    packed = base64.b64encode(gzip.compress(data, compresslevel=6, mtime=0)).decode()
    license_text = (ROOT / 'data/foods/AU-NOTICE.md').read_text().split('## Limitation of Data Statement')[1]
    page = Path(__file__).with_name('food.html').read_text()
    OUT.mkdir(exist_ok=True, parents=True)
    (OUT / 'food-explorer.html').write_text(page.replace(
        '__LIMITATION__', html.escape(license_text.strip())).replace('__PAYLOAD__', packed))


if __name__ == '__main__':
    main()
