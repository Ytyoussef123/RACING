#!/usr/bin/env python3
"""Reads a number of data/config once for each body instead of at every use (hundreds of times a picture for each player).

    python3 tools/speed/numbers_once.py scripts/gameplay/foot_planter.gd ...

In the scripts given, every `_n("plant_height", 0.05)` (and `_r(...)`, the same in radians) that stands in a method becomes
the member `_plant_height`, declared at the end of the script as `var _plant_height: float = _n("plant_height", 0.05)`.
The number and its safety net stay where they were: data/config, and one line in the script. Static functions keep their calls.
Run again after a merge: what is new is added, what is already done stays. New code may be written with `_n(...)` as before.
"""
import re
import sys

MARK = "## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py)."
CALL = re.compile(r'(?<![\w.])_(n|r)\("([a-z][a-z0-9_]*)", (-?[0-9.]+)\)')
LINE = re.compile(r'^var (_\w+): float = _(n|r)\("([a-z][a-z0-9_]*)", (-?[0-9.]+)\)$')


def convert(path):
    lines = open(path, encoding="utf-8").read().split("\n")
    known = {}
    body = []
    for line in lines:
        found = LINE.match(line)
        if found:
            known[(found[2], found[3])] = (found[1], found[4])
        elif line != MARK:
            body.append(line)
    while body and body[-1] == "":
        body.pop()
    taken = set(re.findall(r'(?:var|const|func|for|signal)\s+(\w+)', "\n".join(body)))
    inside = static = False
    count = 0

    def member(match):
        nonlocal count
        kind, key, fallback = match[1], match[2], match[3]
        if (kind, key) not in known:
            name = "_" + key
            if name in taken or any(k != kind and n == key for k, n in known):
                name += "_turn" if kind == "r" else "_number"
            if name in taken:
                raise SystemExit("%s: the name %s is taken" % (path, name))
            known[(kind, key)] = (name, fallback)
        elif float(known[(kind, key)][1]) != float(fallback):
            print("%s: %s has two safety nets (%s, %s)" % (path, key, known[(kind, key)][1], fallback))
        count += 1
        return known[(kind, key)][0]

    for i, line in enumerate(body):
        if re.match(r'(static )?func ', line):
            inside, static = True, line.startswith("static")
        elif line and not line[0].isspace() and not line.startswith("#"):
            inside = line.startswith(")")and inside
        if inside and not static and not line.lstrip().startswith("#"):
            body[i] = CALL.sub(member, line)
    if known:
        body += ["", "", MARK] + ["var %s: float = _%s(\"%s\", %s)" % (known[k][0], k[0], k[1], known[k][1]) for k in sorted(known, key=lambda k: known[k][0])]
    open(path, "w", encoding="utf-8").write("\n".join(body) + "\n")
    print("%s: %d uses, %d numbers" % (path, count, len(known)))


for name in sys.argv[1:]:
    convert(name)
