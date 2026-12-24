"""Packs series.json, the "Séries" part of the motion lab page, from a recording of
tests/series_lab.tscn.

    python3 tools/motion_lab/pack_series.py <out folder with bodies.json> now=<lab.json> [old=<lab.json>]

now: today's game. old: the same series in the version before, shown as "Avant". Adds the bodies, hair and heads that bodies.json does not have."""
import json
import os
import sys

import pack
import pack_tactics


def main(out, sources):
    lab = pack.moves(sources["now"])
    old = pack.moves(sources["old"])["cases"] if "old" in sources else {}
    page = {"fps": lab["fps"], "bones": lab["bones"], "looks": lab["looks"],
            "extra": pack_tactics.extra_for(out, lab["looks"]),
            "before": {k: old.get(k, c) for k, c in lab["cases"].items()},
            "after": {k: c for k, c in lab["cases"].items() if k in old}}
    path = os.path.join(out, "series.json")
    json.dump(page, open(path, "w"), separators=(",", ":"))
    print("series.json: %d kB; extra: %s" % (os.path.getsize(path) // 1024, list(page["extra"]["bodies"])))


if __name__ == "__main__":
    main(sys.argv[1], dict(a.split("=", 1) for a in sys.argv[2:]))
