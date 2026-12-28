"""His pictures, for a man without a maker's sign: crumbs of another color on his plain cloth, where his hands hid it in the
picture he was made from, take the color of the cloth around them; his stripes stay.  Under the edge of his shirt and in the
legs of his shorts the colors of two clothes met in teeth, seen when he lifts a leg: they meet in the fold.  Nothing is moved.
->  step1s.npz, clean.npz, clean_color.png"""

import numpy as np
from PIL import Image
from men import CRUMBS, FOLDS
from scipy import ndimage
from scipy.sparse import coo_matrix, csr_matrix
from scipy.sparse.csgraph import breadth_first_order, connected_components, maximum_flow
from scipy.spatial import cKDTree

s = dict(np.load("step1r.npz"))
uv = np.load("uv.npz")["uv"]
p, tri = s["pos"], s["tri"]
n0 = len(tri) - int(s["nwall"].sum())
color = np.asarray(Image.open("orig_0.jpeg").convert("RGB")).astype(np.float32)
rough = np.asarray(Image.open("orig_1.png").convert("RGB"))[..., 1].astype(np.float32)
slope = np.asarray(Image.open("orig_2.png").convert("RGB")).astype(np.float32)
S = color.shape[0]
rng = np.random.default_rng(0)
if CRUMBS:
    low, high, dark, small = CRUMBS
    c = p[tri[:n0]].mean(1)
    region = np.round(np.load("step2.npz")["col"][:, 0] * 15).astype(int)
    pick = np.nonzero((c[:, 1] > low) & (c[:, 1] < high) & (np.load("step2.npz")["cls"][tri[:n0]].max(1) < 3))[0]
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
    light = color[Y, X].max(1) > dark
    g = q[light]
    pairs = cKDTree(g).query_pairs(0.0025, output_type="ndarray")
    n, lab = connected_components(coo_matrix((np.ones(len(pairs)), (pairs[:, 0], pairs[:, 1])), shape=(len(g),) * 2), directed=False)
    lo, hi = np.full((n, 3), 9.0), np.full((n, 3), -9.0)
    np.minimum.at(lo, lab, g)
    np.maximum.at(hi, lab, g)
    size = np.linalg.norm(hi - lo, axis=1)
    crumb = size < small
    for k in np.argsort(-size * crumb)[:12]:
        print("  crumb %.0f mm at" % (1000 * size[k]), ((lo[k] + hi[k]) / 2).round(3))
    st = np.zeros(len(q), bool)
    st[np.nonzero(light)[0][crumb[lab]]] = True
    print("crumbs", int(crumb.sum()), "stay", [(round(float(size[k]), 2), ((lo[k] + hi[k]) / 2).round(2).tolist()) for k in np.nonzero(~crumb)[0]][:16])
    a = np.clip(2 - cKDTree(q[st]).query(q)[0] / 0.0012, 0, 1)
    a[light & ~st] = 0
    i = np.nonzero(a > 0)[0]
    plain = np.nonzero(~light)[0][::4]
    _, j = cKDTree(q[plain]).query(q[i], 24)
    _, near = cKDTree(q[st]).query(q[plain])
    fill_c = np.median(color[Y[plain], X[plain]][j], 1)
    fill_r = np.median(rough[Y[plain], X[plain]][j], 1)
    total = np.zeros((S, S), np.float32)
    fc, fr = np.zeros((S, S, 3), np.float32), np.zeros((S, S), np.float32)
    np.maximum.at(total, (Y[i], X[i]), a[i].astype(np.float32))
    fc[Y[i], X[i]], fr[Y[i], X[i]] = fill_c, fill_r
    have = total > 0
    idx = ndimage.distance_transform_edt(~have, return_distances=False, return_indices=True)
    total = np.where(ndimage.binary_dilation(have, iterations=1), total[idx[0], idx[1]], 0)
    fc, fr = fc[idx[0], idx[1]], fr[idx[0], idx[1]]
    color = color * (1 - total[..., None]) + fc * total[..., None]
    rough = rough * (1 - total) + fr * total
    print("pixels painted", int((total > 0.5).sum()))


def sample(pick, dense):
    """points spread on some triangles: where in the triangle, pixel, triangle"""
    e1, e2 = uv[pick, 1] - uv[pick, 0], uv[pick, 2] - uv[pick, 0]
    ar = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]) / 2 * S * S
    w = np.repeat(pick, np.ceil(ar * dense + 3).astype(int))
    r = rng.random((len(w), 2))
    m = r.sum(1) > 1
    r[m] = 1 - r[m]
    b = np.c_[1 - r.sum(1), r]
    u = np.einsum("nk,nkj->nj", b, uv[w])
    return b, (u[:, 0] * S).astype(int).clip(0, S - 1), ((1 - u[:, 1]) * S).astype(int).clip(0, S - 1), w


