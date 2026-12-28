"""The bones' shares, the kit's uv and the regions of today's body, taken where its skin is nearest and looks the same way.  ->  step2.npz"""

import os, sys

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
MAN = os.path.join(TOOLS, "../../assets/art/players/bodies/man_0.glb")
import sys, json, struct, numpy as np
from flesh import Body, Glb, short, limb_of
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix

b = Body(MAN)
g = b.glb
at = g.doc["meshes"][0]["primitives"][0]["attributes"]
s = np.load("step1c.npz")
s0 = np.load("step1.npz")
pos, tri, nrm = s["pos"], s["tri"], s["nrm"]
B = {
    "pos": b.all_pos,
    "nrm": g.read(at["NORMAL"]).astype(float),
    "uv2": g.read(at["TEXCOORD_1"]).astype(float),
    "col": g.read(at["COLOR_0"]).astype(float) / 255,
}
jo, we = g.read(at["JOINTS_0"]).astype(int), g.read(at["WEIGHTS_0"]).astype(float)
full = np.zeros((len(jo), len(b.names)))
for k in range(4):
    np.add.at(full, (np.arange(len(jo)), jo[:, k]), we[:, k])
full /= full.sum(1, keepdims=True)
f = b.faces
# points spread on the skin of today's body, every 2.5 mm
rng = np.random.default_rng(1)
area = np.linalg.norm(np.cross(B["pos"][f[:, 1]] - B["pos"][f[:, 0]], B["pos"][f[:, 2]] - B["pos"][f[:, 0]]), axis=1) / 2
n = np.ceil(area / (0.0025**2)).astype(int)
who = np.repeat(np.arange(len(f)), n)
r = rng.random((len(who), 2))
m = r.sum(1) > 1
r[m] = 1 - r[m]
bc = np.c_[1 - r.sum(1), r]
mix = lambda a: np.einsum("nk,nkj->nj", bc, a[f[who]])
sp, sn, sw = mix(B["pos"]), mix(B["nrm"]), mix(full)
sn /= np.linalg.norm(sn, axis=1, keepdims=True)
print("samples", len(sp))
group = np.zeros(len(b.names), int)
for i, x in enumerate(b.names):
    side = 0 if x.startswith("Left") else 1
    if any(p in x for p in ("Leg", "Foot", "Toe")):
        group[i] = 1 + side
    elif any(p in x for p in ("Arm", "Hand")):
        group[i] = 3 + side
per = lambda w, gr: np.stack([w[:, gr == q].sum(1) for q in range(5)], 1)
sg = per(sw, group)
names = [short(x) for x in s0["groups"]]
g2 = np.array([group[b.at[x]] for x in names])
W = s0["W"].astype(float)
W /= W.sum(1, keepdims=True)
mg = per(W, g2)
K = 0.03
out = np.zeros((len(pos), len(b.names)))
uv2 = np.zeros((len(pos), 2))
col = np.zeros((len(pos), 4))
D = np.zeros(len(pos))
su, sc = mix(B["uv2"]), mix(B["col"])
region = np.round(B["col"][f[who][np.arange(len(who)), bc.argmax(1)], 0] * 15).astype(int)
o = s["origin"]
cls = np.where(o >= 0, mg.argmax(1)[np.maximum(0, o)], 0)
wall = s["wall"]
af, zf = s["arm_face"], s["zone_face"] > 0
v = np.unique(tri[zf & (af > 0)])
lab = np.zeros(len(pos), int)
for q in (3, 4):
    lab[np.unique(tri[zf & (af == q)])] = q
v0 = np.unique(tri[zf & (af == 0)])
only0 = np.setdiff1d(v0, v)
m = np.zeros(len(pos), bool)
m[only0] = True
cls[m & (cls >= 3)] = 0
m = np.zeros(len(pos), bool)
m[v] = True
cls[m] = lab[m]
print("classes", np.bincount(cls))
for q in range(5):
    v = np.nonzero(cls == q)[0]
    c = np.nonzero(sg[:, q] > (0.35 if q else 0.15))[0]
    dd, jj = cKDTree(np.c_[sp[c], sn[c] * K]).query(np.c_[pos[v], nrm[v] * K], 8)
    w = 1 / (dd + 1e-3) ** 2
    w /= w.sum(1, keepdims=True)
    jj = c[jj]
    out[v] = np.einsum("nk,nkj->nj", w, sw[jj])
    uv2[v] = np.einsum("nk,nkj->nj", w, su[jj])
    col[v] = np.einsum("nk,nkj->nj", w, sc[jj])
    col[v, 0] = region[jj[:, 0]] / 15
    D[v] = dd[:, 0]
    print(
        "part",
        q,
        len(v),
        "distance mm median %.1f 99%% %.1f max %.1f" % tuple(np.r_[np.median(dd[:, 0]), np.quantile(dd[:, 0], 0.99), dd[:, 0].max()] * 1000),
    )
np.savez("step2.npz", wall=wall, W=out, uv2=uv2, col=col, D=D, cls=cls, names=np.array(b.names))
