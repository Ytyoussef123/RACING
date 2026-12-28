"""Lays the pictures of the user's men (man_N.glb) flat again in big pieces, and bakes them from his model file.

Until 2026-12-28 the body of a man was cut into 1400 to 2700 little pieces on his pictures. Seen from the camera of a
match the phone reads a small copy of the picture, where the colors of neighbour pieces are mixed: white trims in pieces,
a dark face, no folds. Here the pieces are big (about 60 hold 90 % of him). His points, his bones and his weights do not
change; fewer points are doubled at the seams, so he costs the phone a little less.

  python3 -m pip install xatlas trimesh embreex numpy scipy pillow
  python3 -B tools/players/sharp_pictures.py <original.glb> <N> [out folder]          (from street-football/, last tool of all)

man_N_photo.png: the colors he had (the corrections of the other tools are in them), laid on the new pieces.
man_N_relief.png: r, g the slope of the full model (along the way his picture goes on each triangle: the same as in
footballer_photo.gdshader, never from the tangents of the file), b how rough it is there (his model file has it: cloth 0.6, hair 0.5,
skin 0.55, chain 0.2), which gives the folds and the curls their shine back.
"""
import os
import sys
import time

import numpy as np
import xatlas
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import body_parts  # noqa: E402
import shirt_hem as hem  # noqa: E402
from flesh import Glb, short  # noqa: E402
from true_edges import raster  # noqa: E402

FROM = os.environ.get("BODIES", hem.BODIES)
SIZE = 2048
GAP = 8  # pixels between two pieces
SOFT = 120  # rounds of smoothing of the shape that is laid flat (not of the body): fewer, bigger pieces
FACE, HAIR, INSIDE = 1.7, 0.8, 0.4  # how much bigger than the rest of him these are on the pictures
FACE_TILT = np.radians(40)  # the steepest slope on the picture of a face
LINES = (1,)  # men whose shirt has thin lines of another color
BLACK_SHIRTS = (0,)  # men with a plain black shirt and no tattoo: what is not black on it, or black on the arm, is a stain
ARM = 1.02, 1.235, .17  # meters: his arms under the sleeves, above the bracelet: from, to, from the middle
EYE, NEAR = .025, .014  # meters: from how far outside he is looked at, how far from the light body the full one may be
COVER = .045  # meters: cloth closer than this to other cloth is under his arm
LUMP_EDGE, LUMP_ROUGH = 7, 178  # how softly (pixels) the plain cloth under his arm begins, how rough it is (0..255)
START = time.time()


def say(*what):
    print("%5.0f s" % (time.time() - START), *what, flush=True)


def unit(a):
    return a / np.maximum(1e-12, np.linalg.norm(a, axis=-1, keepdims=True))


def pieces(tri, count):
    links = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]]])
    return connected_components(coo_matrix((np.ones(len(links)), (links[:, 0], links[:, 1])), (count, count)), directed=False)


