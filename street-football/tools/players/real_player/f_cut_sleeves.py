"""Opens the sleeves along that cut and closes both sides with a wall of cloth, and the armpit with a roof.  ->  step1c.npz"""

import bpy, numpy as np
from mathutils import Vector, geometry
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

TOPS = {"Left": 1.357, "Right": 1.365}
STEP = 0.005
s = np.load("step1.npz")
p, t, uv, nrm = s["pos"], s["tri"].copy(), s["uv"].copy(), s["nrm"]
z = np.load("edges.npz")
E, a, b = z["E"], z["a"], z["b"]
cut = np.load("cut.npz")
cen = p[t].mean(1)
P = [*p]
NR = [*nrm]
origin = list(range(len(p)))
wall = np.zeros(len(p), int).tolist()
TT = []
UU = []
made = []
side_of = []
t0 = t.copy()
arm_face = np.zeros(len(t), int)


def path(ce):
    nb = {}
    for x, y in ce:
        nb.setdefault(x, []).append(y)
        nb.setdefault(y, []).append(x)
    ends = [k for k, v in nb.items() if len(v) == 1]
    assert len(ends) == 2, (len(ends), len(nb))
    st = max(ends, key=lambda q: p[q, 2])
    out = [st]
    prev = None
    while True:
        nx = [q for q in nb[out[-1]] if q != prev]
        if not nx:
            break
        prev = out[-1]
        out.append(nx[0])
    return out


for sd, sg, c in (("Left", 1, 3), ("Right", -1, 4)):
    TOP = TOPS[sd]
    fa = cut[sd + "_f"].copy()
    zone = (p[t0][:, :, 1].min(1) < TOP) & (cen[:, 1] > 0.6) & (cen[:, 0] * sg > 0.02)
    ok = zone[a] & zone[b]
    for _ in range(3):
        for want in (True, False):
            m = zone & (fa == want)
            e = ok & m[a] & m[b]
            nc, lab = connected_components(coo_matrix((np.ones(e.sum()), (a[e], b[e])), shape=(len(t),) * 2), directed=False)
            size = np.bincount(lab[m], minlength=nc)
            big = size.argmax() if want else None
            # small islands go to the other side
            bad = m & (size[lab] < 300)
            fa[bad] = not want
    cm = ok & (fa[a] != fa[b])
    ce = E[cm]
    _, lab = connected_components(coo_matrix((np.ones(len(ce)), (ce[:, 0], ce[:, 1])), shape=(len(p),) * 2), directed=False)
    vs, cn = np.unique(ce, return_counts=True)
    mainl = lab[vs[cn == 1][0]]
    loops = [ce[lab[ce[:, 0]] == l] for l in np.unique(lab[ce[:, 0]]) if l != mainl]
    ce = ce[lab[ce[:, 0]] == mainl]
    way = path(ce)
    print(sd, len(ce), "edges, path", len(way), p[way[0]].round(3), p[way[-1]].round(3))
    # the arm side gets its own points along the way (not the two ends)
    mid = way[1:-1] + sorted({v for l in loops for v in l.ravel()})
    new = {v: len(P) + i for i, v in enumerate(mid)}
    for v in mid:
        P.append(p[v].copy())
        NR.append(nrm[v].copy())
        origin.append(v)
        wall.append(0)
    tf = t[fa]
    t[fa] = np.vectorize(lambda x: new.get(x, x))(tf)
    arm_face[fa] = c
    # small tubes in the crease: each end closed with a fan
    for l in loops:
        for k in range(2):
            q = [[new[x] if k else x for x in e] for e in l.tolist()]
            ce_ = np.mean([P[i] for e in q for i in e], 0)
            i = len(P)
            P.append(ce_)
            NR.append(np.zeros(3))
            origin.append(-1)
            wall.append(2 if k else 1)
            ft = []
            have = {(f[j], f[(j + 1) % 3]) for f in t.tolist() for j in range(3)} if k == 0 or True else None
            for x, y in q:
                ft.append([y, x, i] if (x, y) in have else [x, y, i])
            ft = np.array(ft)
            TT.append(ft)
            UU.append(np.array([P[j] for j in ft.ravel()])[:, [2, 1]].reshape(-1, 3, 2) - ce_[[2, 1]] + 0.02)
            made.append((sd, "tube " + ("sleeve" if k else "shirt"), len(ft)))
            side_of.append(c if k else 0)
        print("tube", len(l))
    # the roof of the armpit: from the back end to the front end, a little arched
    A, B = p[way[-1]], p[way[0]]
    n = int(np.ceil(np.linalg.norm(A - B) / STEP))
    u = np.linspace(0, 1, n + 1)[1:-1]
    roof = A + (B - A) * u[:, None] + np.array([0, 0.016, 0]) * np.sin(np.pi * u)[:, None]
    ri = list(range(len(P), len(P) + len(roof)))
    for r in roof:
        P.append(r)
        NR.append(np.zeros(3))
        origin.append(-1)
        wall.append(9)
    for k, side in enumerate(("shirt", "sleeve")):
        ring = [way[0]] + ([new[v] for v in way[1:-1]] if k else way[1:-1]) + [way[-1]] + ri
        Q = np.array([P[i] for i in ring])
        # the ring laid flat (z, y), its small folds smoothed until it no longer crosses itself
        F2 = Q[:, [2, 1]].copy()
        for tries in range(200):
            r = geometry.delaunay_2d_cdt([Vector(x) for x in F2], [(i, (i + 1) % len(Q)) for i in range(len(Q))], [list(range(len(Q)))], 1, 1e-9)
            if len(r[0]) == len(Q):
                break
            F2 = 0.5 * F2 + 0.25 * (np.roll(F2, 1, 0) + np.roll(F2, -1, 0))
        print(sd, side, "ring", len(Q), "smoothed", tries, "most moved mm %.1f" % (1000 * np.linalg.norm(F2 - Q[:, [2, 1]], axis=1).max()))
        flat = [Vector(x) for x in F2]
        g = np.stack(np.meshgrid(np.arange(Q[:, 2].min(), Q[:, 2].max(), STEP), np.arange(Q[:, 1].min(), Q[:, 1].max(), STEP * 0.87)), -1)
        g[1::2, :, 0] += STEP / 2
        g = g.reshape(-1, 2)
        # inside the ring, not too near it
        from matplotlib.path import Path as MP

        poly = MP(F2)
        g = g[poly.contains_points(g)]
        g = g[cKDTree(F2).query(g)[0] > STEP * 0.6]
        co = flat + [Vector(x) for x in g]
        m = len(ring)
        r = geometry.delaunay_2d_cdt(co, [(i, (i + 1) % m) for i in range(m)], [list(range(m))], 1, 1e-7)
        vo, ed, fo, ov, oe, of = r
        assert len(vo) == len(co), (len(vo), len(co))
        back = [x[0] for x in ov]
        idx = ring + list(range(len(P), len(P) + len(g)))
        # how far out: smooth from the ring, a hair away from the other wall
        tri2 = np.array([[back[i] for i in f] for f in fo])
        nn = len(co)
        ee = np.unique(np.sort(np.concatenate([tri2[:, [0, 1]], tri2[:, [1, 2]], tri2[:, [2, 0]]]), 1), axis=0)
        x = np.r_[Q[:, 0], np.full(len(g), Q[:, 0].mean())]
        adj = coo_matrix((np.ones(len(ee) * 2), (np.r_[ee[:, 0], ee[:, 1]], np.r_[ee[:, 1], ee[:, 0]])), shape=(nn, nn)).tocsr()
        dg = np.asarray(adj.sum(1)).ravel()
        for _ in range(3000):
            x[m:] = ((adj @ x) / dg)[m:]
        far = cKDTree(F2).query(g)[0]
        x[m:] += sg * (0.004 if k else -0.004) * np.clip(far / 0.02, 0, 1)
        for (gz, gy), gx in zip(g, x[m:]):
            P.append(np.array([gx, gy, gz]))
            NR.append(np.zeros(3))
            origin.append(-1)
            wall.append(2 if k else 1)
        ft = np.array(idx)[tri2]
        q = np.array([P[i] for i in ft.ravel()]).reshape(-1, 3, 3)
        nx = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])[:, 0]
        out = sg * (-1 if k else 1)
        ft = ft if (nx * out).sum() > 0 else ft[:, ::-1]
        TT.append(ft)
        made.append((sd, side, len(ft)))
        side_of.append(c if k else 0)
        # its picture: laid flat, in meters (z, y) - placed on black cloth later
        UU.append(np.array([P[i] for i in ft.ravel()])[:, [2, 1]].reshape(-1, 3, 2) - np.array([Q[:, 2].min(), Q[:, 1].min()]))
