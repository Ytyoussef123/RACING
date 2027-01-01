"""Puts the lists of tests/sweep.tscn together: python3 -I tools/motion_lab/sweep.py <part.json>... [before=<part.json>,...] [worst=8] [kind=slides]
For each kind of fault: in how many of the situations it comes (and before, when asked), in which movements, and the worst."""
import collections
import json
import sys

UNITS = {"jolt_foot": "m/s", "jolt_hand": "m/s", "jolt_head": "m/s", "jolt_hips": "m/s", "slides": "m", "sinks": "m", "folds": "deg", "forward": "deg", "through": "m", "floats": "s", "falls": "m", "misses": "m"}


def read(files):
    played, faults, limits = 0, [], {}
    for name in files:
        part = json.load(open(name))
        played += part["played"]
        faults += part["faults"]
        limits = part["limits"]
    return played, faults, limits


def main():
    files = [a for a in sys.argv[1:] if "=" not in a]
    options = dict(a.split("=", 1) for a in sys.argv[1:] if "=" in a)
    played, faults, limits = read(files)
    before = read(options["before"].split(",")) if "before" in options else None
    most = int(options.get("worst", 4))
    print("%d situations played, %d without any fault" % (played, played - len({(f["case"], f["man"], f["foot"]) for f in faults})))
    if before:
        print("before: %d played, %d without any fault" % (before[0], before[0] - len({(f["case"], f["man"], f["foot"]) for f in before[1]})))
    for kind in limits:
        if options.get("kind", kind) != kind:
            continue
        own = sorted((f for f in faults if f["kind"] == kind), key=lambda f: -f["much"] if kind != "through" else f["much"])
        was = " (before: %.1f %%)" % (100 * sum(f["kind"] == kind for f in before[1]) / before[0]) if before else ""
        print("\n%-10s limit %g %s: %.1f %% of the situations%s" % (kind, limits[kind], UNITS[kind], 100 * len(own) / max(1, played), was))
        moves = collections.Counter(f["move"] for f in own)
        if own:
            print("   in " + ", ".join("%s x%d" % m for m in moves.most_common(8)))
        for f in own[:most]:
            print("   %8.3f  %-28s %s %-5s picture %d, %s" % (f["much"], f["case"], f["man"], f["foot"], f["at"], f["move"]))


if __name__ == "__main__":
    main()
