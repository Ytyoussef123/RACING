"""Builds the footballers' bodies (assets/art/players/bodies/body_N.glb) and their skin maps.

Humans come from MPFB (MakeHuman for Blender; its characters are CC0), dressed here: shirt, shorts,
socks, boots and hair are made from the body itself. Every body is put in the T-pose of the
MotionForge pack and gets that pack's bone directions, so its movements play on it unchanged.

  python3 -m venv venv && venv/bin/pip install bpy numpy pillow
  git clone --depth 1 https://github.com/makehumancommunity/mpfb2
  venv/bin/python tools/players/build_players.py <path to mpfb2>   (from street-football/)
Then run refine_bodies.py on the result: the game uses its files.
"""
import os
import shutil
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import glb_io  # noqa: E402
import outfit  # noqa: E402
import skin_maps  # noqa: E402

GAME = os.path.dirname(os.path.dirname(HERE))
PACK = os.path.join(GAME, "assets/art/players/motionforge/mouvements.glb")
OUT = os.path.join(GAME, "assets/art/players/bodies")
# MakeHuman sliders (0..1) and a few face targets: four different men.
BODIES = [
    dict(african=.0, asian=.1, caucasian=.9, muscle=.70, weight=.44, face={"nose/nose-hump-incr": .35, "chin/chin-width-incr": .3}),
    dict(african=.25, asian=.15, caucasian=.6, muscle=.66, weight=.40, face={"nose/nose-scale-horiz-incr": .3, "head/head-oval": .5}),
    dict(african=1.0, asian=.0, caucasian=.0, muscle=.76, weight=.42, face={"head/head-rectangular": .35}),
    dict(african=.7, asian=.3, caucasian=.0, muscle=.68, weight=.47, face={"head/head-square": .35, "chin/chin-height-decr": .3}),
]


def start_mpfb(repo):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    folder = os.path.join(bpy.utils.user_resource("EXTENSIONS", path="user_default", create=True), "mpfb")
    if not os.path.exists(folder):
        shutil.copytree(os.path.join(repo, "src/mpfb"), folder)
    bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")


def make_human(spec):
    """The body in game axes (Y up, facing +Z, meters): vertices, faces, uvs, groups, bones, weights."""
    from bl_ext.user_default.mpfb.entities.objectproperties import HumanObjectProperties
    from bl_ext.user_default.mpfb.services.humanservice import HumanService
    from bl_ext.user_default.mpfb.services.targetservice import TargetService
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    human = HumanService.create_human(mask_helpers=False)
    values = dict(gender=1.0, age=.5, height=.55, proportions=.8)
    values.update({k: v for k, v in spec.items() if k != "face"})
    for key, value in values.items():
        HumanObjectProperties.set_value(key, value, entity_reference=human)
    TargetService.reapply_macro_details(human)
    for target, weight in spec["face"].items():
        path = TargetService.target_full_path(target.split("/")[-1])
        if path:
            TargetService.load_target(human, path, weight=weight)
        else:
            print("face target not found:", target)
    rig = HumanService.add_builtin_rig(human, "mixamo")
    bpy.context.view_layer.objects.active = human
    for o in bpy.data.objects:
        o.select_set(o == human)
    bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    me = human.data
    to_game = lambda v: np.array([v[0], v[2], -v[1]])
    pos = np.array([to_game(human.matrix_world @ v.co) for v in me.vertices])
    names = {g.index: g.name for g in human.vertex_groups}
    bones = {glb_io.short(b.name): to_game(rig.matrix_world @ b.head_local) for b in rig.data.bones}
    weights = {b: np.zeros(len(pos)) for b in bones}
    groups = {}
    for v in me.vertices:
        for g in v.groups:
            name = names[g.group]
            if name.startswith("mixamorig"):
                weights[glb_io.short(name)][v.index] = g.weight
            elif not name.startswith("joint-"):
                groups.setdefault(name, np.zeros(len(pos)))[v.index] = g.weight
    uv = me.uv_layers[0].data
    faces = [list(p.vertices) for p in me.polygons]
    face_uv = [[tuple(uv[li].uv) for li in p.loop_indices] for p in me.polygons]
    return pos, faces, face_uv, groups, bones, weights


