"""Where a hand lies on each body, for the men who hold each other after a goal (data/config/places.json, read by TogetherHands).

    python3 tools/players/body_places.py            (from street-football/, every body of assets/art/players/bodies)

Each place is found on the skin of the standing body: a line comes from outside (from behind for the back, from above for
the shoulder), and stops where it meets the skin. Written: the bone it goes with, the place from that bone and the way out of
the skin, in the bone's own axes (meters of the body's own file). On the trunk that bone is the one that carries the skin
there: a back with five joints (back_joints.py) has its own. `deep`: how far his chest is in front of his hips, and
his belly: two men stand chest to chest at the sum of both. `palm_*`: which way the palm looks and the fingers point, in
the hand's own axes, and how far the middle of the palm is from the wrist and from the bone. `rounds`: his trunk, his upper arms and his head as
egg shapes, for the arms that have to go around him: the bone, the middle and the three half axes, in the bone's own axes.
Before shoulders.py: a body whose shoulders have their helper bones keeps the places it had (its shape is the same, but those
bones hold skin that goes with the chest here)."""
import glob
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from flesh import Glb, short  # noqa: E402

BODIES = os.path.join(HERE, "../../assets/art/players/bodies/*.glb")
OUT = os.path.join(HERE, "../../data/config/places.json")
FLANK = 55  # degrees round him, from the middle of his back


def first_hit(v, tri, start, way):
    """How far from `start` along `way` the first triangle that looks toward it is (inf: none)."""
    a, b, c = v[tri[:, 0]], v[tri[:, 1]], v[tri[:, 2]]
    e, f = b - a, c - a
    p = np.cross(way, f)
    det = (e * p).sum(1)
    ok = det > 1e-12
    inv = np.where(ok, 1 / np.where(ok, det, 1), 0)
    s = start - a
    u = (s * p).sum(1) * inv
    q = np.cross(s, e)
    w = (way * q).sum(1) * inv
    t = (f * q).sum(1) * inv
    hit = ok & (u >= -1e-6) & (w >= -1e-6) & (u + w <= 1 + 1e-6) & (t > 0)
    return t[hit].min() if hit.any() else np.inf


