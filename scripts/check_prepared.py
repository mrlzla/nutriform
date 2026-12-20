"""Run each test file in an isolated process and reject incomplete data checks."""
from concurrent.futures import ProcessPoolExecutor
from io import StringIO
from pathlib import Path
import sys
import unittest

SCRIPTS = Path(__file__).resolve().parent


def run_file(filename):
    suite = unittest.defaultTestLoader.discover(str(SCRIPTS), pattern=filename)
    output = StringIO()
    result = unittest.TextTestRunner(stream=output, verbosity=2).run(suite)
    complete = result.wasSuccessful() and not result.skipped and result.testsRun > 0
    return result.testsRun, len(result.skipped), complete, output.getvalue()


def main():
    files = sorted(SCRIPTS.glob("test_*.py"))
    if not files:
        raise SystemExit("No tests discovered")
    failed = []
    tests = skipped = 0
    with ProcessPoolExecutor(max_workers=6) as pool:
        results = {path.name: pool.submit(run_file, path.name) for path in files}
        for name, task in results.items():
            count, missing, ok, output = task.result()
            tests += count
            skipped += missing
            if not ok:
                failed.append(name)
                print(output, file=sys.stderr, flush=True)
            print(f"{name}: {count} tests, {missing} skipped, {'OK' if ok else 'FAILED'}", flush=True)
    print(f"Prepared data: {tests} tests, {skipped} skipped, {len(failed)} incomplete files")
    if failed:
        raise SystemExit("Failed or incomplete: " + ", ".join(failed))


if __name__ == "__main__":
    main()
