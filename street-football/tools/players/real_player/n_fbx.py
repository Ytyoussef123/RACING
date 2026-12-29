"""The same body, sleeves free, as an FBX with a skeleton for Mixamo: standing in a T, 23 bones with Mixamo's names, his own
colors untouched (the signs too: this file is his).  Needs the steps a to i and k.  n_fbx.py <out.fbx>"""

import bpy, os, sys
import numpy as np
from men import MAN
from PIL import Image

out = sys.argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=MAN, guess_original_bind_pose=True)
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
for o in list(bpy.data.objects):
    if o is not arm:
        bpy.data.objects.remove(o)
# the helper bones of the game's joints go back to the two bones around them
PAIRS = {}
for s in ("Left", "Right"):
    PAIRS[s + "UpLegHalf"] = ("Hips", s + "UpLeg")
    PAIRS[s + "LegHalf"] = (s + "UpLeg", s + "Leg")
    PAIRS[s + "ForeArmHalf"] = (s + "Arm", s + "ForeArm")
z = np.load("step1r.npz")
pos, tri = z["pos"], z["tri"]
uv = np.load("uv.npz")["uv"]
have = [str(x) for x in np.load("step2.npz")["names"]]
W0 = np.load("weights.npz")["W"]
names = [n for n in have if n not in PAIRS]
W = np.zeros((len(pos), len(names)))
for k, n in enumerate(have):
    for to in PAIRS.get(n, (n, n)):
        W[:, names.index(to)] += W0[:, k] / 2
o = np.argsort(-W, 1)[:, :4]
M = np.zeros_like(W)
np.put_along_axis(M, o, np.take_along_axis(W, o, 1), 1)
M[M < 0.01] = 0
M /= M.sum(1, keepdims=True)
used = np.unique(tri)  # points no triangle holds any more stay out
at = -np.ones(len(pos), int)
at[used] = np.arange(len(used))
p = pos[used]
data = bpy.data.meshes.new("Player")
data.from_pydata(np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1).tolist(), [], at[tri].tolist())
lay = data.uv_layers.new(name="UVMap")
lay.data.foreach_set("uv", uv.reshape(-1).astype("f4"))
data.polygons.foreach_set("use_smooth", np.ones(len(data.polygons), bool))
data.update()
me = bpy.data.objects.new("Player", data)
bpy.context.scene.collection.objects.link(me)
bones = {b.name.split("_", 1)[-1]: b.name for b in arm.data.bones}
for k, n in enumerate(names):
    g = me.vertex_groups.new(name=bones[n])
    q = np.round(M[used, k], 3)
    for val in np.unique(q[q > 0]):
        g.add(np.nonzero(q == val)[0].tolist(), float(val), "REPLACE")
mat = bpy.data.materials.new("Player")
mat.use_nodes = True
nt = mat.node_tree
b = [x for x in nt.nodes if x.type == "BSDF_PRINCIPLED"][0]


def tex(path, plain):
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(path)
    if plain:
        t.image.colorspace_settings.name = "Non-Color"
    return t.outputs["Color"]


nt.links.new(tex(os.path.abspath("orig_0.jpeg"), False), b.inputs["Base Color"])
nm = nt.nodes.new("ShaderNodeNormalMap")
# the green of his slope picture goes down (see l_pack.py); Mixamo and Blender read it going up
im = np.asarray(Image.open("orig_2.png").convert("RGB")).copy()
im[..., 1] = 255 - im[..., 1]
Image.fromarray(im).save("slope.png")
nt.links.new(tex(os.path.abspath("slope.png"), True), nm.inputs["Color"])
nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
b.inputs["Metallic"].default_value = 0
b.inputs["Roughness"].default_value = 0.75
data.materials.append(mat)
# the T of the skeleton becomes the pose at rest
mod = me.modifiers.new("Armature", "ARMATURE")
mod.object = arm
bpy.context.view_layer.update()
bpy.context.view_layer.objects.active = me
bpy.ops.object.select_all(action="DESELECT")
me.select_set(True)
bpy.ops.object.modifier_apply(modifier="Armature")


def faces(p):
    q = p[at[tri]]
    f, g = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), np.zeros_like(p)
    for k in range(3):
        np.add.at(g, at[tri][:, k], f)
    return g / np.maximum(1e-15, np.linalg.norm(g, axis=1, keepdims=True))


# the way his skin faces in his file, turned as the skin itself turned from the arms down to the T
new = np.empty(len(used) * 3)
data.vertices.foreach_get("co", new)
a, b = faces(np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)), faces(new.reshape(-1, 3))
n = z["nrm"][used]
n = np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1)
v, c = np.cross(a, b), (a * b).sum(1, keepdims=True)
n = n * c + np.cross(v, n) + v * (v * n).sum(1, keepdims=True) / np.maximum(0.05, 1 + c)
n /= np.maximum(1e-9, np.linalg.norm(n, axis=1, keepdims=True))
n = np.where((n * b).sum(1, keepdims=True) > 0.4, n, b)
data.normals_split_custom_set_from_vertices(n.tolist())
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="POSE")
bpy.ops.pose.armature_apply()
bpy.ops.object.mode_set(mode="EDIT")
for n in PAIRS:
    arm.data.edit_bones.remove(arm.data.edit_bones[bones[n]])
bpy.ops.object.mode_set(mode="OBJECT")
for x in arm.data.bones:
    x.name = x.name.replace("mixamorig_", "mixamorig:")
for g in me.vertex_groups:
    g.name = g.name.replace("mixamorig_", "mixamorig:")
mod = me.modifiers.new("Armature", "ARMATURE")
mod.object = arm
me.parent = arm
arm.name = "Armature"
arm.animation_data_clear()
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True)
me.select_set(True)
bpy.context.view_layer.objects.active = arm
print("FBX", len(data.vertices), "points", len(data.polygons), "triangles", len(arm.data.bones), "bones")
bpy.ops.export_scene.fbx(
    filepath=out, use_selection=True, object_types={"ARMATURE", "MESH"}, path_mode="COPY", embed_textures=True, add_leaf_bones=False,
    bake_anim=False, mesh_smooth_type="OFF", apply_scale_options="FBX_SCALE_ALL", use_armature_deform_only=False,
)