def places(path):
    g = Glb(path)
    d = g.doc
    skin = d["skins"][0]
    names = [short(d["nodes"][i]["name"]) for i in skin["joints"]]
    bind = np.linalg.inv(g.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))
    at = {n: bind[i][:3, 3] for i, n in enumerate(names)}
    v, tri, joints, weights = [], [], [], []
    for mesh in d["meshes"]:
        for part in mesh["primitives"]:
            p = g.read(part["attributes"]["POSITION"]).astype(float)
            tri.append(g.read(part["indices"]).reshape(-1, 3).astype(int) + sum(len(x) for x in v))
            v.append(p)
            joints.append(g.read(part["attributes"]["JOINTS_0"]).astype(int))
            w = g.read(part["attributes"]["WEIGHTS_0"]).astype(float)
            weights.append(w / w.sum(1, keepdims=True))
    v, tri, joints, weights = np.concatenate(v), np.concatenate(tri), np.concatenate(joints), np.concatenate(weights)
    out, found = {}, {}

    def carries(near, bone):
        """The bone of the trunk that holds the skin of these points most; `bone` anywhere else."""
        if not bone.startswith("Spine"):
            return bone
        back = [i for i, n in enumerate(names) if n.startswith("Spine") or n.startswith("Back")]
        share = [(weights[near] * (joints[near] == i)).sum() for i in back]
        return names[back[int(np.argmax(share))]] if max(share) > 0 else bone

    def ask(name, bone, spot, way):
        spot, way = np.array(spot, float), np.array(way, float)
        t = first_hit(v, tri, spot - way * 1.0, way)
        if np.isinf(t):
            return
        found[name] = spot - way * 1.0 + way * t
        bone = carries(((v - found[name]) ** 2).sum(1).argsort()[:12], bone)
        own = np.linalg.inv(bind[names.index(bone)])
        out[name] = {"bone": bone, "at": [round(float(x), 4) for x in (own @ np.append(found[name], 1))[:3]], "out": [round(float(-x), 3) for x in own[:3, :3] @ way]}

    # Down onto his shoulders from beside his neck: the hair can be wider than that.
    over = at["Neck"][1] + .12 - 1.0
    chest, waist, low, neck, head = at["Spine2"], at["Spine1"], at["Spine"], at["Neck"], at["Head"]
    for s, side in ((1, "left"), (-1, "right")):
        arm = abs(at["LeftArm"][0])
        ask("blade_" + side, "Spine2", [s * .45 * arm, chest[1] + .04, 0], [0, 0, 1])
        ask("ribs_back_" + side, "Spine1", [s * .4 * arm, waist[1] + .02, 0], [0, 0, 1])
        ask("top_" + side, "Spine2", [s * .62 * arm, over, at["LeftArm"][2]], [0, -1, 0])
        ask("arm_" + side, "%sArm" % side.capitalize(), [s * (arm + .05), 1.4, at["LeftArm"][2]], [0, -1, 0])
        ask("ribs_" + side, "Spine1", [0, waist[1], waist[2]], [-s, 0, 0])
        # Between his back and his side: where the hand of an arm that goes round his back comes to lie.
        ask("flank_" + side, "Spine1", [0, waist[1], waist[2]], [-s * np.sin(np.radians(FLANK)), 0, np.cos(np.radians(FLANK))])
    ask("back", "Spine2", [0, chest[1], 0], [0, 0, 1])
    ask("back_low", "Spine", [0, low[1], 0], [0, 0, 1])
    ask("nape", "Neck", [0, neck[1] + .03, 0], [0, 0, 1])
    ask("head_back", "Head", [0, head[1] + .09, 0], [0, 0, 1])
    ask("head_top", "Head", [0, 1.4, head[2] - .01], [0, -1, 0])
    ask("chest", "Spine2", [0, chest[1] + .03, 0], [0, 0, -1])
    ask("belly", "Spine", [0, low[1], 0], [0, 0, -1])
    most = joints[np.arange(len(v)), weights.argmax(1)]
    trunk = np.isin(most, [i for i, n in enumerate(names) if n in ("Hips", "LeftShoulder", "RightShoulder") or n.startswith("Spine") or n.startswith("Back")])
    out["rounds"] = []

    def round_of(bone, pick, share, room):
        some = v[pick]
        bone = carries(np.flatnonzero(pick), bone)
        a, b = np.percentile(some, 100 - share, 0), np.percentile(some, share, 0)
        middle, half = (a + b) / 2, (b - a) / 2 * np.array(room)
        middle[0] = 0
        own = np.linalg.inv(bind[names.index(bone)])
        out["rounds"].append({"bone": bone, "at": [round(float(x), 4) for x in (own @ np.append(middle, 1))[:3]],
                              "axes": [[round(float(x), 4) for x in own[:3, :3] @ (np.eye(3)[i] * half[i])] for i in range(3)]})

    levels = [("Hips", at["Hips"][1] - .06, at["Spine"][1] + .02), ("Spine", at["Spine"][1] - .02, at["Spine1"][1] + .04), ("Spine1", at["Spine1"][1] - .02, at["Spine2"][1] + .05),
              ("Spine2", at["Spine2"][1] - .02, at["LeftArm"][1] + .02)]
    for bone, a, b in levels:
        # An egg is narrower at its ends than in its middle: taller than its slice.
        round_of(bone, trunk & (v[:, 1] > a) & (v[:, 1] < b), 96, [1.0, 1.7, 1.0])
    for side in ("LeftArm", "RightArm"):
        # The upper arm, along its own bone.
        i = names.index(side)
        own = np.linalg.inv(bind[i])
        some = (np.concatenate([v[most == i], np.ones(((most == i).sum(), 1))], 1) @ own.T)[:, :3]
        a, b = np.percentile(some, 6, 0), np.percentile(some, 94, 0)
        half = (b - a) / 2 * np.array([1.0, 1.25, 1.0])
        out["rounds"].append({"bone": side, "at": [round(float(x), 4) for x in (a + b) / 2], "axes": [[round(float(x), 4) for x in np.eye(3)[k] * half[k]] for k in range(3)]})
    round_of("Head", (most == names.index("Head")) & (v[:, 1] > at["Head"][1] - .06), 88, [1.0, 1.2, 1.0])
    tall = v[:, 1].max() - v[:, 1].min()
    out["deep"] = [round(float(found[k][2] - at["Hips"][2]), 4) for k in ("chest", "belly")]
    for side, inward in (("Left", -1), ("Right", 1)):
        # The flat of the hand: the way its skin is thinnest, on the side of his body (arms down) or down (arms out).
        i = names.index(side + "Hand")
        mine = (joints == i) @ np.ones(4) > 0
        skin_here = v[mine & ((joints == i) * weights).sum(1).__gt__(.6)]
        fingers = at[side + "Hand"] - at[side + "ForeArm"]
        fingers = skin_here.mean(0) - at[side + "Hand"]
        middle = skin_here.mean(0)
        _, _, axes = np.linalg.svd(skin_here - middle, full_matrices=False)
        long = axes[0] * np.sign(axes[0] @ fingers)
        palm = axes[2] * np.sign(axes[2] @ (np.array([inward, 0, 0]) if abs(long[1]) > .6 else np.array([0, -1.0, 0])))
        own = np.linalg.inv(bind[i])
        thick = float(np.percentile((skin_here - middle) @ palm, 90))
        out["palm_" + side.lower()] = {"way": [round(float(x), 3) for x in own[:3, :3] @ palm], "fingers": [round(float(x), 3) for x in own[:3, :3] @ long],
                                       "at": [round(float(x), 4) for x in (own @ np.append(middle + palm * thick, 1))[:3]]}
    out["tall"] = round(float(tall), 4)
    return out


def main():
    with open(OUT, encoding="utf-8") as f:
        known = json.load(f)
    found = {}
    for path in sorted(glob.glob(BODIES)):
        name = os.path.basename(path)[:-4]
        ready = any("ShoulderTopHalf" in n.get("name", "") for n in Glb(path).doc["nodes"])
        found[name] = known[name] if ready and name in known else places(path)
    note = "Where a hand lies on each body, and how deep his chest is: written by tools/players/body_places.py, do not edit. A body that is not here takes the places of the first one."
    lines = ['\t"_note": %s' % json.dumps(note)] + ['\t%s: %s' % (json.dumps(k), json.dumps(v)) for k, v in found.items()]
    with open(OUT, "w", encoding="utf-8") as f:
        f.write("{\n" + ",\n".join(lines) + "\n}\n")
    for k, v in found.items():
        print(k, "tall", v["tall"], "deep", v["deep"], "blade", v["blade_left"], "palm", v["palm_left"], v["palm_right"])


if __name__ == "__main__":
    main()
