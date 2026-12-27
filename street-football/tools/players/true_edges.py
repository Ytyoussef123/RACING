"""Draws again two edges that the photograph of the user's men (man_N_photo.png) lost when their bodies were made light:
the end of the sleeve on the arm, which came out ragged, and the cords of the shorts, which came out in pieces (audit of
2026-12-27). The sleeve ends on one clean line around the arm; the cords are copied from the model as seen from the front.

  python3 -B tools/players/true_edges.py <original.glb> <N>      (from street-football/; man_N_photo.png is written)
"""
import io
import os
import sys

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import body_parts  # noqa: E402
import shirt_hem as hem  # noqa: E402
from flesh import Glb, short  # noqa: E402

# The sleeves: how far around their end the picture is looked at, and how far it is drawn again (meters).
REACH, BAND = 0.06, 0.022
# The cords, on the men who have some: how far from the middle, from how far under the shirt to how far (meters).
CORDS = {0: (0.05, 0.16)}


def raster(uv, size):
    """For every pixel its triangle (-1: none) and its three shares."""
    owner, share = np.full((size, size), -1, np.int32), np.zeros((size, size, 3), np.float32)
    for f, (a, b, c) in enumerate(uv):
        low = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)), 0).astype(int)
        high = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)), size - 1).astype(int)
        det = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(det) < 1e-9 or (high < low).any():
            continue
        x, y = np.meshgrid(np.arange(low[0], high[0] + 1), np.arange(low[1], high[1] + 1))
        u = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / det
        v = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / det
        ok = (u >= -1e-3) & (v >= -1e-3) & (u + v <= 1 + 1e-3)
        owner[y[ok], x[ok]] = f
        share[y[ok], x[ok]] = np.stack([1 - u - v, u, v], -1)[ok]
    return owner, share


def is_skin(color):
    return (color[:, 0] > 38) & (color[:, 0] > color[:, 2] * 1.22)


def sleeve(at, color, start, end):
    """`at`: places on one arm. The colors with the sleeve ended on one line."""
    way = (end - start) / np.linalg.norm(end - start)
    along = (at - start) @ way
    side = np.cross(way, [0, 0, 1.0])
    side /= np.linalg.norm(side)
    turn = np.arctan2((at - start) @ np.cross(way, side), (at - start) @ side)
    skin = is_skin(color)
    # The end of the sleeve all around: where the fewest pixels are on the wrong side.
    steps = np.arange(np.quantile(along[skin], 0.0) , along.max(), 0.001)
    bins = np.linspace(-np.pi, np.pi, 41)
    ends, middles = [], []
    for a, b in zip(bins[:-1], bins[1:]):
        here = (turn >= a) & (turn < b)
        if here.sum() < 40 or skin[here].mean() < 0.03:
            continue
        t, s = along[here], skin[here]
        wrong = [((t < x) & s).sum() + ((t >= x) & ~s).sum() for x in steps]
        ends.append(steps[int(np.argmin(wrong))])
        middles.append((a + b) / 2)
    ends, middles = np.array(ends), np.array(middles)
    waves = lambda a: np.stack([np.ones_like(a), np.cos(a), np.sin(a), np.cos(2 * a), np.sin(2 * a)], 1)
    keep = np.ones(len(ends), bool)
    for _ in range(4):
        fit = np.linalg.lstsq(waves(middles[keep]), ends[keep], rcond=None)[0]
        off = np.abs(waves(middles) @ fit - ends)
        keep = off < max(0.004, 2 * np.median(off))
    below = along - waves(turn) @ fit
    print("   sleeve ends %.0f mm from the shoulder, %d of %d parts agree, %.1f mm ragged" % (1000 * fit[0], keep.sum(), len(keep), 1000 * off.mean()))
    out = color.copy()
    for cloth in (True, False):
        wrong = (np.abs(below) < BAND) & ((below < 0) == cloth) & ((skin == cloth) | (np.abs(below) < 0.004))
        good = (skin != cloth) & ((below < -0.005) if cloth else (below > 0.005)) & (np.abs(below) < REACH)
        # From a place a little further from the edge, on the same side of the arm.
        look = at[wrong] + way * np.where(cloth, -0.008, 0.008)
        out[wrong] = color[good][cKDTree(at[good]).query(look, 3)[1]].mean(1)
    # One pixel of softness.
    return out, (np.abs(below) < BAND)


