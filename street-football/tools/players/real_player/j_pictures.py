"""His pictures: the sign of a real maker on the shoes made plain (color, slope and form), the white stains on the shirt
painted black, triangles that lay across the whole picture put right.  ->  step1s.npz, clean.npz, clean_color.png"""

import numpy as np, time
from PIL import Image, ImageDraw
from matplotlib.path import Path
from scipy import ndimage
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
from scipy.signal import fftconvolve

S = 2048
t00 = time.time()
s = dict(np.load("step1r.npz"))
t2 = np.load("step2.npz")
uv = np.load("uv.npz")["uv"]
tri = s["tri"]
p = s["pos"].copy()
nr = s["nrm"].copy()
cls = t2["cls"]
n0 = len(tri) - int(s["nwall"].sum())
color = np.asarray(Image.open("orig_0.jpeg").convert("RGB")).astype(np.float32)
rough = np.asarray(Image.open("orig_1.png").convert("RGB"))[..., 1].astype(np.float32)
slope = np.asarray(Image.open("orig_2.png").convert("RGB")).astype(np.float32)
# 1. triangles that lie across his whole picture (where the hand was cut from the shorts): the picture of the nearest good one
e = lambda a: np.stack([np.linalg.norm(a[:, i] - a[:, j], axis=1) for i, j in ((0, 1), (1, 2), (2, 0))], 1)
L3, L2 = e(p[tri]), e(uv) * S
bad = L2.max(1) > 3.0 * 1110 * L3.max(1) + 3
c = p[tri].mean(1)
k = cls[tri].max(1)
good = np.nonzero(~bad & ((np.abs(c[:, 1] - 0.81) < 0.1) | ((c[:, 1] > 1.2) & (c[:, 1] < 1.42) & (np.abs(c[:, 0]) > 0.1))))[0]
for i in np.nonzero(bad)[0]:
    g = good[(k[good] >= 3) == (k[i] >= 3)]
    col = color[((1 - uv[g].mean(1)[:, 1]) * S).astype(int), (uv[g].mean(1)[:, 0] * S).astype(int)].max(1)
    g = g[col > 45] if k[i] >= 3 and c[i, 1] < 1.2 else g[col < 30]
    j = g[np.linalg.norm(c[g] - c[i], axis=1).argmin()]
    m = uv[j].mean(0)
    uv[i] = m + (uv[j] - m) * 0.3
print("triangles laid across the picture:", bad.sum())
# 2. signs
SIGNS = [
    (
        1,
        0,
        2,
        (
            (-0.060, 0.0665),
            (-0.049, 0.0665),
            (-0.011, 0.094),
            (0.004, 0.0905),
            (0.030, 0.078),
            (0.030, 0.060),
            (0.018, 0.0415),
            (-0.046, 0.0425),
            (-0.058, 0.055),
        ),
    ),
    (
        1,
        1,
        2,
        (
            (-0.026, 0.0615),
            (-0.017, 0.064),
            (0.022, 0.0915),
            (0.040, 0.087),
            (0.058, 0.079),
            (0.062, 0.062),
            (0.050, 0.041),
            (-0.012, 0.043),
            (-0.022, 0.052),
        ),
    ),
    (
        -1,
        0,
        2,
        (
            (-0.092, 0.0645),
            (-0.081, 0.067),
            (-0.040, 0.092),
            (-0.022, 0.0895),
            (-0.004, 0.077),
            (-0.003, 0.060),
            (-0.016, 0.041),
            (-0.072, 0.042),
            (-0.085, 0.054),
        ),
    ),
    (
        -1,
        1,
        2,
        (
            (-0.048, 0.0625),
            (-0.037, 0.064),
            (0.004, 0.094),
            (0.020, 0.0925),
            (0.040, 0.080),
            (0.045, 0.062),
            (0.032, 0.040),
            (-0.032, 0.043),
            (-0.045, 0.053),
        ),
    ),
    (1, 2, 0, ((0.176, 0.1295), (0.176, 0.149), (0.199, 0.149), (0.200, 0.1295))),
    (-1, 2, 0, ((-0.213, 0.1295), (-0.213, 0.147), (-0.190, 0.147), (-0.190, 0.1295))),
]


def inside(q, n, sign):
    """how much a point is on this sign (0..1), soft over 3 mm"""
    foot, where, ax, poly = sign
    poly = np.array(poly)
    face = (n[:, 0] * foot > 0.25) if where == 0 else (n[:, 0] * foot < -0.25) if where == 1 else (n[:, 2] > 0.1)
    ok = (q[:, 0] * foot > 0) & face & (q[:, 1] < 0.16)
    out = np.zeros(len(q))
    i = np.nonzero(ok)[0]
    if len(i) == 0:
        return out
    x = q[i][:, [ax, 1]]
    edge = np.concatenate([poly[a] + (poly[(a + 1) % len(poly)] - poly[a]) * np.linspace(0, 1, 60)[:, None] for a in range(len(poly))])
    d = cKDTree(edge).query(x)[0]
    d = np.where(Path(poly).contains_points(x), d, -d)
    out[i] = np.clip(0.5 + d / 0.003, 0, 1)
    return out


