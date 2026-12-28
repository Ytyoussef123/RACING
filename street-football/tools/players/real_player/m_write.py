"""Writes the body with the skeleton of today's body.  m_write.py <man_0_real.glb>"""

import os, sys

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
MAN = os.path.join(TOOLS, "../../assets/art/players/bodies/man_0.glb")
import sys, json, struct, numpy as np

out = sys.argv[1]
s = np.load("step1s.npz")
t = np.load("step2.npz")
pos, tri, nrm, uv = s["pos"], s["tri"], s["nrm"], np.load("uvp.npz")["uv"]
W = np.load("weights.npz")["W"]
best = np.argsort(-W, 1)[:, :5]
h = np.take_along_axis(W, best, 1)
h = np.maximum(0, h[:, :4] - h[:, 4:])
h /= h.sum(1, keepdims=True)
best = best[:, :4]
flat = np.round(uv.reshape(-1, 2) * 2048 * 64).astype(np.int64)
key = np.c_[tri.reshape(-1), flat]
_, first, idx = np.unique(key, axis=0, return_index=True, return_inverse=True)
idx = idx.ravel()
v = tri.reshape(-1)[first]
u = uv.reshape(-1, 2)[first].copy()
u[:, 1] = 1 - u[:, 1]
# keep the order of the triangles, points in the order of their first use
order = np.argsort(first)
rank = np.empty(len(order), int)
rank[order] = np.arange(len(order))
idx = rank[idx]
v = v[order]
u = u[order]
print("points", len(pos), "with the cuts of the picture", len(v), "triangles", len(tri))
raw = open(MAN, "rb").read()
n = struct.unpack("<I", raw[12:16])[0]
doc = json.loads(raw[20 : 20 + n])
blob = raw[28 + n :]
skin = doc["skins"][0]
a = doc["accessors"][skin["inverseBindMatrices"]]
bv = doc["bufferViews"][a["bufferView"]]
ib = blob[bv.get("byteOffset", 0) + a.get("byteOffset", 0) :][: len(skin["joints"]) * 64]
B = bytearray()
views = []
acc = []


def add(x, kind, comp, target=None, norm=False, bounds=False):
    while len(B) % 4:
        B.append(0)
    data = x.tobytes()
    w = {"buffer": 0, "byteOffset": len(B), "byteLength": len(data)}
    if target:
        w["target"] = target
    views.append(w)
    B.extend(data)
    c = {"bufferView": len(views) - 1, "componentType": comp, "count": len(x), "type": kind}
    if norm:
        c["normalized"] = True
    if bounds:
        c["min"] = [float(q) for q in x.min(0)]
        c["max"] = [float(q) for q in x.max(0)]
    acc.append(c)
    return len(acc) - 1


at = {
    "POSITION": add(pos[v].astype("<f4"), "VEC3", 5126, 34962, bounds=True),
    "NORMAL": add(nrm[v].astype("<f4"), "VEC3", 5126, 34962),
    "TEXCOORD_0": add(u.astype("<f4"), "VEC2", 5126, 34962),
    "TEXCOORD_1": add(t["uv2"][v].astype("<f4"), "VEC2", 5126, 34962),
    "COLOR_0": add(np.round(t["col"][v] * 255).clip(0, 255).astype("u1"), "VEC4", 5121, 34962, norm=True),
    "JOINTS_0": add(best[v].astype("u1"), "VEC4", 5121, 34962),
    "WEIGHTS_0": add(h[v].astype("<f4"), "VEC4", 5126, 34962),
}
ind = add(idx.astype("<u4").reshape(-1, 1), "SCALAR", 5125, 34963)
skin["inverseBindMatrices"] = add(np.frombuffer(ib, "<f4").reshape(-1, 16), "MAT4", 5126)
doc["meshes"] = [{"name": "body", "primitives": [{"attributes": at, "indices": ind}]}]
doc["accessors"] = acc
doc["bufferViews"] = views
doc["buffers"] = [{"byteLength": len(B)}]
text = json.dumps(doc, separators=(",", ":")).encode()
text += b" " * (-len(text) % 4)
B.extend(b"\0" * (-len(B) % 4))
open(out, "wb").write(
    struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(B))
    + struct.pack("<II", len(text), 0x4E4F534A)
    + text
    + struct.pack("<II", len(B), 0x004E4942)
    + bytes(B)
)
print(out, 28 + len(text) + len(B))
