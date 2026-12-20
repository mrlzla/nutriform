#!/usr/bin/env python3
"""Build a local panel of matched meal and comparison windows from public CGM records."""
import bisect
import csv
import hashlib
import io
import math
import re
import shutil
import subprocess
import tempfile
import zipfile
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from collections.abc import Callable
from dataclasses import dataclass
from datetime import datetime, timedelta
from pathlib import Path
from statistics import median

ROOT = Path(__file__).resolve().parents[1] / "data/build/sensor-panel"
SOURCE = ROOT / "source"
S3 = "https://physionet-open.s3.amazonaws.com"
BUT = f"{S3}/but-cgm/1.0.0"
CGMACROS = f"{S3}/cgmacros/1.0.0/CGMacros_dateshifted365.zip"
CGMACROS_SHA = "05c8b0e6f1a2757050aced55ce4bf6ab2ac9b30f2fd8ca193056812d9c621d4d"
HEADER = ("study", "person", "pre", "trend", "carbs", "activity", "sleep", "insulin", "contrast")
ORIGIN = datetime(2000, 1, 1)
DAY = 1440


def read_registry(path=ROOT.parents[1] / "curated/studies/sensor-studies.tsv"):
    with path.open(encoding="utf-8",newline="") as src:
        reader = csv.DictReader(src,delimiter="\t")
        if reader.fieldnames != ["study","reader"]:
            raise ValueError("Unexpected sensor study registry columns")
        pairs = [(r["reader"],r["study"]) for r in reader]
    names = dict(pairs)
    if (not pairs or len(pairs) != len(names) or len(set(names.values())) != len(pairs)
            or not all(k and v and "," not in v and v != "deployment" for k,v in pairs)):
        raise ValueError("Invalid sensor study identifiers")
    return names


STUDIES = read_registry()


def fetch(url, dest, sha=None):
    if not dest.is_file() or dest.stat().st_size == 0:
        dest.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=dest.parent, delete=False) as temp:
            path = Path(temp.name)
        try:
            subprocess.run(
                ["curl", "-fsSL", "--connect-timeout", "10", "--retry", "2",
                 "--retry-max-time", "180", "--max-time", "150", "-o", str(path), url],
                check=True,
            )
            if sha is not None:
                verify(path, sha)
            path.replace(dest)
        finally:
            path.unlink(missing_ok=True)
    elif sha is not None:
        verify(dest, sha)
    return dest


def verify(path, expected):
    with path.open("rb") as f:
        actual = hashlib.file_digest(f, "sha256").hexdigest()
    if actual != expected:
        raise ValueError(f"Checksum mismatch: {path.name}")


def number(value):
    if value is None or value == "":
        return None
    try:
        n = float(str(value).replace(",", "."))
    except ValueError:
        return None
    return n if math.isfinite(n) else None


def minute(value):
    if isinstance(value, datetime):
        t = value
    else:
        try:
            t = datetime.fromisoformat(value)
        except ValueError:
            t = datetime.strptime(value, "%m/%d/%Y %H:%M")
    return (t - ORIGIN).total_seconds() / 60


def dict_rows(path, delimiter=";"):
    with path.open(encoding="utf-8-sig", newline="") as f:
        yield from csv.DictReader(f, delimiter=delimiter)


@dataclass
class Session:
    study: str
    person: str
    glucose: dict
    meals: dict
    interval: int
    activity: Callable[[float], float | None] | None = None
    sleep: Callable[[float], float | None] | None = None
    insulin: Callable[[float], float | None] | None = None


def add_glucose(glucose, t, value, scale=1):
    g = number(value)
    if g is not None and 35 <= g * scale <= 500:
        glucose[t] = g * scale


