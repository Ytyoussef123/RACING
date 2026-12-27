"""Hangs a real shirt edge over the shorts of the photographed men (man_N.glb).

Their clothes are one closed skin with the picture of a shirt and shorts on it: when a thigh came up, the line between
the two bent like paint on rubber, and he looked made of two parts stuck together. Here a strip of cloth is laid around
him: it starts inside the shirt, comes out little by little and hangs a few centimeters over the shorts, with an inside
and a shade under it. Its picture is the one of the shirt just above. It bends with the body under it.

  python3 -B tools/players/shirt_hem.py [N ...]      (from street-football/, after flesh.py, clean_weights.py and underarm.py)
"""
import json
import os
import struct
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
BODIES = os.path.join(os.path.dirname(os.path.dirname(HERE)), "assets/art/players/bodies")
KINDS = {5121: np.uint8, 5123: np.uint16, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
AROUND = 96
# The first hems (files whose note says 1).
FIRST_AROUND = 72
LAYERS = 0.03  # meters from the first skin of the clothes to the last
# Meters: how far above the edge it starts, how far it hangs over the shorts, its thickness.
ABOVE, OVER, THICK = 0.07, 0.03, 0.003
# How dark the shorts are under it, and how far below it the shade goes (meters).
SHADE, SHADE_LONG = 0.45, 0.05
# How far above the edge its picture is taken (meters); more on the man whose shirt has a worn edge on his.
PICTURE = 0.02
PICTURES = {}
# Men whose pictures have free rows at the bottom (photo_player.py: strip): the edge of the shirt is painted there in one
# piece, from the shirt under it down to its own seam. The share of the picture, and how far above the edge it ends (meters).
STRIPS = {"man_1.glb": 0.058, "man_2.glb": 0.058}
SEAM = {"man_1.glb": 0.028, "man_2.glb": 0.014}
SHIRT, SHORTS = (3, 4), 6


def read(path):
    with open(path, "rb") as f:
        f.read(12)
        size, _ = struct.unpack("<II", f.read(8))
        doc = json.loads(f.read(size))
        size, _ = struct.unpack("<II", f.read(8))
        return doc, f.read(size)


def array(doc, blob, i):
    a = doc["accessors"][i]
    v = doc["bufferViews"][a["bufferView"]]
    return np.frombuffer(blob, KINDS[a["componentType"]], a["count"] * WIDE[a["type"]], v["byteOffset"]).reshape(a["count"], -1).copy()


def write(path, doc, blob, new):
    """`new`: {accessor: its array}. Everything else stays as it is."""
    out = bytearray()
    for i, a in enumerate(doc["accessors"]):
        data = new.get(i, array(doc, blob, i))
        out.extend(b"\0" * (-len(out) % 4))
        view = doc["bufferViews"][a["bufferView"]]
        view["byteOffset"], view["byteLength"] = len(out), data.nbytes
        a["count"] = len(data)
        if "min" in a:
            a["min"], a["max"] = [float(x) for x in data.min(0)], [float(x) for x in data.max(0)]
        out.extend(data.tobytes())
    out.extend(b"\0" * (-len(out) % 4))
    doc["buffers"][0]["byteLength"] = len(out)
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(out)))
        f.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
        f.write(struct.pack("<II", len(out), 0x004E4942) + bytes(out))


class Trunk:
    """The skin around the hips: where a line from the middle of the body leaves it."""

    def __init__(self, pos, tri, low, high):
        y = pos[tri][:, :, 1]
        near = np.abs(pos[tri][:, :, 0]).max(1) < 0.26
        self.tri = tri[(y.max(1) > low) & (y.min(1) < high) & near]
        self.a, b, c = (pos[self.tri[:, k]] for k in range(3))
        self.e1, self.e2 = b - self.a, c - self.a

    def leave(self, height, angle, middle, most=None):
        """(distance, triangle, its three shares) of the skin met from the middle outward: the last one of the clothes
        there (a shirt modelled over the shorts has several skins), not an arm that hangs further out: with `most`, the last one
        nearer than that."""
        way = np.array([np.sin(angle), 0.0, np.cos(angle)])
        p = np.cross(way, self.e2)
        det = (self.e1 * p).sum(1)
        ok = np.abs(det) > 1e-12
        inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
        t = np.array([0.0, height, middle]) - self.a
        u = (t * p).sum(1) * inv
        q = np.cross(t, self.e1)
        v = (way * q).sum(1) * inv
        far = (self.e2 * q).sum(1) * inv
        hit = ok & (u > -1e-6) & (v > -1e-6) & (u + v < 1 + 1e-6) & (far > 0.03)
        if most is not None:
            hit &= far < most
        if not hit.any():
            return None
        if most is None:
            hit &= far < far[hit].min() + LAYERS
        k = np.where(hit)[0][far[hit].argmax()]
        return far[k], k, np.array([1 - u[k] - v[k], u[k], v[k]])


