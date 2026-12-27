"""Hangs a real shirt edge over the shorts of the photographed men (man_N.glb).

Their clothes are one closed skin with the picture of a shirt and shorts on it: when a thigh came up, the line between
the two bent like paint on rubber, and he looked made of two parts stuck together. Here a strip of cloth is laid around
him: it starts inside the shirt, comes out little by little and hangs a few centimeters over the shorts, with an inside
and a shade under it. Its picture is the one of the shirt just above. It bends with the body under it.

  python3 -B tools/players/shirt_hem.py [N ...]      (from street-football/, after flesh.py; once per file)
"""
import json
import os
import struct
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
BODIES = os.path.join(os.path.dirname(os.path.dirname(HERE)), "assets/art/players/bodies")
KINDS = {5121: np.uint8, 5123: np.uint16, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
AROUND = 72
# Meters: how far above the edge it starts, how far it hangs over the shorts, how far it stands out there, its thickness.
ABOVE, OVER, OUT, THICK = 0.07, 0.03, 0.011, 0.004
# How dark the shorts are under it, and how far below it the shade goes (meters).
SHADE, SHADE_LONG = 0.45, 0.05
# How far above the edge its picture is taken (meters); more on the man whose shirt has a worn edge on his.
PICTURE = 0.02
PICTURES = {"man_1.glb": 0.062}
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

    def leave(self, height, angle, middle):
        """(distance, triangle, its three shares) of the first skin met from the middle outward."""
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
        if not hit.any():
            return None
        k = np.where(hit)[0][far[hit].argmin()]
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
    return smooth(np.array(heights), 6)


def picture(height, clean):
    """How far above the edge of the shirt the picture for this height is taken: never on the edge itself, where the
    color of the shorts begins."""
    return clean - height if height < 0 else clean + height * (ABOVE - clean) / ABOVE


def hang(path):
    doc, blob = read(path)
    if doc["meshes"][0].get("extras", {}).get("hem"):
        raise SystemExit("%s already has its hem: take the file of the last commit first" % path)
    part = doc["meshes"][0]["primitives"][0]
    slot = part["attributes"]
    data = {k: array(doc, blob, i) for k, i in slot.items()}
    tri = array(doc, blob, part["indices"]).reshape(-1, 3).astype(int)
    pos, nrm = data["POSITION"].astype(float), data["NORMAL"].astype(float)
    region = np.round(data["COLOR_0"][:, 0] / 17.0).astype(int)
    waist = np.isin(region, SHIRT + (SHORTS,)) & (np.abs(pos[:, 1] - 0.93) < 0.06)
    middle = pos[waist, 2].mean()
    angles = np.linspace(-np.pi, np.pi, AROUND, endpoint=False)
    line = hem_line(pos, tri, region, angles, middle)
    trunk = Trunk(pos, tri, line.min() - 0.12, line.max() + 0.2)
    # Rows from the top: height beside the edge, meters out of the skin. Then the inside, back up.
    rows = [(ABOVE, -0.004), (ABOVE * 0.8, 0.003), (ABOVE * 0.5, 0.006), (ABOVE * 0.25, 0.007), (0.0, OUT * 0.75), (-OVER * 0.5, OUT * 0.95), (-OVER, OUT),
            (-OVER, OUT - THICK), (0.0, OUT * 0.4)]
    # The skin at each row, held to be smooth around him.
    far = np.array([[trunk.leave(line[c] + h, a, middle)[0] for c, a in enumerate(angles)] for h, _ in rows])
    far = np.array([smooth(f, 1) for f in far])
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

    skin = np.array([[weights_at(line[c] + h, c) for c in range(AROUND)] for h, _ in rows])
    for k in range(len(rows)):
        # The cloth is one piece from thigh to thigh.
        for _ in range(3 if k < 2 else 9):
            skin[k] = (np.roll(skin[k], 1, 0) + 2 * skin[k] + np.roll(skin[k], -1, 0)) / 4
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
                mix = {name: share @ floats[name][ids] for name in ("TEXCOORD_0", "TEXCOORD_1", "TANGENT", "COLOR_0")}
                new["POSITION"].append(point[kk, cc])
                new["NORMAL"].append(normal[kk, cc])
                new["TEXCOORD_0"].append(mix["TEXCOORD_0"])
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
                new["COLOR_0"].append([(3 if front else 4) * 17, 0 if front else 255, 255 * shade,
                                       255 * np.clip(0.5 + 2 * point[kk, cc, 2], 0, 1)])
                w = skin[kk, cc]
                best = np.argsort(-w)[:4]
                new["JOINTS_0"].append(best)
                new["WEIGHTS_0"].append(w[best] / w[best].sum())
            base = count + 4 * (k * AROUND + c)
            faces += [[base, base + 3, base + 1], [base + 1, base + 3, base + 2]]
    # The shorts under it are in its shade.
    way = np.arctan2(pos[:, 0], pos[:, 2] - middle)
    bottom = np.interp(way, np.append(angles, np.pi), np.append(line, line[0])) - OVER
    under = np.clip((pos[:, 1] - bottom + SHADE_LONG) / SHADE_LONG, 0, 1) * (region == SHORTS) * (np.abs(pos[:, 0]) < 0.26)
    color = data["COLOR_0"].astype(float)
    color[:, 2] *= 1 - SHADE * under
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
    doc["meshes"][0]["extras"] = {"hem": 1}
    write(path, doc, blob, out)
    print("%s: shirt edge at %.3f to %.3f m, %d triangles more" % (os.path.basename(path), line.min(), line.max(), len(faces)))


if __name__ == "__main__":
    folder = os.environ.get("BODIES", BODIES)
    for which in sys.argv[1:] or ["0", "1", "2"]:
        hang(os.path.join(folder, "man_%s.glb" % which))