def as_on_the_body(flat, idx, body, piece, count, rounds=12):
    """The flat pieces were made from a calmer shape: an edge that stands out (a trim, a hem) got no room there. Each triangle
    gets its own size and form back as far as its neighbours let it (as rigid as possible). A piece that would fold over
    itself keeps its first form."""
    e1, e2 = body[:, 1] - body[:, 0], body[:, 2] - body[:, 0]
    long = np.linalg.norm(e1, axis=1) + 1e-12
    x = (e1 * e2).sum(1) / long
    y = np.sqrt(np.maximum(1e-14, (e2 * e2).sum(1) - x * x))
    turned = lambda uv: ((uv[idx[:, 1]] - uv[idx[:, 0]])[:, 0] * (uv[idx[:, 2]] - uv[idx[:, 0]])[:, 1] - (uv[idx[:, 1]] - uv[idx[:, 0]])[:, 1] * (uv[idx[:, 2]] - uv[idx[:, 0]])[:, 0])
    hand = np.sign(np.bincount(piece, turned(flat), count))[piece]
    rest = np.stack([np.zeros((len(x), 2)), np.stack([long, np.zeros_like(x)], 1), np.stack([x, y * np.where(hand < 0, -1, 1)], 1)], 1)
    size = np.sqrt(np.bincount(piece, long * y, count) / np.maximum(1e-9, np.bincount(piece, np.abs(turned(flat)), count)))
    start = np.zeros_like(flat)
    start[idx] = flat[idx] * size[piece][:, None, None]
    # Cotangent weights of the triangles as they are on the body.
    weight = np.zeros((len(idx), 3))
    for k in range(3):
        a, b = rest[:, (k + 1) % 3] - rest[:, k], rest[:, (k + 2) % 3] - rest[:, k]
        weight[:, k] = np.clip((a * b).sum(1) / np.maximum(1e-12, np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0])), .05, 20)  # across from edge k+1, k+2
    n = len(flat)
    i = np.concatenate([idx[:, (k + 1) % 3] for k in range(3)])
    j = np.concatenate([idx[:, (k + 2) % 3] for k in range(3)])
    w = np.concatenate([weight[:, k] for k in range(3)])
    system = coo_matrix((np.r_[w, w, -w, -w], (np.r_[i, j, i, j], np.r_[i, j, j, i])), (n, n)).tocsc() + diags(np.full(n, 1e-6))
    solve = splu(system.tocsc())
    out = start.copy()
    best, bad = start.copy(), np.ones(count, bool)
    for _ in range(rounds):
        # The turn of each triangle that fits best, then all of them together.
        move = np.zeros((len(idx), 2, 2))
        for k in range(3):
            a, b = (k + 1) % 3, (k + 2) % 3
            move += weight[:, k, None, None] * np.einsum("ni,nj->nij", out[idx[:, a]] - out[idx[:, b]], rest[:, a] - rest[:, b])
        angle = np.arctan2(move[:, 1, 0] - move[:, 0, 1], move[:, 0, 0] + move[:, 1, 1])
        c, d = np.cos(angle), np.sin(angle)
        turn = np.stack([np.stack([c, -d], 1), np.stack([d, c], 1)], 1)
        right = 1e-6 * start
        for k in range(3):
            a, b = (k + 1) % 3, (k + 2) % 3
            pull = weight[:, k, None] * np.einsum("nij,nj->ni", turn, rest[:, a] - rest[:, b])
            np.add.at(right, idx[:, a], pull)
            np.add.at(right, idx[:, b], -pull)
        out = np.stack([solve.solve(right[:, 0]), solve.solve(right[:, 1])], 1)
        flipped = np.bincount(piece, turned(out) * hand <= 0, count) > 0
        good = ~flipped & ~folds(out, idx, piece, count)
        now = good[piece]
        best[idx[now]] = out[idx[now]]
        bad &= ~good
    say("%d of %d pieces laid as on the body" % ((~bad).sum(), count))
    return best


def folds(flat, idx, piece, count):
    """Which pieces lie over themselves: more pixels in their triangles than on the picture."""
    out = np.zeros(count, bool)
    grid = .0012
    order = np.argsort(piece)
    for k, part in enumerate(np.split(order, np.cumsum(np.bincount(piece, minlength=count))[:-1])):
        corner = flat[idx[part]] / grid
        corner = corner - corner.reshape(-1, 2).min(0)
        side = int(corner.max()) + 2
        times = np.zeros((side, side), np.uint8)
        a, b, c = corner[:, 0], corner[:, 1], corner[:, 2]
        for a, b, c in corner:
            low, high = np.floor(np.minimum(np.minimum(a, b), c)).astype(int), np.ceil(np.maximum(np.maximum(a, b), c)).astype(int)
            x, y = np.meshgrid(np.arange(low[0], high[0] + 1), np.arange(low[1], high[1] + 1))
            det = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            if abs(det) < 1e-9:
                continue
            u = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / det
            v = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / det
            times[y, x] += (u > .02) & (v > .02) & (u + v < .98)
        out[k] = (times > 1).sum() > 2
    return out


