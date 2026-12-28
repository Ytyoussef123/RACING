"""Reads the user's FBX (points, triangles, uv, normals, weights, bones) and the pictures of his original model.

a_read_files.py <with_skeleton.fbx> <original.glb>  ->  real.npz, orig.glb, orig_0.jpeg (color), orig_1.png (roughness), orig_2.png (slope)"""

import bpy, sys, numpy as np
import json, shutil, struct

f, glb = sys.argv[1:3]
out = "real.npz"
raw = open(glb, "rb").read()
n = struct.unpack("<I", raw[12:16])[0]
doc = json.loads(raw[20 : 20 + n])
shutil.copy(glb, "orig.glb")
for i, x in enumerate(doc["images"]):
    v = doc["bufferViews"][x["bufferView"]]
    at = 28 + n + v.get("byteOffset", 0)
    open("orig_%d.%s" % (i, x["mimeType"].split("/")[1]), "wb").write(raw[at : at + v["byteLength"]])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=f)
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
me = [o for o in bpy.data.objects if o.type == "MESH"][0]
m = me.data


def g(c, a, n, t="f4"):
    x = np.empty(len(c) * n, t)
    c.foreach_get(a, x)
    return x.reshape(-1, n) if n > 1 else x


turn = lambda p: np.stack([p[:, 0], p[:, 2], -p[:, 1]], 1)
M = np.array(me.matrix_world)
co = g(m.vertices, "co", 3).astype(float) @ M[:3, :3].T + M[:3, 3]
W = np.zeros((len(co), len(me.vertex_groups)))
for v in m.vertices:
    for q in v.groups:
        W[v.index, q.group] = q.weight
heads = {b.name: np.array(b.head_local) for b in arm.data.bones}
print(
    "tri only",
    set(g(m.polygons, "loop_total", 1, "i4").tolist()),
    "custom normals",
    m.has_custom_normals,
    "smooth",
    np.mean([p.use_smooth for p in m.polygons]),
)
nrm = np.empty(len(m.loops) * 3, "f4")
m.corner_normals.foreach_get("vector", nrm)
nrm = nrm.reshape(-1, 3)
np.savez(
    out,
    co=turn(co),
    tri=g(m.loops, "vertex_index", 1, "i4").reshape(-1, 3),
    uv=g(m.uv_layers[0].data, "uv", 2).reshape(-1, 3, 2),
    nrm=turn(nrm).reshape(-1, 3, 3),
    W=W,
    groups=np.array([q.name for q in me.vertex_groups]),
    bones=np.array(list(heads)),
    heads=turn(np.array(list(heads.values()))),
)
