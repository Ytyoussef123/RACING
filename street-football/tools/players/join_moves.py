"""Joining branches: puts the movements that another branch has added to its motions.glb into ours, number for number.
The user's files they were made from are not needed (they stay out of the repository):

    git show <branch>:street-football/assets/art/players/motions/motions.glb > /tmp/theirs.glb
    python3 tools/players/join_moves.py /tmp/theirs.glb

Movements that both files have are compared: a different one stops everything, somebody has to choose."""
import json
import struct
import sys

import numpy as np

import captured_moves as cm
import glb_io

WIDTH = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}


def movements(path):
    """{name: {(node, "rotation" or "translation"): (times, values)}} of a GLB written by glb_io."""
    with open(path, "rb") as f:
        f.read(12)
        size, _ = struct.unpack("<II", f.read(8))
        doc = json.loads(f.read(size))
        size, _ = struct.unpack("<II", f.read(8))
        blob = f.read(size)

    def read(i):
        a = doc["accessors"][i]
        view = doc["bufferViews"][a["bufferView"]]
        start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(blob, "<f4", a["count"] * WIDTH[a["type"]], start).reshape(-1, WIDTH[a["type"]])

    out = {}
    for move in doc.get("animations", []):
        samplers = move["samplers"]
        out[move["name"]] = {(c["target"]["node"], c["target"]["path"]): (read(samplers[c["sampler"]]["input"]), read(samplers[c["sampler"]]["output"]))
                             for c in move["channels"]}
    return out, [n.get("name") for n in doc["nodes"]]


def same(a, b):
    return a.keys() == b.keys() and all(np.array_equal(a[k][0], b[k][0]) and np.array_equal(a[k][1], b[k][1]) for k in a)


def main(theirs, ours=cm.OUT):
    (new, their_nodes), (old, our_nodes) = movements(theirs), movements(ours)
    if their_nodes != our_nodes:
        raise SystemExit("not the same skeleton")
    other = [name for name in new if name in old and not same(new[name], old[name])]
    if other:
        raise SystemExit("not the same in both files: %s" % ", ".join(other))
    added = [name for name in new if name not in old]
    for name in added:
        rows = new[name]
        glb_io.add_movement(ours, name, rows[0, "translation"][0], {n: v for (n, what), (_, v) in rows.items() if what == "rotation"}, rows[0, "translation"][1])
    now, _ = movements(ours)
    assert all(same(now[name], new[name]) for name in new) and all(same(now[name], old[name]) for name in old)
    print("%d movements, added: %s" % (len(now), ", ".join(added) or "none"))


if __name__ == "__main__":
    main(*sys.argv[1:])
