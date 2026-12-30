"""What tests/ball_skin_lab.gd wrote, measured: how often and how deep the ball is inside a body, and the touches of a dribble.

    python3 tools/motion_lab/ball_skin.py <out> [<out> ...] [least=1.0] [list=20] [touches=1]     (<out>: without its ending)

Depth: how far the skin nearest to the middle of the ball goes into it (cm), as drawn. A point of skin at the surface of the ball: 0."""
import csv
import json
import sys

import numpy as np
from scipy.spatial import cKDTree

HEAD = 24


def part_of(bone):
    b = bone.split(":")[-1].replace("mixamorig_", "").replace("mixamorig", "")
    side = "L " if b.startswith("Left") else "R " if b.startswith("Right") else ""
    rest = b.replace("Left", "").replace("Right", "").strip("_")
    for name, keys in (("foot", ("Foot", "Toe", "Ankle")), ("shin", ("Leg", "Knee")), ("thigh", ("UpLeg", "Hip")), ("hand", ("Hand", "Wrist", "Thumb", "Index")),
                       ("arm", ("Arm", "ForeArm", "Elbow", "Shoulder"))):
        if side and any(rest.startswith(k) for k in keys) and not (name == "shin" and rest.startswith("UpLeg")):
            return side + name
    if side:
        return side + rest
    return "head" if b.startswith(("Head", "Neck")) else "hips" if b.startswith("Hips") else "chest"


class Body:
    def __init__(s, d):
        s.v = np.array(d["points"], float); s.n = np.array(d["ways"], float)
        s.j = np.array(d["joints"], int); w = np.array(d["shares"], float); s.w = w / w.sum(1, keepdims=True)
        s.part = np.array([part_of(d["names"][b]) for b in s.j[np.arange(len(s.j)), s.w.argmax(1)]])
        s.h = np.concatenate([s.v, np.ones((len(s.v), 1))], 1)

    def pose(s, m):
        k = np.einsum("vk,vkij->vij", s.w, m[s.j])
        return np.einsum("vij,vj->vi", k, s.h), np.einsum("vij,vj->vi", k[:, :, :3], s.n)


def rows(path):
    raw = np.fromfile(path + ".bin", dtype=np.uint8)
    at, out = 0, []
    while at < len(raw):
        n = int(np.frombuffer(raw[at:at + 4], np.uint32)[0])
        out.append(np.frombuffer(raw[at + 4:at + 4 + n * 4], np.float32)); at += 4 + n * 4
    return out


def measure(path, near=0.45):
    """One record for each man near the ball in each picture: dict(picture, man, clip, holder, touch..., deep {part: cm}, gap)."""
    d = json.load(open(path + ".json")); R = d["radius"]
    bodies = [Body(d["bodies"][k]) for k in d["order"]]
    found = []
    for r in rows(path):
        b = bodies[int(r[2])]; ball = r[10:13].astype(float)
        m = r[HEAD:].reshape(-1, 3, 4).astype(float)
        p, n = b.pose(m)
        away = p - ball; far = np.sqrt((away * away).sum(1)); i = int(far.argmin())
        one = dict(picture=int(r[0]), man=int(r[1]), clip=d["clips"][int(r[3])], holder=r[4] > .5, touch=float(r[5]), lead=float(r[6]), side=float(r[7]), action=float(r[8]), alead=float(r[9]),
                   ball=ball, team=int(r[13]), keeper=r[14] > .5, loose=r[20] > .5, hands=r[21] > .5, sole=float(r[22]), kick=int(r[23]), speed=float(np.hypot(r[18], r[19])), deep={}, gaps={})
        # Inside the skin: the middle of the ball behind the nearest point.
        inside = (-(away[i]) * (n[i] / max(1e-9, np.linalg.norm(n[i])))).sum() < 0 and far[i] < .25
        one["gap"] = (-(far[i]) if inside else far[i]) - R
        one["part"] = b.part[i]
        close = far < R + .1
        for name in np.unique(b.part[close]) if close.any() else []:
            q = b.part == name
            one["deep"][name] = (R - far[q].min()) * 100
        if inside:
            one["deep"][b.part[i]] = (R + far[i]) * 100
        for s in ("L foot", "R foot"):
            q = b.part == s
            one["gaps"][s] = float(far[q].min() - R) * 100 if q.any() else 99.0
        found.append(one)
    return found


