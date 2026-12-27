"""Finds what does not look human in the movements: python3 tools/motion_lab/joints.py <dump.json>[ <after.json>] [case,...]
The dump comes from tests/move_film.tscn -- dump=... (every bone, 60 times a second). For each situation:
  jolt   largest sudden change of speed of a part of the body in one picture (m/s, seen from the hips), and when;
  snap   largest sudden change of how fast a joint turns (degrees/s in one picture);
  range  joints outside what a person can do (degrees beyond, how many pictures);
  slide  how fast a foot on the ground slides (m/s, mean of the pictures on the ground, worst);
  head   how fast the head turns in the world (degrees/s, worst).
With two files: before -> after. The dumps of kick_film, cross_film and volley_film are read too (picture 80: the contact)."""
import json
import sys

import numpy as np

DT = 1 / 60
## Flat at rest: turns are measured from the resting body, first bone in its parent. (flexion, sideways, twist) limits, degrees.
HANDS, FEET = ("LeftHand", "RightHand"), ("LeftFoot", "RightFoot")


def inv(q):
    return q * np.array([-1, -1, -1, 1.])


def mul(a, b):
    x1, y1, z1, w1 = np.moveaxis(a, -1, 0)
    x2, y2, z2, w2 = np.moveaxis(b, -1, 0)
    return np.stack([w1 * x2 + x1 * w2 + y1 * z2 - z1 * y2, w1 * y2 - x1 * z2 + y1 * w2 + z1 * x2,
                     w1 * z2 + x1 * y2 - y1 * x2 + z1 * w2, w1 * w2 - x1 * x2 - y1 * y2 - z1 * z2], -1)


def turn(q, v):
    return mul(mul(q, np.concatenate([v, np.zeros(v.shape[:-1] + (1,))], -1)), inv(q))[..., :3]


def angle(q):
    return np.degrees(2 * np.arctan2(np.linalg.norm(q[..., :3], axis=-1), np.abs(q[..., 3])))


class Take:
    def __init__(self, record):
        self.b = {n: k for k, n in enumerate(record["bones"])}
        f = np.array(record["frames"]).reshape(len(record["frames"]), -1, 7)
        self.p, self.q = f[:, :, :3], f[:, :, 3:]
        self.action = record["action"]
        self.events = record["events"]
        self.ball = np.array(record["ball"])
        self.speed = np.array(record["speed"])

    def at(self, bone):
        return self.p[:, self.b[bone]]

    def of(self, bone):
        return self.q[:, self.b[bone]]


def records(data):
    """tests/kick_film, cross_film and volley_film write rows (a case, a frame, his joints): the same as move_film from them."""
    if isinstance(data, dict):
        return data
    out = {}
    for r in data:
        bones = [k for k in r if isinstance(r[k], list) and len(r[k]) == 7]
        rec = out.setdefault(r["case"], {"bones": bones, "frames": [], "action": [], "events": [], "ball": [], "speed": []})
        rec["frames"].append([v for b in bones for v in r[b]])
        rec["ball"].append(r["ball"])
        rec["speed"].append(0)
        rec["action"].append("")
    return out


def bend(t, a, b, c):
    """Angle at b between a and c (180: straight)."""
    u, v = t.at(a) - t.at(b), t.at(c) - t.at(b)
    return np.degrees(np.arccos(np.clip((u * v).sum(1) / np.linalg.norm(u, axis=1) / np.linalg.norm(v, axis=1), -1, 1)))