def smooth(values, times):
    for _ in range(times):
        values = (np.roll(values, 1) + 2 * values + np.roll(values, -1)) / 4
    return values


def hem_line(pos, tri, region, angles, middle):
    """The height of the edge of the shirt at each angle: where triangles go from the shirt to the shorts."""
    r = region[tri]
    mixed = tri[(np.isin(r, SHIRT).any(1)) & (r == SHORTS).any(1)]
    at = pos[mixed].mean(1)
    at = at[(np.abs(at[:, 0]) < 0.26)]
    way = np.arctan2(at[:, 0], at[:, 2] - middle)
    heights = []
    for a in angles:
        off = np.abs(np.angle(np.exp(1j * (way - a))))
        heights.append(np.median(at[off <= max(0.2, np.sort(off)[4]), 1]))
    return smooth(np.array(heights), 10)


def picture(height, clean):
    """How far above the edge of the shirt the picture for this height is taken: never on the edge itself, where the
    color of the shorts begins."""
    return clean - height if height < 0 else clean + height * (ABOVE - clean) / ABOVE


def paint(path, share, seam, line, angles, middle, trunk, uv):
    """Paints the shirt, from ABOVE its edge down to the edge, on the free rows of the pictures of this man."""
    photo_path = path.replace(".glb", "_photo.png")
    photo = np.asarray(Image.open(photo_path).convert("RGB")).astype(float)
    size = photo.shape[0]
    top, wide = int(np.ceil(size * (1 - share))), photo.shape[1]
    first, last = top + 8, size - 5
    # The skin of the hips unrolled: columns are angles, rows heights; the same skin as Trunk.leave.
    turn = (np.arange(wide) + 0.5) / wide * 2 * np.pi - np.pi
    edge = np.interp(turn, np.append(angles, np.pi), np.append(line, line[0]))
    down = np.clip((np.arange(top, size) - first) / (last - first), 0, 1)
    height = edge + ABOVE + (seam - ABOVE) * down[:, None]
    deep, out = np.zeros(height.shape), np.zeros(height.shape + (3,))
    corner = np.stack([trunk.a, trunk.a + trunk.e1, trunk.a + trunk.e2], 1)
    way = np.arctan2(corner[:, :, 0], corner[:, :, 2] - middle)
    least = np.full(height.shape, 9.0)
    for k in list(range(len(corner))) + [-1 - k for k in range(len(corner))]:
        nearest, k = k >= 0, max(k, -1 - k)
        w = way[k].copy()
        if np.ptp(w) > np.pi:
            w[w < 0] += 2 * np.pi
        for shift in (0, -2 * np.pi):
            c = np.nonzero((turn >= w.min() + shift - 1e-6) & (turn <= w.max() + shift + 1e-6))[0]
            if len(c) == 0 or np.ptp(w) > 1.5:
                continue
            h = height[:, c]
            ray = np.stack([np.sin(turn[c]), 0 * c, np.cos(turn[c])], 1)
            p = np.cross(ray, trunk.e2[k])
            det = p @ trunk.e1[k]
            det = np.where(np.abs(det) > 1e-12, det, 1e-12)
            t = np.stack([0 * h, h, 0 * h + middle], 2) - trunk.a[k]
            u = (t * p).sum(2) / det
            q = np.cross(t, trunk.e1[k])
            v = (q * ray).sum(2) / det
            far = (q @ trunk.e2[k]) / det
            here = (u > -1e-3) & (v > -1e-3) & (u + v < 1.001) & (far > 0.03)
            if nearest:
                least[:, c] = np.where(here, np.minimum(least[:, c], far), least[:, c])
                continue
            here &= (far < least[:, c] + LAYERS) & (far > deep[:, c])
            if not here.any():
                continue
            r, m = np.nonzero(here)
            at = np.stack([1 - u - v, u, v], 2)[here] @ uv[trunk.tri[k]]
            x, y = np.clip(at[:, 0] * wide - 0.5, 0, wide - 1.001), np.clip(at[:, 1] * size - 0.5, 0, top - 1.001)
            i, j = x.astype(int), y.astype(int)
            a, b = (x - i)[:, None], (y - j)[:, None]
            out[r, c[m]] = (photo[j, i] * (1 - a) + photo[j, i + 1] * a) * (1 - b) + (photo[j + 1, i] * (1 - a) + photo[j + 1, i + 1] * a) * b
            deep[r, c[m]] = far[here]
    missing = ndimage.distance_transform_edt(deep == 0, return_distances=False, return_indices=True)
    photo[top:] = out[tuple(missing)]
    Image.fromarray(np.round(photo).astype(np.uint8)).save(photo_path)
    relief_path = path.replace(".glb", "_relief.png")
    relief = np.asarray(Image.open(relief_path).convert("RGB")).copy()
    relief[top:] = (128, 128, 255)
    Image.fromarray(relief).save(relief_path)
    print("  %.1f %% of the edge had no picture" % (100 * (deep == 0).mean()))
    return lambda h: (first + (last - first) * np.clip((ABOVE - h) / (ABOVE + OVER), 0, 1)) / size