rng = np.random.default_rng(0)
foot = np.nonzero(p[tri][:, :, 1].max(1) < 0.17)[0]
e1, e2 = uv[foot, 1] - uv[foot, 0], uv[foot, 2] - uv[foot, 0]
ar = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]) / 2 * S * S
w = np.repeat(foot, np.ceil(ar * 5 + 3).astype(int))
r = rng.random((len(w), 2))
m = r.sum(1) > 1
r[m] = 1 - r[m]
b = np.c_[1 - r.sum(1), r]
q = np.einsum("nk,nkj->nj", b, p[tri[w]])
fn = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
fn /= np.linalg.norm(fn, axis=1, keepdims=True) + 1e-15
n = np.einsum("nk,nkj->nj", b, nr[tri[w]])
n /= np.linalg.norm(n, axis=1, keepdims=True)
u = np.einsum("nk,nkj->nj", b, uv[w])
X, Y = (u[:, 0] * S).astype(int).clip(0, S - 1), ((1 - u[:, 1]) * S).astype(int).clip(0, S - 1)
total = np.zeros((S, S), np.float32)
fill = np.zeros((S, S, 3), np.float32)
rf = np.zeros((S, S), np.float32)
vm = np.zeros(len(p))
for sg in SIGNS:
    a = inside(q, n, sg)
    vm = np.maximum(vm, inside(p, nr, sg))
    i = np.nonzero(a > 0)[0]
    near = np.nonzero((a <= 0) & (cKDTree(q[i][::20]).query(q)[0] < 0.012) & ((n * n[i].mean(0)).sum(1) > 0.3))[0]
    near = near[color[Y[near], X[near]].min(1) > 170][::3]
    # the even white around the sign, going softly from one side to the other
    T = cKDTree(q[near])
    _, j = T.query(q[i], min(400, len(near)), distance_upper_bound=0.05, workers=-1)
    ok = j < len(near)
    j = np.where(ok, j, 0)
    d = np.linalg.norm(q[near][j] - q[i][:, None], axis=2)
    ww = np.exp(-((d / 0.012) ** 2)) * ok + 1e-9 * ok
    ww /= ww.sum(1, keepdims=True)
    f = np.einsum("nk,nkc->nc", ww, color[Y[near], X[near]][j])
    g = (ww * rough[Y[near], X[near]][j]).sum(1)
    np.maximum.at(total, (Y[i], X[i]), a[i].astype(np.float32))
    fill[Y[i], X[i]] = f
    rf[Y[i], X[i]] = g
    print("sign", len(i), "mean white", f.mean(0).round())
