"""Finds faults of movement: python3 tools/motion_lab/moves.py <out.json> <dump.json> ... (the dumps of shape.py)
For each situation, the worst moment of:
  joint     a joint beyond what a person can do (LIMITS, degrees over), turns measured from the standing body;
  spine     one level of the back that does more than its share of the bend or of the twist;
  flip      a joint that turns more than 38 degrees in one picture;
  jolt      a part of the body that changes its speed in one picture (m/s);
  slide     a foot that carries him slides (cm over one stand);
  scrape    the toe of the leg that swings scrapes the ground (cm);
  under     a foot goes into the ground (cm);
  air       both feet off the ground (pictures), outside leaps, falls and slides;
  hollow    he stands with nothing under him: hips far from both feet, slow (cm);
  wide      feet far apart, slow (cm);
  through   an arm or a leg inside the body or the other leg (cm);
  ball      the ball leaves with nothing on it (cm between them);
  crossed   the leg that strikes comes from behind the other one (cm);
  unseen    he strikes without a look at the ball in the 0.4 s before (degrees off)."""
import json
import sys
import os

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from joints import Take, records, inv, mul, turn, bend  # noqa: E402

## bone: (parent, {axis: (least, most)}), degrees; x: bends forward +, y: turns to his left +, z: leans to his right + (right side mirrored).
LIMITS = {
    "Spine": ("Hips", {"x": (-15, 32), "y": (-14, 14), "z": (-16, 16)}), "Spine1": ("Spine", {"x": (-15, 32), "y": (-14, 14), "z": (-16, 16)}),
    "Spine2": ("Spine1", {"x": (-15, 32), "y": (-20, 20), "z": (-16, 16)}), "Neck": ("Spine2", {"x": (-35, 40), "y": (-45, 45), "z": (-30, 30)}),
    "Head": ("Neck", {"x": (-35, 40), "y": (-50, 50), "z": (-30, 30)}),
    "LeftHand": ("LeftForeArm", {"swing": (0, 80), "twist": (-100, 100)}), "RightHand": ("RightForeArm", {"swing": (0, 80), "twist": (-100, 100)}),
    "LeftFoot": ("LeftLeg", {"point": (-32, 58), "side": (-35, 35), "twist": (-40, 40)}), "RightFoot": ("RightLeg", {"point": (-32, 58), "side": (-35, 35), "twist": (-40, 40)}),
    "LeftLeg": ("LeftUpLeg", {"hinge back": (-90, 8), "hinge aside": (-14, 14)}), "RightLeg": ("RightUpLeg", {"hinge back": (-90, 8), "hinge aside": (-14, 14)}),
    "LeftForeArm": ("LeftArm", {"hinge back": (-90, 12)}), "RightForeArm": ("RightArm", {"hinge back": (-90, 12)}),
    "LeftToeBase": ("LeftFoot", {"x": (-55, 45)}), "RightToeBase": ("RightFoot", {"x": (-55, 45)}),
    "LeftShoulder": ("Spine2", {"swing": (0, 40)}), "RightShoulder": ("Spine2", {"swing": (0, 40)})}
FREE = ("fall", "dive", "tackle", "celebrate", "slide", "foul", "save", "act_place", "roulette")


def vec(q):
    q = np.where(q[..., 3:] < 0, -q, q)
    n = np.linalg.norm(q[..., :3], axis=-1, keepdims=True)
    return np.degrees(np.where(n > 1e-6, q[..., :3] * 2 * np.arctan2(n, q[..., 3:]) / np.maximum(n, 1e-9), q[..., :3] * 2))


def rest_of(body):
    """Turns of the bones of the standing body, from its bind pose."""
    from flesh import Glb, short
    g = Glb(body)
    skin = g.doc["skins"][0]
    m = np.linalg.inv(g.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))
    from scipy.spatial.transform import Rotation
    names = [short(g.doc["nodes"][i]["name"]) for i in skin["joints"]]
    out = {name: Rotation.from_matrix(m[k][:3, :3] / np.cbrt(np.linalg.det(m[k][:3, :3]))).as_quat() for k, name in enumerate(names)}
    at = {name: m[k][:3, 3] for k, name in enumerate(names)}
    for s in ("Left", "Right"):
        for a, b in (("Leg", "Foot"), ("ForeArm", "Hand")):
            out["way " + s + a] = (at[s + b] - at[s + a]) / np.linalg.norm(at[s + b] - at[s + a])
    return out


