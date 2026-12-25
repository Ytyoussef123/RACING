"""Packs tactics.json, the "Tactiques" part of the motion lab page, from the recordings of
tests/tactics_lab.tscn (one or more files, each with some situations).

    python3 tools/motion_lab/pack_tactics.py <out folder with bodies.json> now=<lab.json>,... [old=<lab.json>,...]

now: today's game. old: the same start in the version before; those situations are shown twice.
Adds the bodies and hair that bodies.json does not have, and cuts each action soon after its end."""
import json
import os
import sys

import pack

## Seconds kept after the end of the action.
AFTER_END = 0.9
## Situations that begin with the other side's ball: cut only at this time (s).
THEIR_BALL = {"press_back": 5.0}


def end_of(name, case, fps):
    """A goal, the keeper's ball, or the other side's ball once the action has begun."""
    last = len(case["ball"]) / fps
    if name in THEIR_BALL:
        return min(last, THEIR_BALL[name])
    for time, kind, who, *_ in case["events"]:
        if time > 2 and (kind == "goal" or kind == "take" and who and who not in "ABCD"):
            return min(last, time + AFTER_END)
    return last


def read(paths):
    lab = None
    for path in paths.split(","):
        one = json.load(open(path))
        for name, case in one["cases"].items():
            keep = int(end_of(name, case, one["fps"]) * one["fps"]) + 1
            case["ball"] = case["ball"][:keep]
            for who in case["cast"].values():
                for part in ("at", "turn", "hips", "bones"):
                    who[part] = who[part][:keep]
            for part in ("events", "jobs"):
                case[part] = [e for e in case[part] if e[0] * one["fps"] < keep]
        if lab is None:
            lab = one
        else:
            lab["cases"].update(one["cases"])
            lab["looks"].update(one["looks"])
    temp = paths.split(",")[0] + ".cut"
    json.dump(lab, open(temp, "w"))
    done = pack.moves(temp)
    os.remove(temp)
    return done


def extra_for(out, looks):
    """The bodies, hair and heads these players need and bodies.json does not have."""
    have = json.load(open(os.path.join(out, "bodies.json")))
    extra = {"bodies": {}, "textures": {}}
    for name, body in pack.bodies(looks, pack.ART).items():
        there = have["bodies"].get(name)
        if there:
            body = {"meshes": {k: v for k, v in body["meshes"].items() if k not in there["meshes"]}}
        if body["meshes"]:
            extra["bodies"][name] = body
        head = "head_" + name[-1]
        if head not in have["textures"]:
            extra["textures"][head] = pack.picture(head + ".png", (768, 1408))
    return extra


def main(out, sources):
    now = read(sources["now"])
    old = read(sources["old"]) if "old" in sources else {"cases": {}}
    extra = extra_for(out, now["looks"])
    both = [k for k in now["cases"] if k in old["cases"]]
    page = {"fps": now["fps"], "bones": now["bones"], "looks": now["looks"], "extra": extra,
            "before": {k: old["cases"][k] if k in both else c for k, c in now["cases"].items()},
            "after": {k: now["cases"][k] for k in both}}
    path = os.path.join(out, "tactics.json")
    json.dump(page, open(path, "w"), separators=(",", ":"))
    print("tactics.json: %d kB; twice: %s; extra: %s" % (os.path.getsize(path) // 1024, ", ".join(both),
          {k: list(v["meshes"]) for k, v in extra["bodies"].items()}))


if __name__ == "__main__":
    main(sys.argv[1], dict(a.split("=", 1) for a in sys.argv[2:]))