# the fold between two clothes: the least cut along what is hollow, as between sleeve and shirt (e_find_cut.py)
s0, z = np.load("step1.npz"), np.load("edges.npz")
P0, T0, E, ea, eb, bend = s0["pos"], s0["tri"], z["E"], z["a"], z["b"], z["bend"]
cen, L = P0[T0].mean(1), np.linalg.norm(P0[E[:, 0]] - P0[E[:, 1]], axis=1)
limb = np.load("step2.npz")["cls"][tri[: len(T0)]].max(1)
for low, high, side, over, under in FOLDS:
    zone = (cen[:, 1] > low - 0.02) & (cen[:, 1] < high + 0.02) & (limb < 3)
    if side:
        zone &= cen[:, 0] * side > 0.012
    ids = np.nonzero(zone)[0]
    at = -np.ones(len(T0), int)
    at[ids] = np.arange(len(ids))
    ok = zone[ea] & zone[eb]
    cap = np.maximum(1, L[ok] * (np.exp(-np.clip(bend[ok], -10, 90) / 14) + 0.01) * 2e6).astype(np.int32)
    i, j, n = at[ea[ok]], at[eb[ok]], len(ids)
    top, down = np.nonzero(cen[ids, 1] > high)[0], np.nonzero(cen[ids, 1] < low)[0]
    if side:
        # above the edge of the shorts the leg goes on inside them: only what is outside of it is cloth
        axis = np.median(P0[T0[ids[down]]].mean(1)[:, [0, 2]], 0)
        far = np.linalg.norm(cen[ids[top]][:, [0, 2]] - axis, axis=1)
        top = top[far > 0.6 * np.median(far)]
    big = np.full(len(top) + len(down), 10**8, np.int32)
    G = csr_matrix((np.r_[cap, cap, big], (np.r_[i, j, np.full(len(top), n), down], np.r_[j, i, top, np.full(len(down), n + 1)])), shape=(n + 2, n + 2))
    left = G - maximum_flow(G, n, n + 1).flow
    left.data[left.data <= 0] = 0
    left.eliminate_zeros()
    cloth = np.zeros(n + 2, bool)
    cloth[breadth_first_order(left, n, return_predecessors=False)] = True
    cut = ok.copy()
    cut[ok] = cloth[i] != cloth[j]
    print("fold %.2f to %.2f side %d: %.2f m long, bent %.0f degrees, at %.3f to %.3f m" % (low, high, side, L[cut].sum(), bend[cut].mean(), *np.quantile(P0[E[cut]][:, :, 1], (0, 1))))
    if not side:
        # the shader shades the shorts under the shirt by these regions (footballer_photo.gdshader)
        t2 = dict(np.load("step2.npz"))
        reg = np.round(t2["col"][:, 0] * 15)
        up, low_ = np.unique(tri[ids[cloth[:n]]]), np.unique(tri[ids[~cloth[:n]]])
        far = up[reg[up] == 6]
        reg[far] = np.where(p[far, 2] > 0, 3, 4)
        reg[low_] = 6
        t2["col"][:, 0] = reg / 15
        np.savez("step2.npz", **t2)
    # the line itself runs smooth through the triangles, not along their teeth
    e = E[ok]
    w = np.where(cloth[:n], 1.0, -1.0)
    f, m = np.zeros(len(P0)), np.zeros(len(P0))
    np.add.at(f, T0[ids], w[:, None])
    np.add.at(m, T0[ids], 1)
    f /= np.maximum(m, 1)
    for _ in range(6):
        g, m = f.copy(), np.ones(len(P0))
        for x, y in (e.T, e.T[::-1]):
            np.add.at(g, x, f[y])
            np.add.at(m, x, 1)
        f = g / m
    b, X, Y, w = sample(ids, 6)
    above = (b * f[T0[w]]).sum(1) > 0
    for part, rule in ((above, over), (~above, under)):
        if rule is None:
            continue
        test, fill, keep = rule
        Yp, Xp = Y[part], X[part]
        c = color[Yp, Xp]
        wrong = test(c)
        if not wrong.any():
            continue
        new = np.median(c[fill(c)], 0)
        i_ = np.nonzero(wrong)[0]
        total = np.zeros((S, S), bool)
        total[Yp[i_], Xp[i_]] = True
        mine = np.zeros((S, S), bool)
        mine[Yp, Xp] = True
        total = ndimage.binary_dilation(ndimage.binary_dilation(total, iterations=1) & mine, iterations=1)
        if keep:
            total &= ~keep(color.reshape(-1, 3)).reshape(S, S)
        color[total] = new
        rough[total] = np.median(rough[Yp, Xp][fill(c)])
        print("   painted %d pixels" % total.sum(), new.round())
np.savez("step1s.npz", **s)
clean = np.dstack([color, rough, slope[..., :2]]).clip(0, 255)
np.savez("clean.npz", clean=np.round(clean).astype("u1"), uv=uv)
Image.fromarray(np.round(color.clip(0, 255)).astype("u1")).save("clean_color.png")