def away_of(rest, bone):
    """The way of the shin or of the forearm of the standing body."""
    return rest["way " + bone]


def distance(a, b, c, d):
    """Least distance between the segments ab and cd (each picture)."""
    best = np.full(len(a), 9.)
    for s in np.linspace(0, 1, 7):
        p = a + (b - a) * s
        w = d - c
        t = np.clip(((p - c) * w).sum(1) / np.maximum(1e-9, (w * w).sum(1)), 0, 1)[:, None]
        best = np.minimum(best, np.linalg.norm(p - c - w * t, axis=1))
    return best


def measure(t, case, rest, joint_limits=True):
    out = []
    n = len(t.p)

    def say(what, part, value, at):
        out.append([what, part, round(float(value), 2), int(at)])
    body = {}
    for bone, (up, axes) in LIMITS.items():
        if bone not in t.b or up not in t.b:
            continue
        # The turn of the joint from the standing body, in the body's own axes (X his left, Y up, Z ahead).
        a = mul(t.of(up), inv(np.tile(rest[up], (n, 1))))
        b = mul(t.of(bone), inv(np.tile(rest[bone], (n, 1))))
        v = vec(mul(inv(a), b))
        body[bone] = v
        side = -1 if bone.startswith("Right") else 1
        long = None
        if bone.endswith("Hand"):
            long = turn(np.tile(rest[up], (n, 1)), np.tile([0., 1, 0], (n, 1)))
        got = {"x": v[:, 0], "y": v[:, 1] * side, "z": v[:, 2] * side, "swing": np.linalg.norm(v, axis=1)}
        if long is not None:
            got["twist"] = (v * long).sum(1) * side
            got["swing"] = np.linalg.norm(v - (v * long).sum(1, keepdims=True) * long, axis=1)
        if bone.endswith("Foot"):
            # Where the toes point: out of the plane in which the ankle bends; and the sole that rolls to a side.
            q = mul(inv(a), b)
            toes_way, top = turn(q, np.tile([0., 0, 1], (n, 1))), turn(q, np.tile([1., 0, 0], (n, 1)))
            flat = np.hypot(toes_way[:, 0], toes_way[:, 2])
            got["twist"] = np.degrees(np.where(flat > .55, np.arctan2(toes_way[:, 0], np.where(flat > .55, toes_way[:, 2], 1)), np.arcsin(np.clip(toes_way[:, 0], -1, 1)))) * side
            got["side"] = np.degrees(np.arcsin(np.clip(top[:, 1], -1, 1))) * side
            got["point"] = -np.degrees(np.arcsin(np.clip(toes_way[:, 1], -1, 1)))
        if bone.endswith("Leg") or bone.endswith("ForeArm"):
            down = turn(mul(inv(a), b), np.tile(away_of(rest, bone), (n, 1)))
            straight = away_of(rest, bone)
            got["hinge back"] = np.degrees(np.arcsin(np.clip(down[:, 2], -1, 1)) - np.arcsin(straight[2])) * (1 if bone.endswith("Leg") else -1)
            if bone.endswith("ForeArm"):
                # An arm that is almost straight does not fold to any side: below 20 degrees nobody sees which.
                got["hinge back"] *= np.clip((np.degrees(np.arccos(np.clip((down * straight).sum(-1), -1, 1))) - 15) / 10, 0, 1)
            got["hinge aside"] = np.degrees(np.arcsin(np.clip(down[:, 0], -1, 1)) - np.arcsin(straight[0])) * side
        for axis, (least, most) in axes.items():
            over = np.maximum(got[axis] - most, least - got[axis])
            i = over.argmax()
            if over[i] > 3:
                say("joint", "%s %s" % (bone, axis), over[i], i)
    if all(b in body for b in ("Spine", "Spine1", "Spine2")):
        s = np.stack([body[b] for b in ("Spine", "Spine1", "Spine2")])
        for axis, name in enumerate(("bend", "twist", "lean")):
            total, most = np.abs(s[:, :, axis].sum(0)), np.abs(s[:, :, axis]).max(0)
            extra = most - np.maximum(12, .55 * total)
            i = extra.argmax()
            if extra[i] > 4:
                say("spine", "%s in %s" % (name, ("Spine", "Spine1", "Spine2")[np.abs(s[:, i, axis]).argmax()]), most[i], i)
    hips = t.at("Hips")
    for part in ("Head", "LeftHand", "RightHand", "LeftForeArm", "RightForeArm", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot"):
        a = np.linalg.norm(np.diff(np.diff(t.at(part) - hips, axis=0) * 60, axis=0), axis=1)
        i = a.argmax()
        if a[i] > 11:
            say("jolt", part, a[i], i + 1)
    for bone, up in (("Neck", "Spine2"), ("Head", "Neck"), ("Spine2", "Spine1"), ("Spine1", "Spine"), ("Spine", "Hips")) + tuple((s + b, s + u if u != "Hips" and u != "Spine2" else u) for s in ("Left", "Right") for b, u in (("Shoulder", "Spine2"), ("Arm", "Shoulder"), ("ForeArm", "Arm"), ("Hand", "ForeArm"), ("UpLeg", "Hips"), ("Leg", "UpLeg"), ("Foot", "Leg"), ("ToeBase", "Foot"))):
        if bone in t.b and up in t.b:
            q = mul(inv(t.of(up)), t.of(bone))
            step = np.linalg.norm(vec(mul(inv(q[:-1]), q[1:])), axis=1)
            i = step.argmax()
            if step[i] > 38:
                say("flip", bone, step[i], i + 1)
    toes = {s: t.at(s + "ToeBase") for s in ("Left", "Right")}
    floor = min(np.quantile(x[:, 1], .03) for x in toes.values())
    low = {s: x[:, 1] < floor + .028 for s, x in toes.items()}
    v = np.linalg.norm(np.diff(hips[:, [0, 2]], axis=0, prepend=hips[:1][:, [0, 2]]), axis=1) * 60
    v = np.convolve(np.pad(v, 4, mode="edge"), np.ones(9) / 9, "valid")
    if not any(f in case for f in FREE):
        for s in low:
            on = low[s] & (t.at(s + "Foot")[:, 1] < floor + .2)
            step = np.linalg.norm(np.diff(toes[s][:, [0, 2]], axis=0, prepend=toes[s][:1][:, [0, 2]]), axis=1) * 100
            # A foot that carries him slides (it hardly moves), or the toe of the leg that swings scrapes the ground.
            for what, mine, least in (("slide", on & (step < 5), 5), ("scrape", on & (step >= 5), 35)):
                i, worst = 0, (0, 0)
                while i < n:
                    k = i
                    while k < n and mine[k]:
                        k += 1
                    if k - i >= (5 if what == "slide" else 3):
                        far = step[i + 1:k].sum() if what == "scrape" else np.linalg.norm(toes[s][i + 1:k - 1][:, [0, 2]] - toes[s][i + 2][[0, 2]], axis=1).max() * 100
                        worst = max(worst, (far, i))
                    i = max(k, i + 1)
                if worst[0] > least:
                    say(what, s + " foot", worst[0], worst[1])
        run = best = at = 0
        for i in range(n):
            up = min(toes["Left"][i, 1], toes["Right"][i, 1]) > floor + .045
            run = run + 1 if up else 0
            if run > best:
                best, at = run, i - run + 1
        if best > 12:
            say("air", "both feet", best, at)
        # From the line between his two feet: over a wide step he stands well.
        one, two = [(t.at(s + "Foot") * .5 + toes[s] * .5)[:, [0, 2]] for s in low]
        way = two - one
        part = np.clip(((hips[:, [0, 2]] - one) * way).sum(1) / np.maximum((way * way).sum(1), 1e-6), 0, 1)
        gap = np.linalg.norm(one + way * part[:, None] - hips[:, [0, 2]], axis=1) * 100
        gap = np.where(v < 2.0, gap, 0)
        i = gap.argmax()
        if gap[i] > 25:
            say("hollow", "hips", gap[i], i)
        apart = np.linalg.norm((toes["Left"] - toes["Right"])[:, [0, 2]], axis=1) * 100
        apart = np.where(v < 2.5, apart, 0)
        i = apart.argmax()
        if apart[i] > 95:
            say("wide", "feet", apart[i], i)
    if not any(f in case for f in FREE):
        for s in low:
            under = np.maximum(floor - toes[s][:, 1], floor + .02 - t.at(s + "Foot")[:, 1]) * 100
            i = under.argmax()
            if under[i] > 2:
                say("under", s + " foot", under[i], i)
    for s, o in (("Left", "Right"), ("Right", "Left")):
        for a, b in ((s + "ForeArm", s + "Hand"),):
            tip = t.at(b) + (t.at(b) - t.at(a)) * .45
            for name, c, d, r in (("belly", "Hips", "Spine1", .16), ("chest", "Spine1", "Neck", .165), (s + " thigh", s + "UpLeg", s + "Leg", .105), (o + " thigh", o + "UpLeg", o + "Leg", .105), ("head", "Neck", "HeadTop_End", .12)):
                if c in t.b and d in t.b:
                    into = (r - distance(t.at(b), tip, t.at(c), t.at(d))) * 100
                    i = into.argmax()
                    if into[i] > 3:
                        say("through", "%s hand in %s" % (s, name), into[i], i)
    into = (.105 - distance(t.at("LeftLeg"), t.at("LeftFoot"), t.at("RightLeg"), t.at("RightFoot"))) * 100
    i = into.argmax()
    if into[i] > 2:
        say("through", "shins", into[i], i)
    if len(t.ball):
        ball = t.ball[:, :3]
        speed = np.diff(ball, axis=0) * 60
        kick = np.linalg.norm(np.diff(speed, axis=0), axis=1)
        for i in np.nonzero(kick > 5)[0]:
            i = i + 1
            touch = [s + b for s in ("Left", "Right") for b in ("Foot", "ToeBase", "Leg", "Hand")] + ["Head", "Spine2"]
            away = {b: np.linalg.norm(t.at(b)[max(0, i - 1):i + 2] - ball[i], axis=1).min() for b in touch}
            near = min(away.values())
            with_foot = min(away, key=away.get)
            if with_foot.endswith(("Foot", "ToeBase")) and near < .3 and np.linalg.norm(speed[min(i, len(speed) - 1)]) > 6:
                # The leg that strikes is on its own side of the standing foot, and he has seen the ball before.
                s = with_foot[:5] if with_foot.startswith("Right") else "Left"
                o = "Left" if s == "Right" else "Right"
                across = t.at("LeftUpLeg")[i] - t.at("RightUpLeg")[i]
                across /= np.linalg.norm(across)
                own = ((t.at(s + "Foot")[i] - t.at(o + "Foot")[i]) @ across) * (1 if s == "Left" else -1) * 100
                if own < -12:
                    say("crossed", s + " leg strikes", -own, i)
                a, b = max(0, i - 24), i + 1
                face = turn(mul(t.of("Head")[a:b], inv(np.tile(rest["Head"], (b - a, 1)))), np.tile([0., 0, 1], (b - a, 1)))
                to = ball[a:b] - t.at("Head")[a:b]
                off = np.degrees(np.arccos(np.clip((face * to).sum(1) / np.linalg.norm(to, axis=1), -1, 1))).min()
                if off > 55:
                    say("unseen", "ball never looked at", off, i)
            if near < 1.2 and near > .3:
                say("ball", "leaves %.0f m/s" % np.linalg.norm(speed[min(i, len(speed) - 1)]), near * 100 - 11, i)
    return out


def main():
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "players"))
    found = {}
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/art/players/bodies")
    for path in sys.argv[2:]:
        rest = rest_of(os.path.join(here, os.path.basename(path).split(".")[0] + ".glb"))
        for case, record in records(json.load(open(path))).items():
            found[case] = measure(Take(record), case, rest)
    json.dump(found, open(sys.argv[1], "w"))
    kinds = {}
    for case, rows in found.items():
        for what, part, value, at in rows:
            kinds.setdefault(what, {}).setdefault(part, []).append((value, case, at))
    for what, parts in kinds.items():
        print("==", what)
        for part, r in sorted(parts.items(), key=lambda x: -max(x[1])[0])[:16]:
            r.sort(reverse=True)
            print("%-26s %3d  " % (part, len(r)), "  ".join("%.0f %s@%d" % x for x in r[:5]))


if __name__ == "__main__":
    main()