def lay_flat(pos, tri, detail):
    """New places on the picture: (corner -> (triangles, 3, 2) in 0..1), and the piece of each triangle.
    `detail`: how much bigger each triangle should be."""
    _, first, same = np.unique(np.round(pos * 2e4), axis=0, return_index=True, return_inverse=True)
    t, p = same.ravel()[tri], pos[first]
    m = len(p)
    links = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    links = np.unique(np.sort(links, 1), axis=0)
    net = coo_matrix((np.ones(2 * len(links)), (np.r_[links[:, 0], links[:, 1]], np.r_[links[:, 1], links[:, 0]])), (m, m)).tocsr()
    net = diags(1 / np.maximum(1, np.asarray(net.sum(1)).ravel())) @ net
    calm = p.copy()
    for _ in range(SOFT):
        calm = calm + .5 * (net @ calm - calm)
        calm = calm - .52 * (net @ calm - calm)
    facing = np.cross(calm[t[:, 1]] - calm[t[:, 0]], calm[t[:, 2]] - calm[t[:, 0]])
    out = np.zeros_like(calm)
    for k in range(3):
        np.add.at(out, t[:, k], facing)
    atlas = xatlas.Atlas()
    atlas.add_mesh(calm.astype("f4"), t.astype("u4"), unit(out).astype("f4"))
    chart, pack = xatlas.ChartOptions(), xatlas.PackOptions()
    chart.max_cost, chart.normal_deviation_weight, chart.normal_seam_weight = 40, .2, .5
    chart.max_iterations, chart.straightness_weight, chart.roundness_weight = 4, 3, .01
    pack.resolution = SIZE
    atlas.generate(chart, pack)
    _, idx, flat = atlas[0]
    idx = idx.astype(int)
    count, piece = pieces(idx, len(flat))
    piece = piece[idx[:, 0]]
    # Each piece as big as it is on the body, times the detail of its triangles.
    area = np.linalg.norm(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]), axis=1) / 2
    flat = as_on_the_body(flat.astype(float) * [atlas.width, atlas.height], idx, p[t], piece, count)
    corner = flat[idx]
    for again in range(4):
        a, b = corner[:, 1] - corner[:, 0], corner[:, 2] - corner[:, 0]
        wide = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]) / 2
        wanted = np.sqrt(np.bincount(piece, area * detail ** 2, count) / np.maximum(1e-12, np.bincount(piece, wide, count)))
        scaled = np.zeros((idx.max() + 1, 2))
        scaled[idx] = corner * wanted[piece][:, None, None]
        done, density, used = packed(scaled, idx)
        around = lambda c: (c[:, 1] - c[:, 0])[:, 0] * (c[:, 2] - c[:, 0])[:, 1] - (c[:, 1] - c[:, 0])[:, 1] * (c[:, 2] - c[:, 0])[:, 0]
        hand = np.sign(np.bincount(piece, around(scaled[idx]), count))[piece]
        # The packer leaves out a triangle that lies on its back.
        lost = np.abs(np.abs(around(done)) * SIZE * SIZE - np.abs(around(scaled[idx])) * density ** 2) > .2 * np.abs(around(scaled[idx])) * density ** 2 + .5
        wrong = crooked(done, area * detail ** 2) | (np.sign(around(scaled[idx])) == -hand) | lost
        say("%d pieces, %.0f pixels a meter, %.0f %% of the picture used, %d triangles over others or squeezed" % (count, density, 100 * used, wrong.sum()))
        if not wrong.any() or again == 3:
            return done, piece
        # A triangle that lies over another one, or has no room, gets a piece of its own, as it is on the body.
        k = np.nonzero(wrong)[0]
        e1, e2 = p[t[k, 1]] - p[t[k, 0]], p[t[k, 2]] - p[t[k, 0]]
        long = np.linalg.norm(e1, axis=1) + 1e-9
        x = (e1 * e2).sum(1) / long
        corner = corner.copy()
        corner[k] = np.stack([np.zeros((len(k), 2)), np.stack([long, np.zeros(len(k))], 1), np.stack([x, np.sqrt(np.maximum(1e-12, (e2 * e2).sum(1) - x * x))], 1)], 1)
        # Each at a place of its own: the packer takes for one piece what has a point in common.
        corner[k] += np.stack([10.0 * (again + 1) + np.arange(len(k)) * .37, np.full(len(k), 10.0 * (again + 1))], 1)[:, None]
        idx = idx.copy()
        idx[k] = idx.max() + 1 + np.arange(3 * len(k)).reshape(-1, 3)
        piece = piece.copy()
        piece[k] = count + np.arange(len(k))
        count += len(k)


def packed(flat, idx):
    """All the pieces side by side on one picture, as big as they can be: corners (0..1), pixels a meter, share used."""
    low, high, best = 200.0, 1600.0, None
    while high - low > 8:
        density = (low + high) / 2
        atlas = xatlas.Atlas()
        atlas.add_uv_mesh((flat * 1000).astype("f4"), idx.astype("u4"))
        pack = xatlas.PackOptions()
        pack.resolution, pack.padding, pack.bilinear, pack.texels_per_unit = SIZE, GAP, True, density / 1000
        atlas.generate(xatlas.ChartOptions(), pack)
        if atlas.atlas_count == 1 and max(atlas.width, atlas.height) <= SIZE:
            low, best = density, (atlas[0], atlas.width, atlas.height, atlas.utilization)
        else:
            high = density
    (_, idx, out), width, height, used = best
    return out[idx.astype(int)].astype(float) * [width / SIZE, height / SIZE], low, used


