"""Reads the rest skeleton of a GLB and writes a small skinned GLB (one skeleton, several meshes)."""
import json
import struct

import numpy as np


def quat_matrix(q):
    x, y, z, w = q
    return np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def matrix_quat(m):
    """Rotation matrices (n, 3, 3) to quaternions (n, 4), each on the same side as the one before."""
    trace = np.trace(m, axis1=1, axis2=2)
    four = np.stack([m[:, 0, 0] * 2 - trace, m[:, 1, 1] * 2 - trace, m[:, 2, 2] * 2 - trace, trace], 1)
    k = four.argmax(1)
    big = np.sqrt(np.maximum(1e-9, 1 + four[np.arange(len(m)), k])) / 2
    a, b, c = m[:, 2, 1] - m[:, 1, 2], m[:, 0, 2] - m[:, 2, 0], m[:, 1, 0] - m[:, 0, 1]
    d, e, f = m[:, 0, 1] + m[:, 1, 0], m[:, 0, 2] + m[:, 2, 0], m[:, 1, 2] + m[:, 2, 1]
    rows = {0: (None, d, e, a), 1: (d, None, f, b), 2: (e, f, None, c), 3: (a, b, c, None)}
    q = np.zeros((len(m), 4))
    for case, parts in rows.items():
        here = k == case
        for i, part in enumerate(parts):
            q[here, i] = big[here] if part is None else part[here] / (4 * big[here])
    for i in range(1, len(q)):
        if q[i] @ q[i - 1] < 0:
            q[i] = -q[i]
    return q


def short(name):
    return name.split(":")[-1].replace("mixamorig", "").lstrip("_")


def read_skeleton(path):
    """{bone: (parent bone, local quaternion, global rotation, global position)} of the animated bones.
    MotionForge writes an empty copy of each bone inside the real one: the copy is skipped."""
    with open(path, "rb") as f:
        f.read(12)
        size, _ = struct.unpack("<II", f.read(8))
        doc = json.loads(f.read(size))
    nodes = doc["nodes"]
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}

    def world(i):
        n = nodes[i]
        m = np.eye(4)
        m[:3, :3] = quat_matrix(n.get("rotation", [0, 0, 0, 1])) * np.array(n.get("scale", [1, 1, 1]))
        m[:3, 3] = n.get("translation", [0, 0, 0])
        return world(parent[i]) @ m if i in parent else m

    out = {}
    for i, n in enumerate(nodes):
        name = short(n.get("name", ""))
        if not n.get("name", "").startswith("mixamorig") or "translation" not in n or name in out:
            continue
        p = parent.get(i)
        pname = short(nodes[p].get("name", "")) if p is not None and nodes[p].get("name", "").startswith("mixamorig") else None
        m = world(i)
        rot = m[:3, :3] / np.linalg.norm(m[:3, :3], axis=0)
        out[name] = (pname, n.get("rotation", [0, 0, 0, 1]), rot, m[:3, 3])
    return out


