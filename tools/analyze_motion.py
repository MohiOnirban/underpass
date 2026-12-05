"""Compare runtime rig traces from the fixed 60 Hz traversal study."""
import argparse
import csv
import math
import statistics
from pathlib import Path


def correlation(a, b):
    mean_a, mean_b = statistics.mean(a), statistics.mean(b)
    a = [x - mean_a for x in a]
    b = [x - mean_b for x in b]
    denominator = math.sqrt(sum(x*x for x in a) * sum(x*x for x in b))
    return sum(x*y for x, y in zip(a, b)) / denominator if denominator else 0.0


def measure(samples):
    advances = {"hand": [], "foot": []}
    lower_ankle_speeds = []
    previous = None
    for row in samples:
        for part, offsets in advances.items():
            offsets.append(sum((row[f"{part}_l_{a}"] - row[f"{part}_r_{a}"]) * row[f"face_{a}"] for a in ("x", "z")))
        if previous:
            for side, other in [("l", "r"), ("r", "l")]:
                prefix = f"foot_{side}_"
                # The lower ankle includes the motion of the heel rolling over the sole.
                if any(r[prefix+"y"] >= r[f"foot_{other}_y"] - 0.018 for r in (row, previous)):
                    continue
                distance = math.hypot(*(row[prefix+a] - previous[prefix+a] for a in ("x", "z")))
                lower_ankle_speeds.append(distance * 60)
        previous = row
    body = statistics.median(r["speed"] for r in samples)
    phase = correlation(advances["hand"], advances["foot"])
    support = statistics.median(lower_ankle_speeds) if lower_ankle_speeds else math.inf
    return body, phase, support, len(lower_ankle_speeds)


def summarize(path, check):
    with Path(path).open() as file:
        rows = list(csv.DictReader(file))
    print(path)
    passed = True
    for phase, expected_speed, max_ankle_speed in [("walk", 1.8, 0.22), ("run", 4.6, 0.95)]:
        # Exclude acceleration and the last physics tick scheduled by each input.
        samples = [r for r in rows if r["phase"] == phase][15:-2]
        if not samples:
            print(f"Missing {phase} segment")
            return False
        samples = [{k: float(v) for k, v in r.items() if k != "phase"} for r in samples]
        speed, opposition, ankle, support_count = measure(samples)
        print(f"{phase:4} body={speed:.2f} m/s, arm/leg correlation={opposition:+.3f}, lower ankle={ankle:.2f} m/s ({support_count} support samples)")
        # Reject a frozen or nearly stationary rig as well as same-side swings and obvious slide.
        if check and (abs(speed - expected_speed) > 0.10 or opposition > -0.70 or ankle > max_ankle_speed or support_count < 25):
            print(f"FAIL {phase} motion regression")
            passed = False
    return passed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("traces", nargs="+")
    parser.add_argument("--check", action="store_true", help="enforce the RC2 recorded gait tolerances")
    args = parser.parse_args()
    results = [summarize(path, args.check) for path in args.traces]
    raise SystemExit(0 if all(results) else 1)
