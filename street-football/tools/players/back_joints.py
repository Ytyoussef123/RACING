"""Five joints in the back instead of three (the user, 2026-12-28: "the back is creating like a triangle ... if we have
more spins, I think it will be more smoothness movements").

The movements keep their three joints (Spine, Spine1, Spine2): his Mixamo files play as they are. The skin no longer follows
those: it bends at five places on a smooth line (data/config/back.json "joints"), moved by scripts/gameplay/back_joints.gd.
Four helper bones are added ("mixamorig_Back1Half" to "Back4Half", under the hips); above the fifth joint the skin follows
Spine2, as before, so the shoulders, the arms, the neck and the head do not move.

  python3 -B tools/players/back_joints.py <body.glb> <out.glb>     (from street-football/; the last step of a body, may run twice)

What each point of the skin had from the hips and the three joints together is shared again by its height alone; what it has
from an arm, a leg or the neck stays."""
import json
import os
import sys

import numpy as np
from scipy.spatial.transform import Rotation

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from flesh import Glb, short, tidy  # noqa: E402
import struct  # noqa: E402

TRUNK = ["Hips", "Spine", "Spine1", "Spine2"]
NAMES = ["Back%dHalf" % k for k in (1, 2, 3, 4)]


def numbers():
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "config", "back.json")
    return json.load(open(here))


def shares(height, joints, wide):
    """What the hips, the four helper bones and Spine2 have of a point at this height: each joint passes it on to the
    next one over `wide` meters, so that several joints have a part in every place and none makes a corner."""
    past = [np.ones(len(height))]
    for k, y in enumerate(joints):
        t = np.clip((height - y) / wide[k] + .5, 0, 1)
        past.append(t * t * (3 - 2 * t))
    past = np.stack(past + [np.zeros(len(height))], 1)
    return past[:, :-1] - past[:, 1:]


def build(source, out):
    g, n = Glb(source), numbers()
    doc, blob = json.loads(json.dumps(g.doc)), bytearray(g.bin)
    skin = doc["skins"][0]
    names = [short(doc["nodes"][j]["name"]) for j in skin["joints"]]
    inverse = list(g.read(skin["inverseBindMatrices"]).reshape(-1, 16))
    bind = {k: np.linalg.inv(np.array(m, float).reshape(4, 4).T) for k, m in zip(names, inverse)}
    hips = bind["Hips"][:3, 3]
    neck = bind["Neck"][:3, 3]
    places = [hips + share * (neck - hips) + np.array([0, 0, behind]) for share, behind in n["joints"]]

    def add(array, kind, comp, target=None):
        while len(blob) % 4:
            blob.append(0)
        view = {"buffer": 0, "byteOffset": len(blob), "byteLength": array.nbytes}
        if target:
            view["target"] = target
        doc["bufferViews"].append(view)
        blob.extend(array.tobytes())
        doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": comp, "count": len(array), "type": kind})
        return len(doc["accessors"]) - 1

    root = skin["joints"][names.index("Hips")]
    prefix = doc["nodes"][root]["name"][:-len("Hips")]
    # The helper bones stand straight in the world's axes, whatever way the hips' bone points.
    turn = Rotation.from_matrix(bind["Hips"][:3, :3]).inv()
    for k, name in enumerate(NAMES):
        at = places[k]
        if name in names:
            node = skin["joints"][names.index(name)]
        else:
            doc["nodes"].append({"name": prefix + name})
            node = len(doc["nodes"]) - 1
            doc["nodes"][root]["children"].append(node)
            skin["joints"].append(node)
            names.append(name)
            inverse.append(None)
        doc["nodes"][node]["translation"] = [float(v) for v in turn.apply(at - hips)]
        doc["nodes"][node]["rotation"] = [float(v) for v in turn.as_quat()]
        m = np.eye(4)
        m[:3, 3] = -at
        inverse[names.index(name)] = m.T.ravel()
    skin["inverseBindMatrices"] = add(np.stack(inverse).astype("<f4"), "MAT4", 5126)
    told = 0.
    for part in doc["meshes"][0]["primitives"]:
        slot = part["attributes"]
        x = g.read(slot["POSITION"]).astype(float)
        bones, weight = g.read(slot["JOINTS_0"]).astype(int), g.read(slot["WEIGHTS_0"]).astype(float)
        w = np.zeros((len(x), len(names)))
        for c in range(4):
            np.add.at(w, (np.arange(len(x)), bones[:, c]), weight[:, c])
        w /= w.sum(1, keepdims=True)
        old = w.copy()
        mine = [names.index(t) for t in TRUNK + NAMES]
        whole = w[:, mine].sum(1)
        w[:, mine] = 0
        by = shares(x[:, 1], [p[1] for p in places], n["wide"])
        # Four bones at most hold a point. Where an arm, a leg or the neck holds it too, the back takes two at most: the
        # two joints on each side of the place that the three stand for, so that nothing jumps from one point to the next.
        place = by @ np.arange(6)
        low = np.minimum(np.floor(place), 4).astype(int)
        two = np.zeros_like(by)
        row = np.arange(len(x))
        two[row, low], two[row, low + 1] = 1 - (place - low), place - low
        shared = (w > 0).any(1)
        by[shared] = two[shared]
        for c, bone in enumerate(["Hips"] + NAMES + ["Spine2"]):
            w[:, names.index(bone)] = whole * by[:, c]
        # Still five: what the fifth has is taken from all.
        w = np.maximum(0, w - np.sort(w, 1)[:, ::-1][:, 4:5])
        w /= w.sum(1, keepdims=True)
        rest = [k for k in range(len(names)) if k not in mine]
        told = max(told, float(np.quantile(np.abs(w[:, rest] - old[:, rest]).sum(1), .999)))
        best = np.argsort(-w, 1, kind="stable")[:, :4]
        top = np.take_along_axis(w, best, 1)
        top /= top.sum(1, keepdims=True)
        same = whole < 1e-6
        best, top = np.where(top > 0, best, 0), top
        best[same], top[same] = bones[same], weight[same]
        slot["JOINTS_0"] = add(best.astype("u1"), "VEC4", 5121, 34962)
        slot["WEIGHTS_0"] = add(top.astype("<f4"), "VEC4", 5126, 34962)
    doc, blob = tidy(doc, bytes(blob))
    doc["buffers"][0]["byteLength"] = len(blob)
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(out, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)))
        f.write(struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
    print(out, "five joints at", " ".join("%.0f/%.1f" % (100 * p[1], 100 * p[2]) for p in places), "cm; arms, legs and neck give way %.3f at most" % told)


if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2])