def kind(o):
    if o["hands"]:
        return "in the hands"
    if o["clip"]:
        return ("with the ball: " if o["holder"] else "loose ball: " if o["loose"] else "beside the carrier: ") + o["clip"]
    if o["holder"]:
        return "dribble: touching" if o["touch"] >= 0 and o["touch"] <= o["lead"] + .1 else "dribble: sole" if o["sole"] >= 0 else "dribble: between touches"
    return "loose ball: no movement" if o["loose"] else "beside the carrier: no movement"


def table(path):
    with open(path + ".csv") as f:
        r = csv.DictReader(f); return [{k: (v if k == "clip" else float(v)) for k, v in one.items()} for one in r]


def touches(path, found, say=True):
    """Every sudden change of the ball's speed while somebody dribbles: how far his nearest foot is from it then."""
    T = table(path); by = {}
    for o in found:
        if o["holder"]:
            by[o["picture"]] = o
    out = []
    for a, b in zip(T, T[1:]):
        if a["holder"] < 0 or a["holder"] != b["holder"] or b["kick"] != a["kick"]:
            continue
        dv = np.hypot(b["bvx"] - a["bvx"], b["bvz"] - a["bvz"])
        if dv > .35 and int(b["picture"]) in by and not int(b["controlled"]):
            o = by[int(b["picture"])]; q = by.get(int(a["picture"]), o)
            foot = min(min(o["gaps"].values()), min(q["gaps"].values()))
            out.append((int(b["picture"]), dv, foot, o["gap"] * 100, np.hypot(b["vx"], b["vz"])))
    return out


def main():
    given = dict(a.split("=") for a in sys.argv[1:] if "=" in a); paths = [a for a in sys.argv[1:] if "=" not in a]
    least = float(given.get("least", 1.0)); total = {}; pictures = 0; worst = []; men = 0; T = []
    for path in paths:
        found = measure(path); pictures += len(table(path)); men += len(found)
        for o in found:
            for part, cm in o["deep"].items():
                if cm > least:
                    k = (kind(o), part[2:] if part[1] == " " else part); t = total.setdefault(k, []); t.append(cm)
                    worst.append((cm, path.split("/")[-1], o["picture"], o["man"], kind(o), part, round(o["touch"], 3), round(o["action"] - o["alead"], 3)))
        if "touches" in given:
            T += touches(path, found)
    print("%d pictures, %d with a man near" % (pictures, men))
    kinds = {}
    for (k, part), t in total.items():
        kinds.setdefault(k, []).append((part, t))
    print("%-52s %-7s %8s %7s %7s %7s" % ("deeper than %.1f cm" % least, "part", "pictures", "middle", "9 of 10", "worst"))
    for k in sorted(kinds, key=lambda k: -sum(len(t) for _, t in kinds[k])):
        for part, t in sorted(kinds[k], key=lambda x: -len(x[1])):
            print("%-52s %-7s %8d %7.1f %7.1f %7.1f" % (k, part, len(t), np.median(t), np.percentile(t, 90), max(t)))
    everything = [x for t in total.values() for x in t]
    print("ALL %d, over 3 cm %d, over 6 cm %d" % (len(everything), sum(x > 3 for x in everything), sum(x > 6 for x in everything)))
    for w in sorted(worst, reverse=True)[:int(given.get("list", 0))]:
        print("  %5.1f cm  %s picture %d man %d  %s  %s  touch %s  from the contact %s" % w)
    if T:
        gap = np.array([t[2] for t in T])
        print("TOUCHES %d: a foot within 3 cm %.0f %%, 3 to 10 cm %.0f %%, farther %.0f %%, middle %.1f cm, 9 of 10 %.1f" % (len(T), 100 * (gap < 3).mean(), 100 * ((gap >= 3) & (gap < 10)).mean(), 100 * (gap >= 10).mean(), np.median(gap), np.percentile(gap, 90)))


if __name__ == "__main__":
    main()