def turn(a, b):
    """Rotation matrix taking direction a to direction b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), float(a @ b)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1.0 + c)


def pose_like_pack(pos, bones, weights, pack):
    """T-pose with the pack's limb directions, fingers a little curled. Returns vertices and joints."""
    child = {}
    for s in ("Left", "Right"):
        child.update({s + "UpLeg": s + "Leg", s + "Leg": s + "Foot", s + "Shoulder": s + "Arm",
                      s + "Arm": s + "ForeArm", s + "ForeArm": s + "Hand", s + "Hand": s + "HandMiddle1"})
        for f in ("Index", "Middle", "Ring", "Pinky", "Thumb"):
            for i in (1, 2):
                child["%sHand%s%d" % (s, f, i)] = "%sHand%s%d" % (s, f, i + 1)
    rot, joint = {}, {}
    order = [b for b in pack if b in bones]
    order.sort(key=lambda b: depth(b, pack))
    for b in order:
        p = pack[b][0]
        if p not in rot:
            rot[b], joint[b] = np.eye(3), bones[b]
            continue
        joint[b] = joint[p] + rot[p] @ (bones[b] - bones[p])
        if b in child and child[b] in bones and child[b] in pack:
            want = pack[child[b]][3] - pack[b][3]
            if "Hand" in b and not b.endswith("Hand") and "Thumb" not in b:
                want = want / np.linalg.norm(want) + np.array([0, -.38 * int(b[-1]), 0])
            rot[b] = turn(bones[child[b]] - bones[b], want)
            if b.endswith("Hand"):
                rot[b] = turn(rot[p] @ (bones[child[b]] - bones[b]), want) @ rot[p]
        else:
            rot[b] = np.eye(3) if b.endswith("Foot") else rot[p]
    out, total = np.zeros_like(pos), np.zeros(len(pos))
    for b in order:
        w = weights[b]
        out += w[:, None] * ((pos - bones[b]) @ rot[b].T + joint[b])
        total += w
    bare = total < 1e-4
    out[~bare] /= total[~bare, None]
    out[bare] = pos[bare]
    return out, joint


def depth(bone, pack):
    n = 0
    while pack[bone][0] in pack:
        bone, n = pack[bone][0], n + 1
    return n


def kept_bone(bone):
    """Finger bones are never posed in the game: their skin follows the hand."""
    for side in ("Left", "Right"):
        if bone.startswith(side + "Hand"):
            return side + "Hand"
    return bone


def main():
    start_mpfb(sys.argv[1])
    os.makedirs(OUT, exist_ok=True)
    pack = glb_io.read_skeleton(PACK)
    for number, spec in enumerate(BODIES):
        pos, faces, face_uv, groups, bones, weights = make_human(spec)
        pos, joint = pose_like_pack(pos, bones, weights, pack)
        merged = {}
        for b, w in weights.items():
            if b in pack:
                key = kept_bone(b)
                merged[key] = merged.get(key, 0) + w
        names = sorted((b for b in pack if kept_bone(b) == b and b in joint), key=lambda b: depth(b, pack))
        body = groups["body"] > .5
        ground = pos[body, 1].min()
        pos[:, 1] -= ground
        joint = {b: p - np.array([0, ground, 0]) for b, p in joint.items()}
        joint["HeadTop_End"] = np.array([0, pos[body, 1].max(), joint["Head"][2]])
        names.append("HeadTop_End") if "HeadTop_End" not in names else None
        skeleton = []
        for b in names:
            parent, local, rot, _ = pack[b]
            at = joint[b]
            offset = pack[parent][2].T @ (at - joint[parent]) if parent in joint else at
            matrix = np.eye(4)
            matrix[:3, :3], matrix[:3, 3] = rot, at
            skeleton.append((b, names.index(parent) if parent in names else -1, local, offset, matrix))
        w = np.stack([merged.get(b, np.zeros(len(pos))) for b in names], 1)
        human = outfit.Human(pos, faces, face_uv, groups, joint, names, w)
        meshes = outfit.dress(human)
        glb_io.write_glb(os.path.join(OUT, "body_%d.glb" % number), skeleton, meshes)
        print("body", number, "height %.2f" % pos[body, 1].max(), "toe %.3f" % joint["LeftToeBase"][1],
              {k: len(m["idx"]) for k, m in meshes.items()})
        if number == 0:
            skin_maps.paint(human, OUT)


main()
