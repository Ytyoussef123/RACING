"""Below the hip, the trunk lets go of the thigh: a thigh moved only by the hips and the spine keeps its volume
when the leg swings high (a kick, a pass), instead of going flat like a balloon.

Why: photo_player.py held the crotch of the shorts with the hips (CROTCH, 0.3 m around it) and then smoothed
the weights many times, so on the photographed men about 30 % of each thigh, down to the knee, followed the
hips. Linear skinning then pulls a high thigh back toward the hips: at the follow-through of a shot the cut
through the thigh lost up to 80 % of its area (user remark, 2026-12-27). Our own bodies (body_N) were not
made that way and already fade the hips out by about 30 % of the thigh: the same is done here.

From RELEASE_FROM to RELEASE_TO of the thigh's length (hip joint 0, knee 1, in the pose the skin is bound in)
the share of the trunk bones falls smoothly to 0; what it loses goes to the bones of that leg, in the shares
they already have. Above the hip nothing changes, so the waist and the crotch stay held as before.

photo_player.py calls release() for every new man. For a GLB already made (the original models are not in
the repository), it rewrites the weights in place (running it twice changes nothing more):
  python3 -B tools/players/thigh_weights.py assets/art/players/bodies/man_0.glb ...   (from street-football/)
"""
import json
import struct
import sys

import numpy as np

RELEASE_FROM = 0.05
RELEASE_TO = 0.3
TRUNK = ("Hips", "Spine", "Spine1", "Spine2")
LEG = ("UpLeg", "Leg", "Foot", "ToeBase", "Toe_End")


def release(pos, w, names, joints):
    """pos (n, 3) where the skin is bound; w (n, bones) weights, columns in the order of `names`; joints
    {bone: place} in the same pose (feet down, his left at +X). Returns new weights."""
    w = np.array(w, float)
    trunk = [names.index(n) for n in TRUNK if n in names]
    middle = (joints["LeftUpLeg"][0] + joints["RightUpLeg"][0]) / 2
    for side, other in (("Left", "Right"), ("Right", "Left")):
        hip, knee = np.asarray(joints[side + "UpLeg"], float), np.asarray(joints[side + "Leg"], float)
        length = np.linalg.norm(knee - hip)
        share = (np.asarray(pos, float) - hip) @ ((knee - hip) / length) / length
        leg = [names.index(side + n) for n in LEG if side + n in names]
        thigh, other_thigh = names.index(side + "UpLeg"), names.index(other + "UpLeg")
        own = (w[:, leg].sum(1) > 1e-4) & (w[:, thigh] >= w[:, other_thigh]) \
            & (np.sign(pos[:, 0] - middle) == np.sign(hip[0] - middle))
        k = np.clip((share - RELEASE_FROM) / (RELEASE_TO - RELEASE_FROM), 0, 1)
        keep = 1 - k * k * (3 - 2 * k)
        body = w[:, trunk].sum(1)
        limb = w[:, leg].sum(1)
        extra = np.where(own, np.maximum(0, body - keep * (body + limb)), 0)
        w[:, trunk] *= ((body - extra) / np.maximum(body, 1e-9))[:, None]
        w[:, leg] += (extra / np.maximum(limb, 1e-9))[:, None] * w[:, leg]
    return w / w.sum(1)[:, None]


def _read(path):
    raw = bytearray(open(path, "rb").read())
    size = struct.unpack("<I", raw[12:16])[0]
    doc = json.loads(raw[20:20 + size])
    return raw, doc, 28 + size


def _accessor(raw, doc, base, index):
    a = doc["accessors"][index]
    v = doc["bufferViews"][a["bufferView"]]
    wide = {"MAT4": 16, "VEC4": 4, "VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
    kind = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
    if v.get("byteStride", 0) not in (0, np.dtype(kind).itemsize * wide):
        raise SystemExit("interleaved buffers are not handled")
    start = base + v.get("byteOffset", 0) + a.get("byteOffset", 0)
    return start, np.frombuffer(bytes(raw[start:start + a["count"] * wide * np.dtype(kind).itemsize]), kind).reshape(-1, wide), kind


def fix_file(path):
    raw, doc, base = _read(path)
    nodes = doc["nodes"]
    skin = doc["skins"][0]
    names = [nodes[j]["name"].split(":")[-1].replace("mixamorig", "").lstrip("_") for j in skin["joints"]]
    _, inverse, _ = _accessor(raw, doc, base, skin["inverseBindMatrices"])
    bind = np.linalg.inv(inverse.astype(float).reshape(-1, 4, 4).transpose(0, 2, 1))
    joints = {n: bind[i][:3, 3] for i, n in enumerate(names)}
    moved = 0.0
    for mesh in doc["meshes"]:
        for part in mesh["primitives"]:
            at = part["attributes"]
            _, pos, _ = _accessor(raw, doc, base, at["POSITION"])
            j_start, bones, j_kind = _accessor(raw, doc, base, at["JOINTS_0"])
            w_start, share, w_kind = _accessor(raw, doc, base, at["WEIGHTS_0"])
            if w_kind != "<f4":
                raise SystemExit("weights must be floats")
            full = np.zeros((len(pos), len(names)))
            for k in range(bones.shape[1]):
                np.add.at(full, (np.arange(len(pos)), bones[:, k].astype(int)), share[:, k])
            new = release(pos.astype(float), full, names, joints)
            moved = max(moved, float(np.abs(new - full / full.sum(1)[:, None]).max()))
            best = np.argsort(-new, 1, kind="stable")[:, :4]
            top = np.take_along_axis(new, best, 1)
            top /= top.sum(1)[:, None]
            best = np.where(top > 0, best, 0)
            raw[j_start:j_start + best.size * np.dtype(j_kind).itemsize] = best.astype(j_kind).tobytes()
            raw[w_start:w_start + top.size * 4] = top.astype("<f4").tobytes()
    open(path, "wb").write(raw)
    return moved


if __name__ == "__main__":
    for glb in sys.argv[1:]:
        print(glb, "largest weight change %.3f" % fix_file(glb))