def crooked(corner, area):
    """Which triangles share their pixels with another one, or have far less room than the others for their size."""
    last, _ = raster(corner * SIZE - .5, SIZE)
    first, _ = raster(corner[::-1] * SIZE - .5, SIZE)
    first = np.where(first >= 0, len(corner) - 1 - first, -1)
    both = last != first
    shared = np.bincount(last[both], minlength=len(corner)) + np.bincount(first[both], minlength=len(corner))
    a, b = corner[:, 1] - corner[:, 0], corner[:, 2] - corner[:, 0]
    room = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]) / 2 * SIZE * SIZE
    ratio = room / np.maximum(1e-12, area)
    usual = np.median(ratio)
    return ((shared > 3) & (shared > .08 * room)) | ((ratio < .12 * usual) & (area * usual > 12))


def picture_of(glb, which):
    import io
    doc = glb.doc
    material = doc["materials"][doc["meshes"][0]["primitives"][0]["material"]]
    info = material["pbrMetallicRoughness"].get(which) or material.get(which)
    view = doc["bufferViews"][doc["images"][doc["textures"][info["index"]]["source"]]["bufferView"]]
    start = view.get("byteOffset", 0)
    return np.asarray(Image.open(io.BytesIO(glb.bin[start:start + view["byteLength"]])).convert("RGB")).astype(np.float32)


def sample(picture, uv):
    """Between the four nearest pixels."""
    h, w = picture.shape[:2]
    x, y = uv[:, 0] * w - .5, uv[:, 1] * h - .5
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - x0)[:, None], (y - y0)[:, None]
    at = lambda i, j: picture[np.clip(y0 + j, 0, h - 1), np.clip(x0 + i, 0, w - 1)]
    return (at(0, 0) * (1 - fx) + at(1, 0) * fx) * (1 - fy) + (at(0, 1) * (1 - fx) + at(1, 1) * fx) * fy


def on_model(at, way, pos, tri, facing, near=10):
    """The place of the full model nearest to each point `at` that looks the same way: triangle, shares, distance."""
    middle = pos[tri].mean(1)
    tree = cKDTree(middle)
    tri_out, share_out, far_out = np.zeros(len(at), int), np.zeros((len(at), 3), np.float32), np.zeros(len(at), np.float32)
    for start in range(0, len(at), 200000):
        part = slice(start, start + 200000)
        p, w = at[part], way[part]
        k = tree.query(p, near, workers=-1)[1]
        a, b, c = (pos[tri[k, j]] for j in range(3))
        e1, e2, d = b - a, c - a, p[:, None] - a
        aa, ab, bb = (e1 * e1).sum(-1), (e1 * e2).sum(-1), (e2 * e2).sum(-1)
        pa, pb = (d * e1).sum(-1), (d * e2).sum(-1)
        det = aa * bb - ab * ab + 1e-20
        v, u = np.clip((bb * pa - ab * pb) / det, 0, 1), np.clip((aa * pb - ab * pa) / det, 0, 1)
        over = np.maximum(1, v + u)
        v, u = v / over, u / over
        spot = a + e1 * v[..., None] + e2 * u[..., None]
        far = np.linalg.norm(p[:, None] - spot, axis=-1)
        # The other side of a sleeve, or an arm that touches the shirt, looks another way.
        far = far + .02 * np.clip(.35 - (facing[k] * w[:, None]).sum(-1), 0, 1.35)
        best = far.argmin(1)
        r = np.arange(len(p))
        tri_out[part], far_out[part] = k[r, best], far[r, best]
        share_out[part] = np.stack([1 - v[r, best] - u[r, best], v[r, best], u[r, best]], 1)
    return tri_out, share_out, far_out


