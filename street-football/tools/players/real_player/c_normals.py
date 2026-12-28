"""The normals of his original model, point by point (68 % of the points are exactly points of it).  ->  step1.npz"""

import os, sys

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
MAN = os.path.join(TOOLS, "../../assets/art/players/bodies/man_0.glb")
import sys, json, numpy as np
from flesh import Body, Glb, short, limb_of
import glb_io
from scipy.spatial import cKDTree
from PIL import Image

b = Body(MAN)
g = b.glb
at = g.doc["meshes"][0]["primitives"][0]["attributes"]
d = np.load("real.npz")
pos = np.load("bind.npz")["pos"]
off = np.load("bind.npz")["off"]
tri = d["tri"]
o = Glb("orig.glb")
pr = o.doc["meshes"][0]["primitives"][0]
op = o.read(pr["attributes"]["POSITION"]).astype(float) + off
on = o.read(pr["attributes"]["NORMAL"]).astype(float)
# are the file's normals the same on both sides of a seam of the picture?
q, inv, cnt = np.unique(np.round(op, 6), axis=0, return_inverse=True, return_counts=True)
inv = inv.ravel()
s = np.zeros_like(q)
np.add.at(s, inv, on)
s /= cnt[:, None]
print(
    "points of the file",
    len(op),
    "places",
    len(q),
    "mean normal length min",
    np.linalg.norm(s, axis=1).min(),
    "share of split normals",
    (np.linalg.norm(s, axis=1) < 0.999).mean(),
)
dist, j = cKDTree(q).query(pos)
print("exactly on a point of the file: %.2f %%" % (100 * (dist < 2e-5).mean()))


def normals(p, t):
    f = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    n = np.zeros_like(p)
    for k in range(3):
        np.add.at(n, t[:, k], f)
    return n / np.maximum(1e-12, np.linalg.norm(n, axis=1, keepdims=True))


geo = normals(pos, tri)
nf = s[j] / np.linalg.norm(s[j], axis=1, keepdims=True)
a = np.degrees(np.arccos(np.clip((geo * nf).sum(1), -1, 1)))
print("file normal against the surface: median %.1f 95%% %.1f max %.0f" % (np.median(a), np.quantile(a, 0.95), a.max()))
nrm = np.where(((dist < 2e-5) & (a < 60))[:, None], nf, geo)
np.savez("step1.npz", pos=pos, tri=tri, uv=d["uv"], nrm=nrm, W=d["W"], groups=d["groups"])
