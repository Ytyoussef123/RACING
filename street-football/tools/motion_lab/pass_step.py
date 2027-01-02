"""Two versions of tests/pass_step_lab.tscn side by side: python3 -I tools/motion_lab/pass_step.py <before.json> <now.json>
For each man, pace and kind: passes in which the ball was moved by nobody, how far (m), when it leaves (ms), and his jolts, slides and floats (means)."""
import collections
import json
import statistics
import sys

MEASURES = ["jolt_foot", "jolt_hips", "jolt_hand", "jolt_head", "slides", "floats", "through", "misses", "forward"]


def main():
    before, now = ({r["name"]: r for r in json.load(open(f))} for f in sys.argv[1:3])
    groups = collections.defaultdict(list)
    for name in before:
        if name in now and before[name]["delay"] >= 0 and now[name]["delay"] >= 0:
            groups[" ".join(name.split("_")[:4])].append((before[name], now[name]))
            groups["all"].append((before[name], now[name]))
    for group, pairs in groups.items():
        print("%s, %d passes" % (group, len(pairs)))
        for i, when in enumerate(["before", "now"]):
            rows = [p[i] for p in pairs]
            alone = sorted(r["off"] for r in rows if r["alone"])
            far = "median %.2f, most %.2f m" % (alone[len(alone) // 2], alone[-1]) if alone else "-"
            late = sorted(r["delay"] / 0.06 for r in rows)
            print("  %-6s moved by nobody %3d (%s); leaves after %.0f ms, slowest tenth %.0f" % (when, len(alone), far, statistics.mean(late), late[int(0.9 * len(late))]))
        print("  " + ", ".join("%s %.2f>%.2f" % (m, statistics.mean(p[0][m] for p in pairs), statistics.mean(p[1][m] for p in pairs)) for m in MEASURES))


main()