def seen_from_outside(at, way, pos, tri, facing):
    """What somebody who looks at him from outside sees at each point: triangle (-1: nothing), shares. `way` turns softly
    from one triangle to the next, so that a trim that stands out stays one line."""
    from trimesh.ray.ray_pyembree import RayMeshIntersector
    import trimesh
    eye = RayMeshIntersector(trimesh.Trimesh(pos, tri, process=False), scale_to_box=False)
    face, ray, spot = eye.intersects_id(at + way * EYE, -way, multiple_hits=True, max_hits=8, return_locations=True)
    out = ((spot - at[ray]) * way[ray]).sum(1)
    ok = ((facing[face] * way[ray]).sum(1) > .1) & (np.abs(out) < NEAR)
    face, ray, spot, out = face[ok], ray[ok], spot[ok], out[ok]
    order = np.argsort(out)
    best = np.full(len(at), -1)
    best[ray[order]] = order  # the last one written is the furthest out
    found = best >= 0
    k = np.full(len(at), -1)
    k[found] = face[best[found]]
    share = np.zeros((len(at), 3))
    a, b, c = (pos[tri[k[found], j]] for j in range(3))
    e1, e2, d = b - a, c - a, spot[best[found]] - a
    aa, ab, bb, pa, pb = (e1 * e1).sum(1), (e1 * e2).sum(1), (e2 * e2).sum(1), (d * e1).sum(1), (d * e2).sum(1)
    det = aa * bb - ab * ab + 1e-20
    v, u = (bb * pa - ab * pb) / det, (aa * pb - ab * pa) / det
    share[found] = np.clip(np.stack([1 - v - u, v, u], 1), 0, 1)
    return k, share


def covered(at, way, pos, tri):
    """0..1: how much of what he sees around him is another part of his clothes, close by. Under his arms sleeve and shirt
    are one crumpled lump in the model file."""
    from trimesh.ray.ray_pyembree import RayMeshIntersector
    import trimesh
    eye = RayMeshIntersector(trimesh.Trimesh(pos, tri, process=False), scale_to_box=False)
    side = unit(np.cross(way, np.where(np.abs(way[:, 1:2]) < .9, [[0, 1, 0]], [[1, 0, 0]])))
    other = np.cross(way, side)
    seen = np.zeros(len(at))
    looks = [(0, 0)] + [(np.radians(50), t) for t in np.arange(6) * np.pi / 3]
    for tilt, turn in looks:
        look = way * np.cos(tilt) + (side * np.cos(turn) + other * np.sin(turn)) * np.sin(tilt)
        start = at + way * .004
        hit, ray, spot = eye.intersects_id(start, look, multiple_hits=False, return_locations=True)
        seen[ray[((spot - start[ray]) * look[ray]).sum(1) < COVER]] += 1
    return seen / len(looks)


def soft_ways(pos, nrm, tri, rounds=12):
    """The way out of the skin at each point, without the angles of its triangles."""
    _, first, same = np.unique(np.round(pos * 2e4), axis=0, return_index=True, return_inverse=True)
    t, m = same.ravel()[tri], len(first)
    links = np.unique(np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0)
    net = coo_matrix((np.ones(2 * len(links)), (np.r_[links[:, 0], links[:, 1]], np.r_[links[:, 1], links[:, 0]])), (m, m)).tocsr()
    way = np.zeros((m, 3))
    np.add.at(way, same.ravel(), nrm)
    way = unit(way)
    for _ in range(rounds):
        way = unit(way + net @ way * .5)
    return way[same.ravel()]


def tuck_under(pos, tri, level, arm, hem_tri):
    """What he wears under the hanging edge of his shirt stays under it: a few points of it came through."""
    way = lambda p: np.arctan2(p[:, 0], p[:, 2])
    edge = pos[np.unique(hem_tri)]
    low, top = edge[:, 1].min(), edge[:, 1].max()
    rest = np.unique(tri)
    rest = rest[(pos[rest, 1] > low - .01) & (pos[rest, 1] < top) & (np.abs(pos[rest, 0]) < .26) & ~arm[rest]]
    # The outside of the edge, as seen from around him: the furthest point of it in each direction and at each height.
    a, b = pos[hem_tri].mean(1), pos[hem_tri]
    points = np.concatenate([a] + [(b[:, i] + b[:, (i + 1) % 3]) / 2 for i in range(3)] + [b[:, i] for i in range(3)])
    angles, heights = way(points), points[:, 1]
    far = np.hypot(points[:, 0], points[:, 2])
    wrapped = np.concatenate([np.stack([angles + turn, heights * 4], 1) for turn in (-2 * np.pi, 0, 2 * np.pi)])
    distance, near = cKDTree(wrapped).query(np.stack([way(pos[rest]), pos[rest, 1] * 4], 1), 6)
    there = np.tile(far, 3)[near].max(1)
    bottom = np.tile(heights, 3)[cKDTree(np.concatenate([(angles + turn)[:, None] for turn in (-2 * np.pi, 0, 2 * np.pi)])).query(way(pos[rest])[:, None], 40)[1]].min(1)
    mine = np.hypot(pos[rest, 0], pos[rest, 2])
    over = mine - (there - .009)
    move = (over > 0) & (over < .02) & (pos[rest, 1] < bottom + .05) & (pos[rest, 1] > bottom - .002) & (distance[:, 0] < .06)
    out = pos.copy()
    out[rest[move]] *= np.stack([1 - over / mine, np.ones_like(mine), 1 - over / mine], 1)[move]
    say("%d points put back under the shirt, %.1f mm at most" % (move.sum(), 1000 * over[move].max() if move.any() else 0))
    return out


