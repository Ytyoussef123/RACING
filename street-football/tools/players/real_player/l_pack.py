"""Each piece of his picture copied pixel for pixel to a wider one, 8 pixels of its own edge around it, pieces of like
colors together: from afar no color of a neighbor comes over an edge.  l_pack.py 4096 2048 8  ->  uvp.npz, photo.png, relief.png"""

import sys, time, numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.signal import fftconvolve

# How much of the shine of his Meshy file is kept: the file he uses in Mixamo has none, and with all of it his hair and
# his shirt looked like plastic in the sun of a match.
SHINE = 0.5
W, H, B = int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3])
S = 2048
C = 4
t0 = time.time()
z = np.load("clean.npz")
im, uv = z["clean"], z["uv"].copy()
tri = np.load("step1s.npz")["tri"]
key = np.c_[tri.reshape(-1), np.round(uv.reshape(-1, 2) * S * 64).astype(np.int64)]
u, idx = np.unique(key, axis=0, return_inverse=True)
idx = idx.ravel().reshape(-1, 3)
E = np.concatenate([idx[:, [0, 1]], idx[:, [1, 2]]])
nc, lab = connected_components(coo_matrix((np.ones(len(E)), (E[:, 0], E[:, 1])), shape=(len(u),) * 2), directed=False)
fl = lab[idx[:, 0]]
q = np.stack([uv[..., 0] * S, (1 - uv[..., 1]) * S], -1)
order = np.argsort(fl, kind="stable")
start = np.searchsorted(fl[order], np.arange(nc + 1))
P = []
for k in range(nc):
    f = order[start[k] : start[k + 1]]
    t = q[f]
    lo = np.floor(t.reshape(-1, 2).min(0)).astype(int) - 1
    hi = np.ceil(t.reshape(-1, 2).max(0)).astype(int) + 2
    lo = np.maximum(lo, 0)
    hi = np.minimum(hi, S)
    wh = hi - lo
    m = Image.new("L", tuple(int(x) for x in wh), 0)
    d = ImageDraw.Draw(m)
    for a in t - lo - 0.5:
        d.polygon([tuple(x) for x in a], fill=1, outline=1)
    m = np.asarray(m).astype(bool)
    px = im[lo[1] : hi[1], lo[0] : hi[0]]
    edge = m & ~ndimage.binary_erosion(m)
    c = px[edge if edge.any() else m][:, :3].astype(float).mean(0) if m.any() else np.zeros(3)
    P.append(dict(f=f, lo=lo, m=m, px=px, c=c, n=int(m.sum())))
print("pieces", nc, "pixels %.2f M" % (sum(x["n"] for x in P) / 1e6), "%.0f s" % (time.time() - t0))


# white | skin | hair and brown | black
def zone(c):
    top = c.max()
    return 3 if top > 130 else 2 if top > 62 else 1 if top > 19 else 0


for x in P:
    x["z"] = zone(x["c"])
print("by color", np.bincount([x["z"] for x in P]))
gw, gh = W // C, H // C
busy = np.zeros((gh, gw), bool)
out = np.zeros((H, W, im.shape[2]), np.uint8)
have = np.zeros((H, W), bool)


def cells(x):
    h, w = x["m"].shape
    hh, ww = h + 2 * B, w + 2 * B
    hh += -hh % C
    ww += -ww % C
    m = np.zeros((hh, ww), bool)
    m[B : B + h, B : B + w] = x["m"]
    m = ndimage.distance_transform_edt(~m) <= B if B else m
    x["wide"] = m
    return m.reshape(hh // C, C, ww // C, C).any((1, 3))


place = {0: "left", 1: "left", 2: "left", 3: "right"}
fail = 0
for zz in (0, 1, 2, 3):
    front = None
    for x in sorted((x for x in P if x["z"] == zz), key=lambda x: -x["n"]):
        c = cells(x)
        h, w = c.shape
        # where it fits: nothing busy under it
        hit = np.rint(fftconvolve(busy.astype(np.float32), c[::-1, ::-1].astype(np.float32), mode="valid"))
        ys, xs = np.nonzero(hit < 0.5)
        if len(ys) == 0:
            fail += 1
            continue
        i = (xs * gh + ys).argmin() if place[zz] == "left" else (-xs * gh + ys).argmin()
        y, xx = ys[i], xs[i]
        busy[y : y + h, xx : xx + w] |= c
        x["at"] = (xx * C + B, y * C + B)
print("no room for", fail, "busy %.0f %%" % (100 * busy.mean()), "%.0f s" % (time.time() - t0), "columns used", busy.any(0).sum(), "of", gw)
if fail:
    sys.exit(1)
for x in P:
    X, Y = x["at"]
    h, w = x["m"].shape
    j = ndimage.distance_transform_edt(~x["m"], return_distances=False, return_indices=True)
    hh, ww = x["wide"].shape
    big = np.zeros((hh, ww), bool)
    big[B : B + h, B : B + w] = x["m"]
    j = ndimage.distance_transform_edt(~big, return_distances=False, return_indices=True)
    src = x["px"][j[0] - B, j[1] - B]
    m = x["wide"]
    out[Y - B : Y - B + hh, X - B : X - B + ww][m] = src[m]
    have[Y - B : Y - B + hh, X - B : X - B + ww] |= m
    f = x["f"]
    uv[f, :, 0] = (q[f, :, 0] - x["lo"][0] + X) / W
    uv[f, :, 1] = 1 - (q[f, :, 1] - x["lo"][1] + Y) / H
# the free room takes the color of the nearest piece
j = ndimage.distance_transform_edt(~have, return_distances=False, return_indices=True)
out = out[j[0], j[1]]
np.savez("uvp.npz", uv=uv)
Image.fromarray(out[..., :3]).save("photo.png")
rough = np.round(255 - (255.0 - out[..., 3]) * SHINE).astype(np.uint8)
# Does the second number of the slope go up his picture, as the game reads it, or down?  Slopes of a real form fit together:
# how the first one changes going up is how the second one changes going right.  In his file it is the exact opposite (-1.0),
# so it goes down: read as it is, the folds that lie across him looked hollow where they stand out.
first, second = (im[..., k].astype(float) - 127.5 for k in (4, 5))
fit = np.corrcoef(-ndimage.gaussian_filter(first, 1.5, order=(1, 0)).ravel(), ndimage.gaussian_filter(second, 1.5, order=(0, 1)).ravel())[0, 1]
print("the slopes fit together: %.2f" % fit)
up = 255 - out[..., 5] if fit < 0 else out[..., 5]
Image.fromarray(np.dstack([out[..., 4], up, rough])).save("relief.png")
print("%.0f s" % (time.time() - t0))