def main(original, n):
    folder = os.environ.get("BODIES", hem.BODIES)
    picture_path = os.path.join(folder, "man_%d_photo.png" % n)
    picture = np.asarray(Image.open(picture_path).convert("RGB")).astype(float)
    size = len(picture)
    doc, blob = hem.read(os.path.join(folder, "man_%d.glb" % n))
    part = doc["meshes"][0]["primitives"][0]
    get = lambda k: hem.array(doc, blob, part["attributes"][k])
    pos, joints, weights, uv = get("POSITION").astype(float), get("JOINTS_0").astype(int), get("WEIGHTS_0").astype(float), get("TEXCOORD_0").astype(float)
    tri = hem.array(doc, blob, part["indices"]).reshape(-1, 3).astype(int)
    tri = tri[:len(tri) - 2 * 8 * doc["meshes"][0]["extras"]["hem"]]
    names = [short(doc["nodes"][j]["name"]) for j in doc["skins"][0]["joints"]]
    places = body_parts.game(os.path.join(folder, "man_%d.glb" % n))[2]
    owner, share = raster(uv[tri] * size - 0.5, size)
    rows, columns = np.nonzero(owner >= 0)
    f = owner[rows, columns]
    at = np.einsum("ij,ijk->ik", share[rows, columns], pos[tri[f]])
    color = picture[rows, columns]
    done = np.zeros(len(at), bool)
    for side in ("Left", "Right"):
        bones = np.array([side in x and "Arm" in x or x.startswith(side + "Elbow") for x in names])
        arm = (weights * bones[joints]).sum(1)[tri[f]].mean(1) > 0.6
        start, end = places[side + "Arm"], places[side + "ForeArm"]
        way = (end - start) / np.linalg.norm(end - start)
        t = (at - start) @ way
        near = arm & (t > 0.1) & (t < np.linalg.norm(end - start) + 0.08)
        color[near], drawn = sleeve(at[near], color[near], start, end)
        done[np.nonzero(near)[0][drawn]] = True
    if n in CORDS:
        wide, long = CORDS[n]
        g = Glb(original)
        base = g.doc["meshes"][0]["primitives"][0]
        view = g.doc["bufferViews"][g.doc["images"][g.doc["textures"][g.doc["materials"][base["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]["bufferView"]]
        photo = np.asarray(Image.open(io.BytesIO(g.bin[view.get("byteOffset", 0):view.get("byteOffset", 0) + view["byteLength"]])).convert("RGB")).astype(float)
        model, faces = body_parts.original(original, body_parts.men()[n]["lift"])
        flat = g.read(base["attributes"]["TEXCOORD_0"]).astype(float)
        top = 0.93 + 0.03
        box = (np.abs(model[faces][:, :, 0]).max(1) < wide + 0.02) & (model[faces][:, :, 1].min(1) > top - long - 0.03) & (model[faces][:, :, 1].max(1) < top + 0.03) & (model[faces][:, :, 2].mean(1) > 0)
        faces = faces[box]
        faces = faces[np.argsort(model[faces][:, :, 2].mean(1))]  # the nearest to the eye last
        grid = 900
        look = lambda p: np.stack([(p[..., 0] + wide + 0.02) / (2 * wide + 0.04) * grid, (top + 0.03 - p[..., 1]) / (2 * wide + 0.04) * grid], -1)
        seen, parts = raster(look(model[faces]), grid * 2)
        normal = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
        normal /= np.maximum(1e-12, np.linalg.norm(normal, axis=1, keepdims=True))
        front = (normal[f, 2] > 0.15) & (np.abs(at[:, 0]) < wide) & (at[:, 1] < top) & (at[:, 1] > top - long) & (at[:, 2] > 0.02)
        spot = np.clip(np.round(look(at[front])).astype(int), 0, grid * 2 - 1)
        face = seen[spot[:, 1], spot[:, 0]]
        ok = face >= 0
        map_at = np.einsum("ij,ijk->ik", parts[spot[ok, 1], spot[ok, 0]], flat[faces[face[ok]]])
        pick = np.clip((map_at * [photo.shape[1], photo.shape[0]]).astype(int), 0, [photo.shape[1] - 1, photo.shape[0] - 1])
        which = np.nonzero(front)[0][ok]
        color[which] = photo[pick[:, 1], pick[:, 0]]
        done[which] = True
        print("   cords: %d pixels drawn from the model" % len(which))
    picture[rows[done], columns[done]] = color[done]
    # The pixels just outside a piece take the color of its edge.
    from scipy import ndimage
    empty = owner < 0
    far, nearest = ndimage.distance_transform_edt(empty, return_indices=True)
    rim = empty & (far < 6)
    touched = np.zeros((size, size), bool)
    touched[rows[done], columns[done]] = True
    rim &= touched[tuple(nearest)]
    picture[rim] = picture[tuple(nearest)][rim]
    Image.fromarray(np.clip(np.round(picture), 0, 255).astype(np.uint8)).save(picture_path)
    print("man_%d: %d pixels drawn again" % (n, done.sum()))


if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]))