def main():
    path, n = sys.argv[1], int(sys.argv[2])
    out = sys.argv[3] if len(sys.argv) > 3 else hem.BODIES
    os.makedirs(out, exist_ok=True)
    old_photo = np.asarray(Image.open(os.path.join(FROM, "man_%d_photo.png" % n)).convert("RGB")).astype(np.float32)
    doc, blob = hem.read(os.path.join(FROM, "man_%d.glb" % n))
    mesh = doc["meshes"][0]
    if mesh["extras"].get("sharp"):
        raise SystemExit("man_%d has his big pieces already" % n)
    part = mesh["primitives"][0]
    get = {k: hem.array(doc, blob, v) for k, v in part["attributes"].items()}
    tri = hem.array(doc, blob, part["indices"]).reshape(-1, 3).astype(int)
    pos, nrm, old_uv, level = get["POSITION"].astype(float), get["NORMAL"].astype(float), get["TEXCOORD_0"].astype(float), get["TEXCOORD_1"][:, 1]

    # The face is the biggest, the inside of the clothes the smallest.
    names = [short(doc["nodes"][j]["name"]) for j in doc["skins"][0]["joints"]]
    head = (get["WEIGHTS_0"] * np.isin(get["JOINTS_0"], [names.index("Head")])).sum(1)[tri].mean(1) > .5
    color = sample(old_photo, old_uv[tri].mean(1))
    dark = color.max(1) < 45
    detail = np.where(head & ~dark & (pos[tri][:, :, 2].mean(1) > -.02), FACE, np.where(head & dark, HAIR, 1.0))
    count = 2 * 8 * mesh["extras"]["hem"]
    arms = [k for k, name in enumerate(names) if any(x in name for x in ("Arm", "Hand", "Elbow", "Shoulder"))]
    pos = tuck_under(pos, tri[:-count], level, (get["WEIGHTS_0"] * np.isin(get["JOINTS_0"], arms)).sum(1) > .5, tri[-count:])
    get["POSITION"] = pos.astype(np.float32)
    # A triangle that shows its back is dark in any light (one on the first man's nose).
    face = unit(np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]]))
    back = (face * unit(nrm[tri].sum(1))).sum(1) < -.3
    back[-count:] = False
    tri[back] = tri[back][:, ::-1]
    say("%d triangles turned around" % back.sum())
    flat, piece = lay_flat(pos, tri, detail)

    # The points: doubled only where they must be.
    v = tri.reshape(-1)
    # Which way up a piece lies on the picture; the second direction of a glTF picture goes up, not down.
    a, b = flat[:, 1] - flat[:, 0], flat[:, 2] - flat[:, 0]
    side_up = np.where(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0] < 0, 1.0, -1.0)
    keys = np.concatenate([np.repeat(side_up, 3)[:, None], np.round(pos[v] * 1e5), np.round(nrm[v] * 200), get["COLOR_0"][v].astype(float), np.round(get["TEXCOORD_1"][v] * 1e4),
        get["JOINTS_0"][v].astype(float), np.round(get["WEIGHTS_0"][v] * 1000), np.round(flat.reshape(-1, 2) * SIZE * 16)], 1)
    _, first, again = np.unique(keys, axis=0, return_index=True, return_inverse=True)
    idx = again.ravel().reshape(-1, 3)
    source, uv = v[first], flat.reshape(-1, 2)[first]
    p, normal = pos[source], unit(nrm[source])
    # Which way the picture goes on the skin.
    e1, e2 = p[idx[:, 1]] - p[idx[:, 0]], p[idx[:, 2]] - p[idx[:, 0]]
    d1, d2 = uv[idx[:, 1]] - uv[idx[:, 0]], uv[idx[:, 2]] - uv[idx[:, 0]]
    det = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]
    sign = np.where(det < 0, -1.0, 1.0)[:, None]
    right = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) * sign
    t = np.zeros_like(p)
    for k in range(3):
        np.add.at(t, idx[:, k], unit(right) * np.abs(det)[:, None])
    tangent = unit(t - normal * (t * normal).sum(1)[:, None])
    hand = np.repeat(side_up, 3)[first]
    say("%d points, %d before" % (len(p), len(pos)))

    owner, share = raster(uv[idx] * SIZE - .5, SIZE)
    rows, columns = np.nonzero(owner >= 0)
    f, s = owner[rows, columns], share[rows, columns].astype(float)
    mix = lambda values: np.einsum("ij,ijk->ik", s, values[idx[f]])
    at, facing = mix(p), mix(normal)
    way = unit(facing)
    say("%d pixels" % len(f))

    model = Glb(path)
    base = model.doc["meshes"][0]["primitives"][0]
    full, faces = body_parts.original(path, body_parts.men()[n]["lift"])
    full_uv = model.read(base["attributes"]["TEXCOORD_0"]).astype(float)
    full_out = unit(model.read(base["attributes"]["NORMAL"]).astype(float))
    face_out = unit(full_out[faces].sum(1))
    k, w, far = on_model(at, way, full, faces, face_out)
    say("found on the model: %.1f mm away in the middle, %.1f at most for 98 %%" % (1000 * np.median(far), 1000 * np.quantile(far, .98)))
    spot = np.einsum("ij,ijk->ik", w, full_uv[faces[k]])
    # What stands out is seen first, as with the eye: the inside of a nostril or of a fold is not on the skin around it.
    kinds = np.round(get["COLOR_0"][:, 0] / 255 * 15).astype(int)[tri[f]]
    region = np.where(kinds[:, 1] == kinds[:, 2], kinds[:, 1], kinds[:, 0])
    soft = soft_ways(pos, nrm, tri)
    eye = np.einsum("ij,ijk->ik", s, soft[tri[f]])
    eye[region == 6] *= [1, .3, 1]
    outside = unit(eye)
    k2, w2 = seen_from_outside(at, outside, full, faces, face_out)
    say("seen from outside: %.1f %%" % (100 * (k2 >= 0).mean()))
    spot[k2 >= 0] = np.einsum("ij,ijk->ik", w2[k2 >= 0], full_uv[faces[k2[k2 >= 0]]])
    k[k2 >= 0], w[k2 >= 0] = k2[k2 >= 0], w2[k2 >= 0]
    far[k2 >= 0] = 0
    # The colors: those he has. (The same triangles, so the same place on the old picture.)
    old_at = np.einsum("ij,ijk->ik", s, old_uv[tri[f]])
    photo = sample(old_photo, old_at)
    colors = picture_of(model, "baseColorTexture")
    fresh = photo.copy()
    fresh[k2 >= 0] = sample(colors, spot[k2 >= 0])
    real = unit(np.einsum("ij,ijk->ik", w, full_out[faces[k]]))
    rough = sample(picture_of(model, "metallicRoughnessTexture"), spot)[:, 1:2]
    # The shorts (and the shirt with thin lines on its sides) are painted again as they are seen from outside: their trims
    # were in pieces. Not under the edge of the shirt, where his model has skin and stains.
    hung = f >= len(tri) - count
    bottom = pos[np.unique(tri[-count:])][:, 1].min()
    again_here = (region == 6) & (at[:, 1] < bottom + .012)
    if n in LINES:
        again_here |= np.isin(region, hem.SHIRT) & (at[:, 1] > bottom + .1)
    again_here &= ~hung & (k2 >= 0)
    # From the painted part to the rest without a line.
    photo[again_here] = fresh[again_here]
    if n in BLACK_SHIRTS:
        # Skin on the inside of his sleeves and cloth on his arms, where they touched when the light body was cut.
        level = photo.max(1)
        arm = (region == 0) & (at[:, 1] < ARM[1]) & (at[:, 1] > ARM[0]) & (np.abs(at[:, 0]) > ARM[2])
        sleeves = region == 5
        # The stain, what may be its soft edge (within 4 mm), and the color it gets from around it.
        for stain, edge, clean in ((arm & (level < 34), arm & (level < 52), arm & (level > 52)),
                (sleeves & (level > 45), sleeves & (level > 30), sleeves & (level < 30))):
            wrong = edge & (cKDTree(at[stain]).query(at, distance_upper_bound=.004, workers=-1)[0] < .004)
            photo[wrong] = np.median(photo[clean][cKDTree(at[clean]).query(at[wrong], 25, workers=-1)[1]], 1)
            say("%d pixels painted again on his arms or sleeves" % wrong.sum())
    # Where the light body is far from the model (the inside of the hanging edge of the shirt): its own shape, as rough as the shirt.
    shirt = np.isin(region, hem.SHIRT) & ~hung
    lost = far > np.where(hung, .009, .012)
    real[lost] = way[lost]
    rough[lost] = np.median(rough[shirt])
    man = body_parts.men()[n]
    if "sign" in man:
        # The sides of his shoes stay without the sign of a real maker, in their form and their shine too.
        low, high, back, ahead = man["sign"]
        sign = (at[:, 1] > low - .012) & (at[:, 1] < high + .012) & (at[:, 2] > back - .012) & (at[:, 2] < ahead + .012) & (np.abs(way[:, 0]) > .3)
        real[sign] = way[sign]
        rough[sign] = np.median(rough[sign])
        say("%d pixels of the sides of his shoes left plain" % sign.sum())
    # Under his arms, seen only when he lifts them: plain cloth instead of the crumpled lump of the model file.
    lump = (shirt | (region == 5)) & (at[:, 1] > bottom + .1)
    picture = np.zeros((SIZE, SIZE, 2), np.float32)
    picture[rows, columns, 1] = 1
    picture[rows[lump], columns[lump], 0] = covered(at[lump], way[lump], pos, tri)
    picture = np.stack([ndimage.gaussian_filter(picture[..., j], LUMP_EDGE) for j in range(2)], 2)[rows, columns]
    plain = np.where(lump, np.clip((picture[:, 0] / np.maximum(picture[:, 1], .01) - .04) / .22, 0, 1), 0)[:, None]
    real = unit(real * (1 - plain) + unit(np.einsum("ij,ijk->ik", s, soft[tri[f]])) * plain)
    rough = rough * (1 - plain) + max(LUMP_ROUGH, np.median(rough[shirt])) * plain
    say("%d pixels under his arms made plain" % (plain > .5).sum())
    # Which way the picture goes: taken on the triangle itself, as footballer_photo.gdshader does. Not from the tangents of the
    # file: the Compatibility renderer gives one direction for a whole body with bones, and folds were turned inside out.
    along = right[f]
    along = unit(along - way * (along * way).sum(1)[:, None])
    side = np.cross(way, along)
    slope = np.stack([(real * along).sum(1), (real * side).sum(1), np.maximum((real * way).sum(1), .3)], 1)
    slope = unit(slope)
    # On the light face an eyelid, a lip or a nostril is a few triangles: as steep as on the model it made hard spots.
    tilt = np.arccos(np.clip(slope[:, 2], -1, 1))
    calm = head[f] & (np.abs(photo.max(1)) > 45) & (tilt > FACE_TILT)
    slope[calm, :2] *= (np.sin(FACE_TILT) / np.sin(tilt[calm]))[:, None]
    relief = np.concatenate([slope[:, :2] * 127.5 + 127.5, rough], 1)

    far_away, nearest = ndimage.distance_transform_edt(owner < 0, return_indices=True)
    for name, values in {"photo": photo, "relief": relief, "fresh": fresh}.items():
        picture = np.zeros((SIZE, SIZE, 3), np.float32)
        picture[rows, columns] = values
        picture = np.clip(np.round(picture[tuple(nearest)]), 0, 255).astype(np.uint8)
        if name != "fresh":
            Image.fromarray(picture).save(os.path.join(out, "man_%d_%s.png" % (n, name)), optimize=not os.environ.get("QUICK"))
        elif os.environ.get("FRESH"):
            Image.fromarray(picture).save(os.environ["FRESH"])
    # The middle of each triangle shows the color it had.
    middle = sample(np.asarray(Image.open(os.path.join(out, "man_%d_photo.png" % n))).astype(np.float32), uv[idx].mean(1))
    before = sample(old_photo, old_uv[tri].mean(1))
    painted = np.bincount(f, again_here, len(tri)) > 0
    off = (np.abs(middle - before).max(1) > 60) & ~painted
    say("pictures; %d triangles have another color than before" % off.sum(), np.round(pos[tri[off]].mean(1), 2)[:6].tolist())

    new = {part["attributes"][name]: get[name][source] for name in get}
    new[part["attributes"]["TEXCOORD_0"]] = uv.astype(np.float32)
    new[part["attributes"]["TANGENT"]] = np.concatenate([tangent, hand[:, None]], 1).astype(np.float32)
    new[part["indices"]] = idx.reshape(-1, 1).astype(np.uint16)
    mesh["extras"]["sharp"] = 1
    hem.write(os.path.join(out, "man_%d.glb" % n), doc, blob, new)
    say("man_%d" % n)


if __name__ == "__main__":
    main()
