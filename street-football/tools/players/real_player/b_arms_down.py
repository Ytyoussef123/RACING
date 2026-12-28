"""His FBX stands in a T: each point goes back through its own weights to the pose of his original file (arms down),
where the game's bodies are bound. Says how far he then is from his original model.  ->  bind.npz"""

import os, sys

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
MAN = os.path.join(TOOLS, "../../assets/art/players/bodies/man_0.glb")
import sys, numpy as np
from flesh import Body, Glb, short
from scipy.spatial import cKDTree

b = Body(MAN)
d = np.load("real.npz")
doc = b.glb.doc
# joint globals at rest (nodes)
from scipy.spatial.transform import Rotation as R

N = doc["nodes"]
up = {c: i for i, n in enumerate(N) for c in n.get("children", [])}


def loc(n):
    m = np.eye(4)
    m[:3, :3] = R.from_quat(n.get("rotation", [0, 0, 0, 1])).as_matrix() * np.array(n.get("scale", [1, 1, 1]))
    m[:3, 3] = n.get("translation", [0, 0, 0])
    return m


def glob(i):
    return (glob(up[i]) if i in up else np.eye(4)) @ loc(N[i])


sk = doc["skins"][0]
IB = b.glb.read(sk["inverseBindMatrices"]).astype(float).reshape(-1, 4, 4).transpose(0, 2, 1)
T = {}
rest = {}
for k, j in enumerate(sk["joints"]):
    g = glob(j)
    rest[b.names[k]] = g
    T[b.names[k]] = g @ IB[k]
names = [short(x) for x in d["groups"]]
print(
    "bones: worst distance fbx head / game rest (mm)", max(np.linalg.norm(h - rest[short(n)][:3, 3]) * 1000 for n, h in zip(d["bones"], d["heads"]))
)
W = d["W"].astype(float)
print("sum", W.sum(1).min(), W.sum(1).max(), "most bones", (W > 0).sum(1).max())
W /= W.sum(1, keepdims=True)
A = np.einsum("vk,kij->vij", W, np.stack([T[n] for n in names]))
p = d["co"].astype(float)
bind = np.linalg.solve(A[:, :3, :3], (p - A[:, :3, 3])[..., None])[..., 0]
o = Glb("orig.glb")
prim = o.doc["meshes"][0]["primitives"][0]
op = o.read(prim["attributes"]["POSITION"]).astype(float)
of = o.read(prim["indices"]).reshape(-1, 3)
off = (bind.min(0) + bind.max(0) - op.min(0) - op.max(0)) / 2
t = cKDTree(op)
for _ in range(8):
    q = bind[::5] - off
    j = t.query(q)[1]
    off = off + np.median(q - op[j], 0)
print("offset", off)
# distance to nearest original triangle plane via nearest points of the dense surface
dist, j = t.query(bind - off)
print("to nearest original point mm: median %.2f 99%% %.2f max %.2f" % tuple(np.r_[np.median(dist), np.quantile(dist, 0.99), dist.max()] * 1000))
print("height", bind[:, 1].min(), bind[:, 1].max(), "man_0", b.all_pos[:, 1].min(), b.all_pos[:, 1].max())
np.savez("bind.npz", pos=bind, off=off)
