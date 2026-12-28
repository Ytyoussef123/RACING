"""Reads recorded movements from FBX files (Rokoko or Mixamo skeleton, T-pose, Blender's axes) and writes for
each take the turn of every joint in the world (from the T-pose) and its place, in game axes
(Y up, facing +Z, meters): <out>/<take>.npz, read by build_motions.py.

    python -I tools/players/fbx_takes.py <out> <file.fbx> ...   (needs bpy: pip install bpy)"""
import os
import sys

import bpy
import numpy as np

AXES = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)  # Blender (Z up, facing -Y) to the game
BONES = {"Hips": "Hips", "Spine": "Spine1", "Spine1": "Spine2", "Spine2": "Spine4", "Neck": "Neck", "Head": "Head"}
for _s in ("Left", "Right"):
    for _b, _c in (("UpLeg", "Thigh"), ("Leg", "Shin"), ("Foot", "Foot"), ("ToeBase", "Toe"), ("Shoulder", "Shoulder"), ("Arm", "Arm"),
                   ("ForeArm", "ForeArm"), ("Hand", "Hand")):
        BONES[_s + _b] = _s + _c


def read(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    for thing in [o for o in bpy.data.objects if o.type == "MESH"]:
        bpy.data.objects.remove(thing)
    body = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    first, last = (int(v) for v in body.animation_data.action.frame_range)
    scene = bpy.context.scene
    world = np.array(body.matrix_world)
    # A Mixamo file has the names of our own bones.
    bones = {b: "mixamorig:" + b for b in BONES} if "mixamorig:Hips" in body.data.bones else BONES
    rest = {b: world @ np.array(body.data.bones[n].matrix_local) for b, n in bones.items()}
    out = {b: [] for b in bones}
    for f in range(first, last + 1):
        scene.frame_set(f)
        world = np.array(body.matrix_world)
        for b, n in bones.items():
            out[b].append(world @ np.array(body.pose.bones[n].matrix))
    data = {"fps": scene.render.fps / scene.render.fps_base}
    for b in BONES:
        m = np.stack(out[b])
        turn = m[:, :3, :3] @ np.linalg.inv(rest[b][:3, :3])
        u, _, v = np.linalg.svd(turn)
        data["turn_" + b] = (AXES @ (u @ v) @ AXES.T).astype("f4")
        data["at_" + b] = (m[:, :3, 3] @ AXES.T).astype("f4")
        data["rest_" + b] = AXES @ rest[b][:3, 3]
    return data


if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    for source in sys.argv[2:]:
        name = os.path.splitext(os.path.basename(source))[0]
        found = read(source)
        np.savez_compressed(os.path.join(sys.argv[1], name + ".npz"), **found)
        print("TAKE %s: %.1f s" % (name, len(found["at_Hips"]) / found["fps"]))
