"""Measure guarded lateral motion recorded by the physical-input strafe study."""

import argparse
import csv
import math
from pathlib import Path
from statistics import median, quantiles


def study(rows, clip):
    steady = [row for row in rows if row["clip"] == clip and row["speed"] >= 1.5]
    spread = [row["spread"] for row in steady]
    knee = min(row[f"knee_{side}_y"] - row["floor"] for row in steady for side in ("l", "r"))
    travel = []
    for earlier, later in zip(steady, steady[1:]):
        if earlier["tick"] + 1 != later["tick"]:
            continue
        for side, offset in [("l", 0.0), ("r", 0.5)]:
            if not all(0.10 < (row["phase"] + offset) % 1 < 0.46 for row in (earlier, later)):
                continue
            delta = [later[f"ball_{side}_{axis}"] - earlier[f"ball_{side}_{axis}"] for axis in ("x", "z")]
            travel.append(math.hypot(*delta) * 60)
    print(f"{clip}  ticks={len(steady)}  ankle spread={min(spread):.3f}–{max(spread):.3f} m"
          f"  crossover={sum(value < 0.0 for value in spread)}"
          f"  lowest knee={knee:.3f} m  stance ball speed median={median(travel):.3f} m/s"
          f"  p90={quantiles(travel, n=10)[-1]:.3f} m/s (n={len(travel)})")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("traces", nargs="+", type=Path)
    for file in parser.parse_args().traces:
        with file.open() as source:
            rows = [{key: value if key in ("segment", "clip") else float(value)
                     for key, value in row.items()} for row in csv.DictReader(source)]
        print(file)
        for clip in ("guard_side_l", "guard_side_r"):
            if "minimum_sole" in rows[0]:
                soles = [row["minimum_sole"] for row in rows if row["clip"] == clip]
                below = sum(value < -0.025 for value in soles)
                print(f"{clip}  ticks={len(soles)}  minimum sole clearance={min(soles):.3f} m"
                      f"  median={median(soles):.3f} m  ticks below -25 mm={below}")
            else:
                study(rows, clip)


if __name__ == "__main__":
    main()