def measure(t):
    out = {}
    hips = t.at("Hips")
    parts = ["Head", "LeftHand", "RightHand", "LeftForeArm", "RightForeArm", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase", "Spine2"]
    rows = []
    for part in parts:
        v = np.diff(t.at(part) - hips, axis=0) / DT
        a = np.linalg.norm(np.diff(v, axis=0), axis=1)
        k = a.argmax()
        rows.append((a[k], part, k + 1))
    rows.sort(reverse=True)
    out["jolt"] = rows
    v = np.diff(hips, axis=0) / DT
    a = np.linalg.norm(np.diff(v, axis=0), axis=1)
    out["hips"] = (a.max(), int(a.argmax()) + 1)
    pairs = [("Spine2", "Hips"), ("Head", "Spine2"), ("LeftArm", "Spine2"), ("RightArm", "Spine2"), ("LeftForeArm", "LeftArm"), ("RightForeArm", "RightArm"), ("LeftHand", "LeftForeArm"), ("RightHand", "RightForeArm"),
             ("LeftUpLeg", "Hips"), ("RightUpLeg", "Hips"), ("LeftLeg", "LeftUpLeg"), ("RightLeg", "RightUpLeg"), ("LeftFoot", "LeftLeg"), ("RightFoot", "RightLeg")]
    rows = []
    for bone, up in pairs:
        q = mul(inv(t.of(up)), t.of(bone))
        w = mul(q[1:], inv(q[:-1]))
        w = np.where(w[:, 3:] < 0, -w, w)
        r = 2 * w[:, :3] / DT
        a = np.degrees(np.linalg.norm(np.diff(r, axis=0), axis=1))
        k = a.argmax()
        rows.append((a[k], bone, k + 1))
    rows.sort(reverse=True)
    out["snap"] = rows
    bad = []
    for side in ("Left", "Right"):
        knee = 180 - bend(t, side + "UpLeg", side + "Leg", side + "Foot")
        foot = bend(t, side + "Leg", side + "Foot", side + "ToeBase")          # about 115 at rest
        elbow = 180 - bend(t, side + "Arm", side + "ForeArm", side + "Hand")
        thigh = t.at(side + "Leg") - t.at(side + "UpLeg")
        trunk = t.at("Spine1" if "Spine1" in t.b else "Spine2") - t.at("Hips")
        fold = np.degrees(np.arccos(np.clip(-(thigh * trunk).sum(1) / np.linalg.norm(thigh, axis=1) / np.linalg.norm(trunk, axis=1), -1, 1)))
        for name, over in (("knee", knee - 145), ("ankle bent up", 72 - foot), ("ankle stretched", foot - 172), ("elbow", elbow - 145), ("hip", fold - 125)):
            if (over > 0).any():
                bad.append((over.max(), side + " " + name, int((over > 0).sum()), int(over.argmax())))
    bad.sort(reverse=True)
    out["range"] = bad
    slide, count = [], 0
    for side in ("Left", "Right"):
        toe, heel = t.at(side + "ToeBase"), t.at(side + "Foot")
        rest = np.quantile(toe[:, 1], .03)
        down = toe[:, 1] < rest + .02
        v = np.linalg.norm(np.diff(toe[:, [0, 2]], axis=0), axis=1) / DT
        ok = down[1:] & down[:-1]
        ok[:-1] &= down[2:]
        slide.extend(v[ok])
    out["slide"] = (np.mean(slide) if slide else 0, max(slide, default=0))
    q = t.of("Head")
    w = angle(mul(q[1:], inv(q[:-1]))) / DT
    out["head"] = (w.max(), int(w.argmax()))
    return out


def line(m):
    s = "jolt " + ", ".join("%s %.1f@%d" % (n, v, k) for v, n, k in m["jolt"][:4])
    s += " | hips %.1f@%d" % m["hips"]
    s += " | snap " + ", ".join("%s %.0f@%d" % (n, v, k) for v, n, k in m["snap"][:4])
    s += " | slide %.2f/%.1f" % m["slide"] + " | head %.0f@%d" % m["head"]
    if m["range"]:
        s += " | BEYOND " + ", ".join("%s +%.0f (%d)@%d" % (n, v, c, k) for v, n, c, k in m["range"][:4])
    return s


def total(m):
    return [m["jolt"][0][0], np.mean([r[0] for r in m["jolt"]]), m["snap"][0][0], np.mean([r[0] for r in m["snap"]]), m["slide"][0], sum(r[0] for r in m["range"])]


def main():
    files = [a for a in sys.argv[1:] if a.endswith(".json")]
    wanted = [a for a in sys.argv[1:] if not a.endswith(".json")]
    takes = [records(json.load(open(f))) for f in files]
    sums = [[] for _ in files]
    for case in takes[0]:
        if wanted and case not in wanted[0].split(","):
            continue
        for i, take in enumerate(takes):
            if case not in take:
                continue
            t = Take(take[case])
            m = measure(t)
            sums[i].append(total(m))
            print("%-16s %s" % (case if i == 0 else "   ->", line(m)))
    for f, s in zip(files, sums):
        print("ALL %-28s jolt worst %.1f mean %.1f | snap worst %.0f mean %.0f | slide %.2f | beyond %.0f" % ((f.split("/")[-1],) + tuple(np.mean(s, 0))))


if __name__ == "__main__":
    main()