# white stains on the black shirt, where his arms touched it in the picture he was made from
pick = np.nonzero((c[:, 1] > 1.0) & (c[:, 1] < 1.42) & (np.abs(c[:, 0]) > 0.09) & (np.arange(len(tri)) < n0))[0]
e1, e2 = uv[pick, 1] - uv[pick, 0], uv[pick, 2] - uv[pick, 0]
ar = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]) / 2 * S * S
w = np.repeat(pick, np.ceil(ar * 4 + 3).astype(int))
r = rng.random((len(w), 2))
m = r.sum(1) > 1
r[m] = 1 - r[m]
b = np.c_[1 - r.sum(1), r]
q = np.einsum("nk,nkj->nj", b, p[tri[w]])
u = np.einsum("nk,nkj->nj", b, uv[w])
X, Y = (u[:, 0] * S).astype(int).clip(0, S - 1), ((1 - u[:, 1]) * S).astype(int).clip(0, S - 1)
trunk = cls[tri[w]].max(1) == 0
light = color[Y, X].max(1) > 36
st = trunk & light
print("stains on the shirt", int(st.sum()), "samples at", q[st].mean(0).round(2))
d = cKDTree(q[st]).query(q)[0]
a = np.clip(1.5 - d / 0.004, 0, 1) * trunk
i = np.nonzero(a > 0)[0]
plain = trunk & ~light & (d < 0.05) & (d > 0.006)
black = np.median(color[Y[plain], X[plain]], 0)
print("black", black)
np.maximum.at(total, (Y[i], X[i]), a[i].astype(np.float32))
fill[Y[i], X[i]] = black
rf[Y[i], X[i]] = np.median(rough[Y[plain], X[plain]])
dark = np.zeros((S, S), bool)
dark[Y[i], X[i]] = True
# under the edge of his shirt: slivers of skin in front and a white line behind, seen only as flickers when he bends
pick = np.nonzero((c[:, 1] > 0.86) & (c[:, 1] < 0.99) & (np.abs(c[:, 0]) < 0.21) & (cls[tri].max(1) < 3) & (np.arange(len(tri)) < n0))[0]
e1, e2 = uv[pick, 1] - uv[pick, 0], uv[pick, 2] - uv[pick, 0]
ar = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]) / 2 * S * S
w = np.repeat(pick, np.ceil(ar * 4 + 3).astype(int))
r = rng.random((len(w), 2))
m = r.sum(1) > 1
r[m] = 1 - r[m]
b = np.c_[1 - r.sum(1), r]
q = np.einsum("nk,nkj->nj", b, p[tri[w]])
u = np.einsum("nk,nkj->nj", b, uv[w])
X, Y = (u[:, 0] * S).astype(int).clip(0, S - 1), ((1 - u[:, 1]) * S).astype(int).clip(0, S - 1)
co = color[Y, X]
top = co.max(1)
skin = (top > 30) & (co[:, 0] - co[:, 2] > 0.28 * top) & (q[:, 2] > 0)
line = (top > 30) & (q[:, 2] < -0.125) & (np.abs(q[:, 0]) < 0.11) & (q[:, 1] > 0.915) & (q[:, 1] < 0.945)
st = skin | line
print("under the edge of the shirt", int(skin.sum()), int(line.sum()), "at", q[skin].mean(0).round(3), (q[skin].max(0) - q[skin].min(0)).round(3))
d = cKDTree(q[st]).query(q)[0]
a = np.clip(2 - d / 0.0008, 0, 1) * ((top < 110) | st)
i = np.nonzero(a > 0)[0]
np.maximum.at(total, (Y[i], X[i]), a[i].astype(np.float32))
fill[Y[i], X[i]] = black
rf[Y[i], X[i]] = 200
dark[Y[i], X[i]] = True
# pixels between the samples and one around
have = total > 0
idx = ndimage.distance_transform_edt(~have, return_distances=False, return_indices=True)
close = ndimage.binary_dilation(have, iterations=1)
total = np.where(close, total[idx[0], idx[1]], 0)
fill = fill[idx[0], idx[1]]
dark = dark[idx[0], idx[1]]
rf = rf[idx[0], idx[1]]
grain = ndimage.gaussian_filter(rng.normal(0, 1, (S, S)), 0.7) * np.where(dark, 0.6, 2.2)
color = color * (1 - total[..., None]) + (fill + grain[..., None]) * total[..., None]
rough = rough * (1 - total) + rf * total
slope[..., :2] = slope[..., :2] * (1 - total[..., None]) + 127.5 * total[..., None]
# and its form
E = np.unique(np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), 1), axis=0)
A = coo_matrix((np.ones(len(E) * 2), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(len(p),) * 2).tocsr()
A = diags(1 / np.asarray(A.sum(1)).ravel()) @ A
old = p.copy()
from scipy.interpolate import RBFInterpolator

for sg in SIGNS[:4]:
    # the side of the shoe goes on evenly from what is around the sign; only in and out: the picture does not slide
    v = inside(old, nr, sg)
    i = np.nonzero(v > 0)[0]
    o = np.nonzero((v <= 0) & (cKDTree(old[i]).query(old)[0] < 0.012) & (nr[:, 0] * np.sign(nr[i, 0].mean()) > 0.6) & (old[:, 1] > 0.034))[0]
    p[i, 0] += v[i] * (RBFInterpolator(old[o][:, 1:], old[o, 0], smoothing=1e-3, neighbors=120)(old[i][:, 1:]) - old[i, 0])
f = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
g = np.zeros_like(p)
for kk in range(3):
    np.add.at(g, tri[:, kk], f)
g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-15
vm = np.where(np.linalg.norm(g, axis=1) > 0.5, vm, 0)
nr = np.where(np.linalg.norm(nr, axis=1, keepdims=True) > 0.5, nr, g + 1e-6)
nr = nr * (1 - vm[:, None]) + g * vm[:, None]
nr /= np.linalg.norm(nr, axis=1, keepdims=True)
print("form moved most mm %.1f, points %d" % (1000 * np.linalg.norm(p - old, axis=1).max(), (vm > 0).sum()))
s["pos"] = p
s["nrm"] = nr
np.savez("step1s.npz", **s)
clean = np.dstack([color, rough, slope[..., :2]]).clip(0, 255)
np.savez("clean.npz", clean=np.round(clean).astype("u1"), uv=uv)
Image.fromarray(np.round(color.clip(0, 255)).astype("u1")).save("clean_color.png")
print("%.0f s" % (time.time() - t00))
