"""Build the standalone scorecard from the Lean CLI. No model fitting in Python."""
import csv
import io
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'data/build'


def main():
    command = [ROOT / '.lake/build/bin/nutriform', 'ir', 'validate', 'sugars', 'csv']
    raw = subprocess.check_output(command, text=True)
    records = list(csv.DictReader(io.StringIO(raw)))
    keys = {(r['model'], r['endpoint'], r['arm']) for r in records}
    if len(keys) != 42 or len(records) != 42:
        raise ValueError('Expected seven distinct comparisons for each of six models')
    OUT.mkdir(exist_ok=True, parents=True)
    (OUT / 'sugar-transfer.csv').write_text(raw)
    template = Path(__file__).with_name('transfer.html').read_text()
    (OUT / 'sugar-transfer.html').write_text(
        template.replace('__ROWS__', json.dumps(records, separators=(',', ':'))))


if __name__ == '__main__':
    main()
