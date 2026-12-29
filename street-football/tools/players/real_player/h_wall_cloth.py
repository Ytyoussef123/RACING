"""The walls get black cloth of his own picture.  ->  uv.npz"""

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from men import PLAIN

s = np.load("step1c.npz")
t2 = np.load("step2.npz")
uv = s["uv"].copy()
tri = s["tri"]
n0 = len(tri) - int(s["nwall"].sum())
S = 2048
im = np.asarray(Image.open("orig_0.jpeg").convert("RGB")).astype(int)
reg = np.round(t2["col"][:, 0] * 15).astype(int)
mask = Image.new("L", (S, S), 0)
d = ImageDraw.Draw(mask)
shirt = np.isin(reg[tri[:n0]], (3, 4)).all(1)
for q in uv[:n0][shirt]:
    d.polygon([(x * S, (1 - y) * S) for x, y in q], fill=1)
m = np.asarray(mask).astype(bool)
m = ndimage.binary_erosion(ndimage.binary_closing(m, iterations=1), iterations=2)
dark = im.max(2) < PLAIN
m &= ndimage.binary_opening(dark, iterations=1)
P = s["pos"]
a3 = np.linalg.norm(np.cross(P[tri[:n0, 1]] - P[tri[:n0, 0]], P[tri[:n0, 2]] - P[tri[:n0, 0]]), axis=1).sum() / 2
q = uv[:n0]
u_, v_ = q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]
a2 = np.abs(u_[:, 0] * v_[:, 1] - u_[:, 1] * v_[:, 0]).sum() / 2 * S * S
dens = np.sqrt(a2 / a3)
print("skin %.2f m2, %.0f pixels a meter" % (a3, dens))
start = n0
walls = s["walls"]
at = 0
used = m.copy()
for k, n in enumerate(s["nwall"]):
    w = walls[at : at + n]
    w = w - w.reshape(-1, 2).min(0)
    size = w.reshape(-1, 2).max(0) * dens
    W, H = int(size[0]) + 3, int(size[1]) + 3
    # a free rectangle of W x H in the black
    f = ndimage.uniform_filter(m.astype(np.float32), size=(H, W), mode="constant") > 0.9999
    ys, xs = np.nonzero(f)
    scale = 1
    if len(ys) == 0:
        W2, H2 = W, H
        while len(ys) == 0:
            scale *= 0.92
            W2, H2 = int(W * scale), int(H * scale)
            f = ndimage.uniform_filter(m.astype(np.float32), size=(H2, W2), mode="constant") > 0.9999
            ys, xs = np.nonzero(f)
        W, H = W2, H2
    dist = ndimage.distance_transform_edt(m)
    i = dist[ys, xs].argmax()
    x0, y0 = xs[i] - W // 2 + 1, ys[i] - H // 2 + 1
    px = w * dens * scale
    uv[start + at : start + at + n, :, 0] = (x0 + px[:, :, 0]) / S
    uv[start + at : start + at + n, :, 1] = 1 - (y0 + px[:, :, 1]) / S
    print("wall", k, n, "pixels", W, H, "scale %.2f" % scale, "at", x0, y0, "mean color", im[y0 : y0 + H, x0 : x0 + W].reshape(-1, 3).mean(0).round())
    at += n
np.savez("uv.npz", uv=uv)
