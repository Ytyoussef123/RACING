"""The normals of his original model, point by point (68 % of the points are exactly points of it).  ->  step1.npz"""

import os, sys

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
from men import MAN, WHO
import bpy, sys, json, numpy as np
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
if WHO:
    # Only a third of the points of the other two are points of their file, which has large triangles beside tiny ones: the
    # normal of the surface alone made small dark dents on their backs. Each point takes the file's at the nearest place of its skin.
    from mathutils.bvhtree import BVHTree

    f = o.read(pr["indices"]).reshape(-1, 3).astype(int)
    tree = BVHTree.FromPolygons(op.tolist(), f.tolist(), all_triangles=True)
    hit = [tree.find_nearest(x) for x in pos.tolist()]
    at, k = np.array([h[0][:] for h in hit]), np.array([h[2] for h in hit])
    A, B, C = (op[f[k, i]] for i in range(3))
    u, v, w = B - A, C - A, at - A
    uu, uv_, vv, wu, wv = ((x * y).sum(1) for x, y in ((u, u), (u, v), (v, v), (w, u), (w, v)))
    den = np.maximum(1e-20, uu * vv - uv_ * uv_)
    b2, b3 = np.clip((vv * wu - uv_ * wv) / den, 0, 1), np.clip((uu * wv - uv_ * wu) / den, 0, 1)
    b1 = np.clip(1 - b2 - b3, 0, 1)
    n = b1[:, None] * on[f[k, 0]] + b2[:, None] * on[f[k, 1]] + b3[:, None] * on[f[k, 2]]
    n /= np.maximum(1e-9, np.linalg.norm(n, axis=1, keepdims=True))
    ok = (n * geo).sum(1) > 0.35
    print("from the skin of the file mm: 99%% %.2f max %.2f, normals taken from it %.1f %%" % (*(1000 * np.quantile([h[3] for h in hit], (0.99, 1))), 100 * ok.mean()))
    nrm = np.where(ok[:, None], n, geo)
np.savez("step1.npz", pos=pos, tri=tri, uv=d["uv"], nrm=nrm, W=d["W"], groups=d["groups"])
