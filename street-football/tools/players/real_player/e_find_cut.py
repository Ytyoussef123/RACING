"""In his file the sleeves are one skin with the sides of the shirt, up to the armpit: with the arms up they stretched like
wings. The least cut along the crease sets each sleeve free.  ->  cut.npz"""

import numpy as np
from scipy.sparse import coo_matrix, csr_matrix
from scipy.sparse.csgraph import maximum_flow, breadth_first_order, connected_components, shortest_path

# how high the cut goes on each side: his armpits (m)
TOPS = {"Left": 1.357, "Right": 1.365}
s = np.load("step1.npz")
p, t, uv, nrm, W = s["pos"], s["tri"].copy(), s["uv"].copy(), s["nrm"], s["W"].astype(float)
z = np.load("edges.npz")
E, a, b, bend = z["E"], z["a"], z["b"], z["bend"]
names = [str(x).split(":")[-1] for x in s["groups"]]
W /= W.sum(1, keepdims=True)
L = np.linalg.norm(p[E[:, 0]] - p[E[:, 1]], axis=1)
cen = p[t].mean(1)
arm_of = {sd: W[:, [i for i, n in enumerate(names) if n.startswith(sd) and any(q in n for q in ("Arm", "Hand"))]].sum(1) for sd in ("Left", "Right")}
new_p = [p]
new_n = [nrm]
new_t = []
new_uv = []
kind = np.zeros(len(p), int)
count = len(p)
label = np.zeros(len(p), int)  # 3 left arm, 4 right arm, 0 the rest: as asked by the cut
info = {}
for sd, sg, c in (("Left", 1, 3), ("Right", -1, 4)):
    TOP = TOPS[sd]
    A = arm_of[sd][t].mean(1)
    zone = (p[t][:, :, 1].max(1) < TOP + 0.0) & (cen[:, 1] > 0.6) & (cen[:, 0] * sg > 0.02)
    zone = (p[t][:, :, 1].min(1) < TOP) & (cen[:, 1] > 0.6) & (cen[:, 0] * sg > 0.02)
    ids = np.nonzero(zone)[0]
    at = -np.ones(len(t), int)
    at[ids] = np.arange(len(ids))
    n = len(ids)
    ok = zone[a] & zone[b]
    cap = np.maximum(1, (L[ok] * (np.exp(-np.clip(bend[ok], -10, 90) / 18) + 0.02) * 2e6)).astype(np.int32)
    i, j = at[a[ok]], at[b[ok]]
    S, T = n, n + 1
    big = 10**8
    src = np.nonzero((A[ids] > 0.95) & (cen[ids, 0] * sg > 0.21))[0]
    dst = np.nonzero((A[ids] < 0.02) & (cen[ids, 0] * sg < 0.125))[0]
    r = np.r_[i, j, np.full(len(src), S), dst]
    q = np.r_[j, i, src, np.full(len(dst), T)]
    v = np.r_[cap, cap, np.full(len(src), big, np.int32), np.full(len(dst), big, np.int32)].astype(np.int32)
    G = csr_matrix((v, (r, q)), shape=(n + 2, n + 2))
    f = maximum_flow(G, S, T)
    left = G - f.flow
    left.data[left.data <= 0] = 0
    left.eliminate_zeros()
    seen = breadth_first_order(left, S, return_predecessors=False)
    is_arm = np.zeros(n + 2, bool)
    is_arm[seen] = True
    face_arm = np.zeros(len(t), bool)
    face_arm[ids] = is_arm[:n]
    cutm = ok & (face_arm[a] != face_arm[b])
    ce = E[cutm]
    print(
        sd,
        "cut length %.3f m, edges %d, mean bend %.0f" % (L[cutm].sum(), len(ce), bend[cutm].mean()),
        "low",
        p[ce][:, :, 1].min().round(3),
        "high",
        p[ce][:, :, 1].max().round(3),
    )
    vs, cn = np.unique(ce, return_counts=True)
    nc, lab = connected_components(coo_matrix((np.ones(len(ce)), (ce[:, 0], ce[:, 1])), shape=(len(p),) * 2), directed=False)
    parts = [np.nonzero(lab == l)[0] for l in np.unique(lab[vs])]
    print("  pieces", [(len(x), int((cn[np.isin(vs, x)] == 1).sum()), p[x].mean(0).round(3).tolist()) for x in parts], "crossings", (cn > 2).sum())
    info[sd] = (ce, face_arm)
np.savez("cut.npz", **{sd + "_e": info[sd][0] for sd in info}, **{sd + "_f": info[sd][1] for sd in info})
