"""Writes a body with the helper bones of its shoulders (part of shoulders.py)."""
import json
import struct

import numpy as np

from flesh import tidy


def write(body, names, w, out):
    """The same file with the helper bones and the new shares. They stand under the hips, last, straight in the axes of the
    standing body: the bones of the movements keep their numbers, the same on every body (ClipBlender)."""
    g = body.glb
    doc, blob = json.loads(json.dumps(g.doc)), bytearray(g.bin)
    skin = doc["skins"][0]

    def add(array, kind, comp, target=None):
        blob.extend(b"\0" * (-len(blob) % 4))
        view = {"buffer": 0, "byteOffset": len(blob), "byteLength": array.nbytes}
        if target:
            view["target"] = target
        doc["bufferViews"].append(view)
        blob.extend(array.tobytes())
        doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": comp, "count": len(array), "type": kind})
        return len(doc["accessors"]) - 1
    inverse = list(g.read(skin["inverseBindMatrices"]).reshape(-1, 16))
    hips = body.at["Hips"]
    node = skin["joints"][hips]
    prefix = doc["nodes"][node]["name"][:-len("Hips")]
    back = body.turn[hips].inv()
    for name in names[len(body.names):]:
        at = body.bone(("Left" if name.startswith("Left") else "Right") + "Arm")
        doc["nodes"].append({"name": prefix + name, "translation": [float(v) for v in back.apply(at - body.place[hips])], "rotation": [float(v) for v in back.as_quat()]})
        doc["nodes"][node].setdefault("children", []).append(len(doc["nodes"]) - 1)
        skin["joints"].append(len(doc["nodes"]) - 1)
        m = np.eye(4)
        m[:3, 3] = -at
        inverse.append(m.T.ravel())
    skin["inverseBindMatrices"] = add(np.stack(inverse).astype("<f4"), "MAT4", 5126)
    slot = doc["meshes"][0]["primitives"][0]["attributes"]
    was_bones, was = g.read(slot["JOINTS_0"]), g.read(slot["WEIGHTS_0"])
    best = np.argsort(-w, 1, kind="stable")[:, :4]
    top = np.take_along_axis(w, best, 1)
    top /= top.sum(1, keepdims=True)
    # Where nothing changed, the numbers of before, to the last one.
    same = (np.abs(w[:, :len(body.names)] - body.old).max(1) < 1e-6)[body.same]
    bones, much = np.where(top > 0, best, 0).astype("u1")[body.same], top.astype("<f4")[body.same]
    bones[same], much[same] = was_bones[same], was[same] / (255. if was.dtype == np.uint8 else 65535. if was.dtype == np.uint16 else 1.)
    slot["JOINTS_0"] = add(bones, "VEC4", 5121, 34962)
    slot["WEIGHTS_0"] = add(much, "VEC4", 5126, 34962)
    doc, blob = tidy(doc, bytes(blob))
    doc["buffers"][0]["byteLength"] = len(blob)
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(out, "wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)))
        file.write(struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