def write_glb(path, bones, meshes, movements=None):
    """bones: [(name, parent index or -1, local quaternion, local position, global matrix)].
    meshes: {name: dict(pos, nrm, uv, col, joints, weights, idx; uv2 and tan (tangents) if wanted)}.
    movements: {name: dict(times, turns {bone index: quaternions}, hips (places of bone 0))}."""
    blob = bytearray()
    views, accessors = [], []

    def add(array, kind, comp, target=None, norm=False, bounds=False):
        while len(blob) % 4:
            blob.append(0)
        data = array.tobytes()
        view = {"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)}
        if target:
            view["target"] = target
        views.append(view)
        blob.extend(data)
        acc = {"bufferView": len(views) - 1, "componentType": comp, "count": len(array), "type": kind}
        if norm:
            acc["normalized"] = True
        if bounds:
            acc["min"] = [float(v) for v in array.min(0)]
            acc["max"] = [float(v) for v in array.max(0)]
        accessors.append(acc)
        return len(accessors) - 1

    nodes = [{"name": "mixamorig_" + b[0], "rotation": [float(v) for v in b[2]],
              "translation": [float(v) for v in b[3]]} for b in bones]
    for i, b in enumerate(bones):
        if b[1] >= 0:
            nodes[b[1]].setdefault("children", []).append(i)
    inverse = np.stack([np.linalg.inv(b[4]).T for b in bones]).astype("<f4")
    skin = {"joints": list(range(len(bones))), "inverseBindMatrices": add(inverse, "MAT4", 5126), "skeleton": 0}
    gl_meshes, roots = [], [0]
    for name, m in meshes.items():
        attributes = {
            "POSITION": add(m["pos"].astype("<f4"), "VEC3", 5126, 34962, bounds=True),
            "NORMAL": add(m["nrm"].astype("<f4"), "VEC3", 5126, 34962),
            "TEXCOORD_0": add(m["uv"].astype("<f4"), "VEC2", 5126, 34962),
            "COLOR_0": add(np.round(np.clip(m["col"], 0, 1) * 255).astype("u1"), "VEC4", 5121, 34962, norm=True),
            "JOINTS_0": add(m["joints"].astype("u1"), "VEC4", 5121, 34962),
            "WEIGHTS_0": add(m["weights"].astype("<f4"), "VEC4", 5126, 34962)}
        if "uv2" in m:
            attributes["TEXCOORD_1"] = add(m["uv2"].astype("<f4"), "VEC2", 5126, 34962)
        if "tan" in m:
            attributes["TANGENT"] = add(m["tan"].astype("<f4"), "VEC4", 5126, 34962)
        indices = add(m["idx"].reshape(-1).astype("<u2"), "SCALAR", 5123, 34963)
        gl_meshes.append({"name": name, "primitives": [{"attributes": attributes, "indices": indices}]})
        nodes.append({"name": name, "mesh": len(gl_meshes) - 1, "skin": 0})
        roots.append(len(nodes) - 1)
    doc = {"asset": {"version": "2.0", "generator": "street-football/tools/players"}, "scene": 0,
           "scenes": [{"nodes": roots}], "nodes": nodes, "meshes": gl_meshes, "skins": [skin],
           "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    for name, m in (movements or {}).items():
        times = add(m["times"].reshape(-1, 1).astype("<f4"), "SCALAR", 5126, bounds=True)
        samplers = [{"input": times, "output": add(m["hips"].astype("<f4"), "VEC3", 5126)}]
        channels = [{"sampler": 0, "target": {"node": 0, "path": "translation"}}]
        for bone, turns in m["turns"].items():
            channels.append({"sampler": len(samplers), "target": {"node": bone, "path": "rotation"}})
            samplers.append({"input": times, "output": add(turns.astype("<f4"), "VEC4", 5126)})
        doc.setdefault("animations", []).append({"name": name, "samplers": samplers, "channels": channels})
        doc["buffers"][0]["byteLength"] = len(blob)
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    blob.extend(b"\0" * (-len(blob) % 4))
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)))
        f.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
        f.write(struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))


def read_doc(path):
    """The json of a GLB."""
    with open(path, "rb") as f:
        f.read(12)
        size, _ = struct.unpack("<II", f.read(8))
        return json.loads(f.read(size))


def add_movement(path, name, times, turns, hips):
    """Puts one movement (as in write_glb) in a GLB written by write_glb. The others are not
    touched, so the recordings they come from are not needed."""
    with open(path, "rb") as f:
        f.read(12)
        size, _ = struct.unpack("<II", f.read(8))
        doc = json.loads(f.read(size))
        size, _ = struct.unpack("<II", f.read(8))
        blob = bytearray(f.read(size))

    def add(array, kind):
        array = np.asarray(array, dtype="<f4")
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": array.nbytes})
        blob.extend(array.tobytes())
        acc = {"bufferView": len(doc["bufferViews"]) - 1, "componentType": 5126, "count": len(array), "type": kind}
        if kind == "SCALAR":
            acc["min"], acc["max"] = [float(array.min())], [float(array.max())]
        doc["accessors"].append(acc)
        return len(doc["accessors"]) - 1

    doc.setdefault("animations", [])
    if any(a["name"] == name for a in doc["animations"]):
        raise SystemExit("%s is already in %s: take the file of the last commit first" % (name, path))
    clock = add(times.reshape(-1, 1), "SCALAR")
    samplers = [{"input": clock, "output": add(hips, "VEC3")}]
    channels = [{"sampler": 0, "target": {"node": 0, "path": "translation"}}]
    for bone, turn in turns.items():
        channels.append({"sampler": len(samplers), "target": {"node": bone, "path": "rotation"}})
        samplers.append({"input": clock, "output": add(turn, "VEC4")})
    doc["animations"].append({"name": name, "samplers": samplers, "channels": channels})
    doc["buffers"][0]["byteLength"] = len(blob)
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)))
        f.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
        f.write(struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