def cgmacros():
    archive = fetch(CGMACROS, SOURCE / "cgmacros.zip", CGMACROS_SHA)
    with zipfile.ZipFile(archive) as z:
        names = sorted(n for n in z.namelist() if re.search(r"/CGMacros-\d+\.csv$", n))
        if len(names) != 45:
            raise ValueError("Unexpected CGMacros roster")
        for name in names:
            glucose, meals, met = {}, {}, {}
            with z.open(name) as binary, io.TextIOWrapper(binary, encoding="utf-8-sig") as f:
                for row in csv.DictReader(f):
                    t = minute(row["Timestamp"])
                    add_glucose(glucose, t, row["Dexcom GL"])
                    if (value := number(row.get("METs"))) is not None and value > 0:
                        met[t] = value
                    if row["Meal Type"].strip():
                        meals[t] = number(row["Carbs"])

            def activity(t, met=met):
                values = [met.get(t - i) for i in range(1, 61)]
                observed = [v for v in values if v is not None]
                if len(observed) >= 54:
                    return float(sum(v >= 30 for v in observed) >= 10)
                return None

            yield Session(STUDIES["cgmacros"], Path(name).stem.split("-")[-1], glucose, meals, 5, activity)


def brno():
    manifest = fetch(f"{BUT}/SHA256SUMS.txt", SOURCE / "but-sha.txt")
    wanted = re.compile(r"(\d{6})/\d{6}_(CGM|meals|activities|sleep)\.csv")
    hashes = {}
    for line in manifest.read_text().splitlines():
        sha, name = line.split(maxsplit=1)
        if wanted.fullmatch(name):
            hashes[name] = sha
    if len(hashes) != 253:
        raise ValueError("Unexpected BUT CGM file roster")

    def get(name):
        return fetch(f"{BUT}/{name}", SOURCE / "but" / name, hashes[name])

    with ThreadPoolExecutor(max_workers=12) as pool:
        list(pool.map(get, sorted(hashes)))

    def read(recording, kind):
        name = f"{recording}/{recording}_{kind}.csv"
        return dict_rows(SOURCE / "but" / name) if name in hashes else iter(())

    for recording in sorted({name.split("/")[0] for name in hashes}):
        glucose, meals, sleep = {}, {}, {}
        activities = []
        for row in read(recording, "CGM"):
            add_glucose(glucose, minute(row["Timestamp"]), row["Glycemia"], 18.0182)
        for row in read(recording, "meals"):
            meals[minute(row["Time"])] = number(row["Carbs"])
        for row in read(recording, "activities"):
            if not row["Date"] or not row["Duration"]:
                continue
            start = minute(row["Date"])
            hours, minutes, seconds = map(float, row["Duration"].split(":"))
            activities.append((start, start + hours * 60 + minutes + seconds / 60))
        for row in read(recording, "sleep"):
            duration = number(row["Duration_Minutes"])
            if duration is not None and 0 < duration <= 16 * 60 and row["Sleep_End"]:
                wake = minute(f'{row["Date"]} {row["Sleep_End"]}')
                sleep[int(wake // DAY)] = (wake, duration / 60)

        def activity(t, activities=activities, recording=recording):
            if f"{recording}/{recording}_activities.csv" not in hashes:
                return None
            intervals = sorted((max(lo, t - 60), min(hi, t)) for lo, hi in activities
                               if lo < t and hi > t - 60)
            duration, end = 0, t - 60
            for lo, hi in intervals:
                duration += max(0, hi - max(lo, end))
                end = max(end, hi)
            return float(duration >= 10)

        def prior_sleep(t, sleep=sleep):
            return latest_sleep(t, sleep)

        yield Session(STUDIES["brno"], recording[:3], glucose, meals, 5, activity, prior_sleep)


def latest_sleep(t, nights):
    night = nights.get(int(t // DAY))
    return night[1] if night is not None and night[0] <= t else None


def hupa():
    url = "https://data.mendeley.com/public-api/zip/3hbcscwz44/download/1"
    with zipfile.ZipFile(fetch(url, SOURCE / "hupa.zip")) as z:
        names = sorted(n for n in z.namelist() if re.search(r"/Preprocessed/HUPA\d+P\.csv$", n))
        if len(names) != 25:
            raise ValueError("Unexpected HUPA-UCM roster")
        all_names = z.namelist()
        for name in names:
            person = Path(name).stem
            glucose, carbs, bolus, steps, sleep = {}, {}, {}, {}, {}
            with z.open(name) as binary, io.TextIOWrapper(binary, encoding="utf-8-sig") as f:
                for r in csv.DictReader(f, delimiter=";"):
                    t = minute(r["time"])
                    add_glucose(glucose, t, r["glucose"])
                    if (c := number(r["carb_input"])) is not None and c > 0:
                        carbs[t] = c * 10
                    if (b := number(r["bolus_volume_delivered"])) is not None and b > 0:
                        bolus[t] = b

            for member in all_names:
                if f"/Raw_Data/{person}/fitbit/" not in member:
                    continue
                step_day = re.search(r"_steps_(\d{4}-\d{2}-\d{2})\.csv$", member)
                is_sleep = member.endswith("_night_summary.csv")
                if not step_day and not is_sleep:
                    continue
                with z.open(member) as binary, io.TextIOWrapper(binary, encoding="utf-8-sig") as f:
                    for r in csv.DictReader(f):
                        if step_day and (n := number(r["value"])) is not None:
                            steps[minute(f'{step_day[1]} {r["dateTime"]}')] = n
                        if is_sleep and (n := number(r["Minutes Asleep"])) is not None and 0 < n <= 960:
                            wake = minute(r["End Time"])
                            day = int(wake // DAY)
                            if day not in sleep or n / 60 > sleep[day][1]:
                                sleep[day] = (wake, n / 60)

            def activity(t, steps=steps):
                values = [steps.get(t - i) for i in range(1, 61)]
                available = [v for v in values if v is not None]
                if len(available) >= 54:
                    return float(sum(v >= 100 for v in available) >= 10)
                return None

            yield Session(STUDIES["hupa"], person[4:-1], glucose, carbs, 5, activity,
                          lambda t, sleep=sleep: latest_sleep(t, sleep), bolus_window(bolus))


def bolus_window(bolus):
    times = sorted(bolus)

    def prior(t):
        first = bisect.bisect_left(times, t - 60)
        last = bisect.bisect_right(times, t)
        return sum((bolus[v] for v in times[first:last]), 0.0)

    return prior


def arizona():
    url = "https://data.mendeley.com/public-api/zip/gk9m674wcx/download/1"
    source = fetch(url, SOURCE / "azt.zip")
    inner = SOURCE / "azt-inner.zip"
    if not inner.is_file():
        with zipfile.ZipFile(source) as wrapper:
            [name] = [n for n in wrapper.namelist() if n.endswith("/AZT1D 2025.zip")]
            with wrapper.open(name) as input_file, tempfile.NamedTemporaryFile(
                dir=SOURCE, delete=False
            ) as output:
                tmp = Path(output.name)
                try:
                    shutil.copyfileobj(input_file, output)
                    output.close()
                    tmp.replace(inner)
                finally:
                    tmp.unlink(missing_ok=True)
    pattern = re.compile(r"AZT1D 2025/CGM Records/Subject (\d+)/Subject \1\.csv")
    with zipfile.ZipFile(inner) as z:
        names = sorted(n for n in z.namelist() if pattern.fullmatch(n))
        if len(names) != 25:
            raise ValueError("Unexpected AZT1D roster")
        for name in names:
            glucose, carbs, bolus = {}, {}, {}
            with z.open(name) as binary, io.TextIOWrapper(binary, encoding="utf-8-sig") as f:
                reader = csv.DictReader(f)
                # The remaining export combines CGM and BGM under a single header.
                if "CGM" not in reader.fieldnames:
                    continue
                for r in reader:
                    t = minute(r["EventDateTime"])
                    add_glucose(glucose, t, r["CGM"])
                    if (c := number(r["CarbSize"])) is not None and c > 0:
                        carbs[t] = carbs.get(t, 0) + c
                    if (b := number(r["TotalBolusInsulinDelivered"])) is not None and b > 0:
                        bolus[t] = bolus.get(t, 0) + b
            yield Session(STUDIES["arizona"], pattern.fullmatch(name)[1], glucose, carbs, 5,
                          insulin=bolus_window(bolus))


class Windows:
    def __init__(self, glucose, interval):
        self.times = sorted(glucose)
        self.glucose = glucose
        self.interval = interval

    def mean(self, t, lo, hi):
        start = bisect.bisect_left(self.times, t + lo)
        end = bisect.bisect_left(self.times, t + hi)
        points = self.times[start:end]
        if len(points) < math.ceil((hi - lo) / self.interval * 0.75):
            return None
        edges = [t + lo, *points, t + hi]
        if any(b - a > 2 * self.interval for a, b in zip(edges, edges[1:])):
            return None
        values = [self.glucose[x] for x in points]
        if len(values) <= math.ceil((hi - lo) / self.interval):
            return sum(values) / len(values)
        # Some minute-grid exports repeat sensor values between readings.
        # Balanced bins give each part of the window equal weight.
        bins = defaultdict(list)
        for x, v in zip(points, values):
            bins[(x - t - lo) // self.interval].append(v)
        return sum(median(v) for v in bins.values()) / len(bins)

    def prior(self, t):
        recent = self.mean(t, -30, 0)
        earlier = self.mean(t, -60, -30)
        if recent is not None and earlier is not None:
            return recent, recent - earlier
        return None


def delta(feature, a, b):
    if feature is not None:
        x, y = feature(a), feature(b)
        if x is not None and y is not None:
            return x - y
    return None


def matched(session):
    window = Windows(session.glucose, session.interval)
    meals = sorted(session.meals)
    if not window.times:
        return
    logged_days = sorted({int(t // DAY) for t in meals})
    used = []
    for t in meals:
        if bisect.bisect_left(meals, t + 120) - bisect.bisect_left(meals, t - 120) != 1:
            continue
        pre, post = window.prior(t), window.mean(t, 0, 120)
        if pre is None or post is None:
            continue
        candidates = []
        for day in logged_days:
            c = day * DAY + t % DAY
            if c == t or abs(c - t) > 7 * DAY or any(abs(c - prior) < 180 for prior in used):
                continue
            if bisect.bisect_left(meals, c - 120) != bisect.bisect_left(meals, c + 120):
                continue
            comparison = window.prior(c)
            if comparison is None:
                continue
            level, trend = (a - b for a, b in zip(pre, comparison))
            if abs(level) <= 25 and abs(trend) <= 15:
                candidates.append((abs(level) / 25 + abs(trend) / 15, abs(c - t), c,
                                   comparison, level, trend))
        for _, _, c, comparison, level, trend in sorted(candidates):
            after = window.mean(c, 0, 120)
            if after is None:
                continue
            used.append(c)
            yield (session.study, session.person, level, trend, session.meals[t],
                   delta(session.activity, t, c), delta(session.sleep, t, c),
                   delta(session.insulin, t, c), post - pre[0] - after + comparison[0])
            break


def registered_sources():
    # Keep extraction order stable even if the reporting order changes.
    readers = (cgmacros, brno, hupa, arizona)
    if {r.__name__ for r in readers} != set(STUDIES):
        raise ValueError("Sensor registry does not match available readers")
    return readers


def main():
    ROOT.mkdir(parents=True, exist_ok=True)
    sources = registered_sources()
    totals = defaultdict(int)
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", newline="", dir=ROOT,
                                     delete=False) as output:
        path = Path(output.name)
        try:
            writer = csv.writer(output, delimiter="\t", lineterminator="\n")
            writer.writerow(HEADER)
            for source in sources:
                for session in source():
                    for row in matched(session):
                        writer.writerow([f"{v:.6f}" if isinstance(v, float) else
                                         "NA" if v is None else v for v in row])
                        totals[session.study] += 1
            if len(totals) != len(sources) or min(totals.values()) < 20:
                raise ValueError("Insufficient independent study coverage")
            output.close()
            path.replace(ROOT / "panel.tsv")
        finally:
            path.unlink(missing_ok=True)
    print("  ".join(f"{study}: {count} matched pairs" for study, count in sorted(totals.items())))


if __name__ == "__main__":
    main()
