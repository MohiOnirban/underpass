"""Summarize the motion study's floor traversal using the live skinned rig."""
import csv
import math
import statistics
import sys
from pathlib import Path


def correlation(a, b):
    mean_a, mean_b = statistics.mean(a), statistics.mean(b)
    a = [x - mean_a for x in a]
    b = [x - mean_b for x in b]
    return sum(x*y for x, y in zip(a, b)) / math.sqrt(sum(x*x for x in a) * sum(x*x for x in b))


def summarize(path):
    with Path(path).open() as file:
        rows = list(csv.DictReader(file))
    print(path)
    for phase in ("walk", "run"):
        # Exclude acceleration and the last physics tick scheduled by each input.
        samples = [r for r in rows if r["phase"] == phase][15:-2]
        rows_f = [{k:float(v) for k,v in r.items() if k != "phase"} for r in samples]
        advances = {"hand": [], "foot": []}
        low_ankle_travel = []
        for i, r in enumerate(rows_f):
            for part in advances:
                advances[part].append(sum((r[f"{part}_l_{axis}"]-r[f"{part}_r_{axis}"]) * r[f"face_{axis}"] for axis in ("x","z")))
            if i == 0: continue
            prev = rows_f[i-1]
            for side in ("l","r"):
                k = f"foot_{side}_"
                # The lower ankle is a proxy for the support foot, including heel-to-toe roll.
                other = "r" if side == "l" else "l"
                if max(r[k+"y"]-r[f"foot_{other}_y"],prev[k+"y"]-prev[f"foot_{other}_y"]) >= -0.018: continue
                distance = math.hypot(r[k+"x"]-prev[k+"x"],r[k+"z"]-prev[k+"z"])
                low_ankle_travel.append(distance*60)
        speed = statistics.median(r["speed"] for r in rows_f)
        slip = statistics.median(low_ankle_travel) if low_ankle_travel else float("nan")
        print(f"{phase:4} body={speed:.2f} m/s; arm/leg correlation={correlation(advances['hand'],advances['foot']):+.3f}; lower ankle={slip:.2f} m/s ({len(low_ankle_travel)} support samples)")

if __name__ == "__main__":
    for trace in sys.argv[1:]:
        summarize(trace)