def four(w):
    """Four bones a point; what the fifth has is taken from all: dropped at once, it left a step between two columns."""
    best = np.argsort(-w, 1)[:, :5]
    held = np.take_along_axis(w, best, 1)
    held = np.maximum(0.0, held[:, :4] - held[:, 4:])
    return best[:, :4], held / held.sum(1, keepdims=True)


def hang(path):
    doc, blob = read(path)
    part = doc["meshes"][0]["primitives"][0]
    slot = part["attributes"]
    data = {k: array(doc, blob, i) for k, i in slot.items()}
    tri = array(doc, blob, part["indices"]).reshape(-1, 3).astype(int)
    again = doc["meshes"][0].get("extras", {}).get("hem", 0)
    if again:
        # The one it has comes off first: the last points of the file, four to a square and two faces.
        if os.path.basename(path) in STRIPS:
            raise SystemExit("%s already has its hem, painted on his pictures: build him again (docs/method/new-player.md)" % path)
        squares = 8 * (FIRST_AROUND if again == 1 else again)
        data = {k: v[:-4 * squares] for k, v in data.items()}
        tri = tri[:-2 * squares]
    pos, nrm = data["POSITION"].astype(float), data["NORMAL"].astype(float)
    region = np.round(data["COLOR_0"][:, 0] / 17.0).astype(int)
    waist = np.isin(region, SHIRT + (SHORTS,)) & (np.abs(pos[:, 1] - 0.93) < 0.06)
    middle = pos[waist, 2].mean()
    angles = np.linspace(-np.pi, np.pi, AROUND, endpoint=False)
    line = hem_line(pos, tri, region, angles, middle)
    # Not his hand that hangs beside his hip: a corner of the shirt went away with it.
    names = [doc["nodes"][j]["name"] for j in doc["skins"][0]["joints"]]
    arms = (data["WEIGHTS_0"] * np.array(["Arm" in n or "Hand" in n for n in names])[data["JOINTS_0"]]).sum(1)
    trunk = Trunk(pos, tri[arms[tri].max(1) < 0.3], line.min() - 0.12, line.max() + 0.2)
    # Rows from the top: height beside the edge, meters out of the skin. Then the inside, back up.
    rows = [(ABOVE, -0.004), (ABOVE * 0.8, 0.0015), (ABOVE * 0.5, 0.0035), (ABOVE * 0.25, 0.004), (0.0, 0.0045),
            (-OVER * 0.5, 0.005), (-OVER, 0.0055), (-OVER, 0.0055 - THICK), (0.0, 0.001)]
    # The skin at each row, held to be smooth around him.
    far = np.array([[trunk.leave(line[c] + h, a, middle)[0] for c, a in enumerate(angles)] for h, _ in rows])
    far = np.array([smooth(f, 1) for f in far])
    # The shirt as it hangs above: from row to row it goes out with the hips and never in, so that the outline of
    # its bottom is one line as on his model.
    # It begins on the folds that are there and loses them little by little.
    folds = np.array([trunk.leave(line[c] + ABOVE, a, middle)[0] for c, a in enumerate(angles)])
    folds = np.maximum(folds, smooth(folds, 4))
    even = np.array([smooth(f, 6) for f in far])
    for k in range(1, len(far)):
        even[k] = np.maximum(even[k - 1], np.minimum(even[k], even[0] + 0.012))
    for k in range(len(far)):
        t = np.clip((ABOVE - rows[k][0]) / (ABOVE * 0.8), 0, 1)
        far[k] = folds + (even[k] - folds) * t
    # The cloth hangs: it does not go in under the edge where the body does.
    edge = [h for h, _ in rows].index(0.0)
    low = edge + 2
    for k in range(edge + 1, low + 1):
        far[k] = np.maximum(far[k] + rows[k][1], far[edge] + rows[edge][1] - 0.004) - rows[k][1]
    far[low + 1] = far[low]
    point = np.zeros((len(rows), AROUND, 3))
    for k, (h, out) in enumerate(rows):
        reach = far[k] + out
        point[k] = np.stack([np.sin(angles) * reach, line + h, middle + np.cos(angles) * reach], 1)
    # His own shirt and shorts stay under it: no fold of theirs comes through.
    order = np.arange(low, -1, -1)
    around = np.arctan2(pos[:, 0], pos[:, 2] - middle)
    radius = np.hypot(pos[:, 0], pos[:, 2] - middle)
    beside = np.interp(around, np.append(angles, np.pi), np.append(line, line[0]))
    above = pos[:, 1] - beside
    reach = np.stack([np.interp(around, np.append(angles, np.pi), np.append(far[k] + rows[k][1], far[k][0] + rows[k][1])) for k in order], 1)
    steps = np.array([rows[k][0] for k in order])
    near = np.clip(np.searchsorted(steps, above) - 1, 0, len(steps) - 2)
    t = np.clip((above - steps[near]) / (steps[near + 1] - steps[near]), 0, 1)
    most = reach[np.arange(len(pos)), near] * (1 - t) + reach[np.arange(len(pos)), near + 1] * t
    # Fully under its lower half, not at all where it comes out of the shirt.
    deep = 0.007 * np.clip((ABOVE * 0.85 - above) / (ABOVE * 0.4), 0, 1) * np.clip((above + OVER + 0.02) / 0.02, 0, 1)
    # (By their bones: the bright trims of his clothes were taken for skin.)
    cloth = arms < 0.3
    under = cloth & (above < ABOVE * 0.85) & (above > -OVER - 0.02) & (radius < most + LAYERS) & (np.abs(pos[:, 0]) < 0.26)
    less = np.where(under & (radius > most - deep), np.maximum(0.03, most - deep) / np.maximum(radius, 1e-6), 1.0)
    less = np.where(above < -OVER, 1 - (1 - less) * np.clip((above + OVER + 0.02) / 0.02, 0, 1), less)
    pos[:, 0] *= less
    pos[:, 2] = middle + (pos[:, 2] - middle) * less
    data["POSITION"] = pos.astype(np.float32)
    print("  %d points of his clothes laid under it, %.0f mm at most" % ((less < 1).sum(), 1000 * (radius * (1 - less)).max()))
    # Normals: of the outside, and the inside turned the other way.
    du = np.roll(point, -1, 1) - np.roll(point, 1, 1)
    dv = np.zeros_like(point)
    dv[1:low], dv[0], dv[low] = point[0:low - 1] - point[2:low + 1], point[0] - point[1], point[low - 1] - point[low]
    dv[low + 1:] = point[low + 1] - point[low + 2]
    normal = np.cross(dv, du)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    outward = np.stack([np.sin(angles), 0 * angles, np.cos(angles)], 1)
    flip = np.sign((normal[:low + 1] * outward).sum(2, keepdims=True))
    normal[:low + 1] *= flip
    normal[low + 1:] *= -np.sign((normal[low + 1:] * outward).sum(2, keepdims=True))
    # Lit as the shirt it comes out of: no line where it begins.
    body_way = np.zeros((AROUND, 3))
    for c, a in enumerate(angles):
        _, t, share = trunk.leave(line[c] + ABOVE, a, middle)
        body_way[c] = share @ nrm[trunk.tri[t]]
    for _ in range(6):
        body_way = (np.roll(body_way, 1, 0) + 2 * body_way + np.roll(body_way, -1, 0)) / 4
    for k in range(low + 1):
        normal[k] = body_way + (normal[k] - body_way) * 0.35 * min(1.0, k / 4)
    normal[:low + 1] /= np.linalg.norm(normal[:low + 1], axis=2, keepdims=True)

    new = {k: [] for k in slot}
    faces = []
    count = len(pos)
    floats = {k: v.astype(float) for k, v in data.items()}
    joints = data["JOINTS_0"]
    bones = joints.max() + 1

    def weights_at(height, c):
        _, k, share = trunk.leave(height, angles[c], middle)
        w = np.zeros(bones)
        for s, i in zip(share, trunk.tri[k]):
            np.add.at(w, joints[i], s * floats["WEIGHTS_0"][i])
        return w

    name = os.path.basename(path)
    strip = paint(path, STRIPS[name], SEAM[name], line, angles, middle, trunk, floats["TEXCOORD_0"]) if name in STRIPS else None
    skin = np.array([[weights_at(line[c] + h, c) for c in range(AROUND)] for h, _ in rows])
    for k in range(len(rows)):
        # The cloth is one piece from thigh to thigh.
        for _ in range(3 if k < 2 else 16):
            skin[k] = (np.roll(skin[k], 1, 0) + 2 * skin[k] + np.roll(skin[k], -1, 0)) / 4
    # From the shirt it comes out of to its edge it goes little by little from the hips to the thighs: with the
    # weights of each fold under it, one row went in beside the next when he bent, and the cloth had a hole there.
    first, last = (skin[0] + skin[1]) / 2, (skin[edge] + skin[edge + 1] + skin[low]) / 3
    for k in range(1, len(rows)):
        skin[k] = first + (last - first) * np.clip((ABOVE - rows[k][0]) / (ABOVE + OVER), 0, 1)
    # His own clothes under it bend exactly as it does: a thigh that came up went through it.
    share = np.minimum(np.clip((ABOVE - above) / 0.02, 0, 1), np.clip((above + OVER + 0.035) / 0.03, 0, 1))
    # Not between the thighs, far under it: a point there belongs to its own leg.
    share *= np.clip((radius - most + 0.075) / 0.035, 0, 1)
    share *= cloth & (radius < most + LAYERS) & (np.abs(pos[:, 0]) < 0.26)
    turn = (around + np.pi) / (2 * np.pi) * AROUND
    c = np.floor(turn).astype(int)
    part_of = (turn - c)[:, None]
    t = np.clip((ABOVE - above) / (ABOVE + OVER), 0, 1)[:, None]
    beside_it = lambda row: row[c % AROUND] * (1 - part_of) + row[(c + 1) % AROUND] * part_of
    own = np.zeros((len(pos), bones))
    for j in range(4):
        np.add.at(own, (np.arange(len(pos)), joints[:, j]), floats["WEIGHTS_0"][:, j])
    own += (beside_it(first) * (1 - t) + beside_it(last) * t - own) * share[:, None]
    moved = np.nonzero(share > 0)[0]
    best, held = four(own[moved])
    data["JOINTS_0"][moved] = best.astype(data["JOINTS_0"].dtype)
    data["WEIGHTS_0"][moved] = held.astype(data["WEIGHTS_0"].dtype)
    dark = np.array([[(lambda hit: hit[2] @ floats["COLOR_0"][trunk.tri[hit[1]], 2])(trunk.leave(line[c] + max(h, 0.012), a, middle)) for c, a in enumerate(angles)] for h, _ in rows])
    dark = np.array([smooth(d, 10) for d in dark]) / 255
    for k in range(len(rows) - 1):
        for c in range(AROUND):
            n = (c + 1) % AROUND
            # The picture of the shirt here; under its edge the one just above it, upside down.
            corners = [(k, c), (k, n), (k + 1, n), (k + 1, c)]
            heights = [line[cc] + picture(rows[kk][0], PICTURES.get(os.path.basename(path), PICTURE)) for kk, cc in corners]
            mean_angle = angles[c] + np.pi / AROUND
            _, t, _ = trunk.leave(np.mean(heights), mean_angle, middle)
            ids = trunk.tri[t]
            for (kk, cc), h in zip(corners, heights):
                # Where this corner is on that triangle, also a little outside it.
                angle = angles[cc] + (2 * np.pi if n == 0 and cc == 0 else 0)
                spot = np.array([np.sin(angle), 0, np.cos(angle)]) * far[min(kk, edge)][cc] + [0, h, middle]
                m = np.stack([trunk.e1[t], trunk.e2[t]], 1)
                uv = np.linalg.lstsq(m, spot - trunk.a[t], rcond=None)[0]
                share = np.array([1 - uv.sum(), uv[0], uv[1]])
                share = np.clip(share, -0.6, 1.6)
                share /= share.sum()
                if strip is not None:
                    # Its own place on the skin: its shade follows the shirt under it, and no edge shows between two pieces.
                    _, own, share = trunk.leave(line[cc] + max(rows[kk][0], 0.012), angles[cc], middle)
                    ids = trunk.tri[own]
                mix = {name: share @ floats[name][ids] for name in ("TEXCOORD_0", "TEXCOORD_1", "TANGENT", "COLOR_0")}
                new["POSITION"].append(point[kk, cc])
                new["NORMAL"].append(normal[kk, cc])
                new["TEXCOORD_0"].append(mix["TEXCOORD_0"] if strip is None else np.array([(cc if cc or n else AROUND) / AROUND, strip(rows[kk][0])]))
                # Meters below the neck: on under the edge.
                flat = mix["TEXCOORD_1"].copy()
                flat[1] += 2 * max(0.0, -rows[kk][0])
                new["TEXCOORD_1"].append(flat)
                tangent = mix["TANGENT"].copy()
                tangent[:3] -= normal[kk, cc] * (normal[kk, cc] @ tangent[:3])
                tangent[:3] /= max(1e-6, np.linalg.norm(tangent[:3]))
                tangent[3] = floats["TANGENT"][ids[0], 3]
                new["TANGENT"].append(tangent)
                front = np.cos(angles[cc]) >= 0
                shade = max(0.6, mix["COLOR_0"][2] / 255) if k < low else 0.3
                if k < low:
                    shade = max(0.6, dark[0, cc] + (dark[kk, cc] - dark[0, cc]) * 0.5)
                new["COLOR_0"].append([(3 if front else 4) * 17, 0 if front else 255, 255 * shade,
                                       255 * np.clip(0.5 + 2 * point[kk, cc, 2], 0, 1)])
                best, held = four(skin[kk, cc][None])
                new["JOINTS_0"].append(best[0])
                new["WEIGHTS_0"].append(held[0])
            base = count + 4 * (k * AROUND + c)
            faces += [[base, base + 3, base + 1], [base + 1, base + 3, base + 2]]
    # The shorts under it are in its shade.
    way = np.arctan2(pos[:, 0], pos[:, 2] - middle)
    bottom = np.interp(way, np.append(angles, np.pi), np.append(line, line[0])) - OVER
    under = np.clip((pos[:, 1] - bottom + SHADE_LONG) / SHADE_LONG, 0, 1) * (region == SHORTS) * (np.abs(pos[:, 0]) < 0.26)
    color = data["COLOR_0"].astype(float)
    color[:, 2] *= 1 - SHADE * under * (not again)
    data["COLOR_0"] = np.round(color).astype(np.uint8)
    faces = np.array(faces)
    # Outside faces out, as the rest of him.
    arrays = {k: np.concatenate([data[k], np.round(new[k]).astype(data[k].dtype) if data[k].dtype.kind == "u" else np.array(new[k], data[k].dtype)])
              for k in slot}
    p, q = arrays["POSITION"].astype(float), arrays["NORMAL"].astype(float)
    away = (np.cross(p[faces[:, 1]] - p[faces[:, 0]], p[faces[:, 2]] - p[faces[:, 0]]) * q[faces].mean(1)).sum(1) < 0
    faces[away] = faces[away][:, ::-1]
    out = {slot[k]: v for k, v in arrays.items()}
    out[part["indices"]] = np.concatenate([tri, faces]).reshape(-1, 1).astype(np.uint16)
    doc["meshes"][0]["extras"] = {"hem": AROUND}
    write(path, doc, blob, out)
    print("%s: shirt edge at %.3f to %.3f m, %d triangles more" % (os.path.basename(path), line.min(), line.max(), len(faces)))


if __name__ == "__main__":
    folder = os.environ.get("BODIES", BODIES)
    for which in sys.argv[1:] or ["0", "1", "2"]:
        hang(os.path.join(folder, "man_%s.glb" % which))
