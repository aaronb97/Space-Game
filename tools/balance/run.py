"""Run the Swift game model and summarize paired campaigns. Requires macOS Swift and Python 3."""

import argparse
import csv
import io
import json
import os
from pathlib import Path
import statistics
import subprocess
import sys
import tempfile


HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "Space Game 2" / "Other swift files"
MODEL = ["OrbitCatalog.swift", "BrickCatalog.swift", "CargoBay.swift", "GameProgress.swift", "Utility.swift"]


def summarize(rows):
    groups = {}
    for row in rows:
        key = row["profile"], row["boost"], row["brick"]
        groups.setdefault(key, []).append(row)

    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(["profile", "boost", "brick", "campaigns", "gross", "gross_p10", "gross_p90",
                     "loaded", "delivered", "boosts", "purchases", "docks", "idle_visit_pct",
                     "no_fit_offer_pct", "crossing_complete_pct", "median_first_crossing_h"])
    for key, group in groups.items():
        def values(column):
            return [int(row[column]) for row in group]

        def percent(numerator, denominator):
            return round(100 * numerator / denominator, 2) if denominator else ""

        gross = sorted(values("gross"))
        # Nearest-rank percentiles, including for a one-campaign smoke run.
        p10, p90 = (gross[(len(gross) * p - 1) // 100] for p in (10, 90))
        durations = [float(row["first_crossing_h"]) for row in group if row["first_crossing_h"]]
        means = [round(statistics.mean(values(column)), 2)
                 for column in ("loaded", "delivered", "boosts", "purchases", "docks")]
        writer.writerow([*key, len(group), round(statistics.mean(gross), 2), p10, p90, *means,
                         percent(sum(values("idle")), sum(values("visits"))),
                         percent(sum(values("no_fit")), sum(values("offers"))),
                         percent(len(durations), len(group)),
                         round(statistics.median(durations), 2) if durations else ""])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path, default=HERE / "experiment.json")
    parser.add_argument("--override", type=json.loads, metavar="JSON",
                        help='replace config fields for one run, e.g. \'{"days":90,"boostIntervals":[8,12]}\'')
    parser.add_argument("--raw", type=Path, help="also save individual campaign results as CSV")
    parser.add_argument("--check", action="store_true", help="verify the calendar and rolling claim boundaries")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="space-balance-") as build:
        config = args.config
        if args.override is not None:
            settings = json.loads(config.read_text(encoding="utf-8"))
            if not isinstance(args.override, dict) or args.override.keys() - settings.keys():
                parser.error("--override must be a JSON object containing keys from the config")
            settings.update(args.override)
            config = Path(build) / "experiment.json"
            config.write_text(json.dumps(settings), encoding="utf-8")
        binary = Path(build) / "simulate"
        entry = HERE / ("Checks.swift" if args.check else "main.swift")
        subprocess.run(["swiftc", "-O", "-module-cache-path", str(Path(build) / "modules"),
                        *(GAME / name for name in MODEL), HERE / "Campaign.swift", entry,
                        "-o", binary], check=True)
        env = {**os.environ, "TZ": "UTC"}
        if args.check:
            subprocess.run([binary], env=env, check=True)
            return
        run = subprocess.run([binary, config], env=env,
                             stdout=subprocess.PIPE, text=True, check=True)
    if args.raw:
        args.raw.write_text(run.stdout, encoding="utf-8")
    summarize(csv.DictReader(io.StringIO(run.stdout)))


if __name__ == "__main__":
    main()