P = np.array(P)
NR = np.array(NR)
origin = np.array(origin)
wall = np.array(wall)
print(made)
# normals: cloth of the walls from the surface, joined softly at the way
T = np.concatenate([t, *TT])
f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
g = np.zeros_like(P)
for k in range(3):
    np.add.at(g, T[:, k], f)
g /= np.maximum(1e-12, np.linalg.norm(g, axis=1, keepdims=True))
touched = np.unique(np.concatenate(TT))
NR[touched] = g[touched]
np.savez(
    "step1c.npz",
    pos=P,
    tri=T,
    uv=np.concatenate([uv, *[np.full(u.shape, np.nan) for u in UU]]),
    walls=np.concatenate(UU),
    nwall=[len(x) for x in TT],
    nrm=NR,
    origin=origin,
    wall=wall,
    zone_face=np.r_[
        ((p[t0][:, :, 1].min(1) < np.where(cen[:, 0] > 0, TOPS["Left"], TOPS["Right"])) & (cen[:, 1] > 1.0) & (np.abs(cen[:, 0]) > 0.02)).astype(int),
        np.ones(sum(len(x) for x in TT), int),
    ],
    arm_face=np.r_[arm_face, np.repeat(side_of, [len(x) for x in TT])],
)
print("points", len(p), "->", len(P), "triangles", len(s["tri"]), "->", len(T))

e = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
u, c1 = np.unique(np.sort(e, 1), axis=0, return_counts=True)
w, c2 = np.unique(e, axis=0, return_counts=True)
m = u[c1 != 2]
print("edges without two faces", len(m), "(before: the hand)", "same way twice", (c2 > 1).sum(), P[m].mean(1)[:40].round(2).tolist())
