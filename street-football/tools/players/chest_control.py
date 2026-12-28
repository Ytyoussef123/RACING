"""The user's control of the ball with the chest (Mixamo "Receive", made on his own player, 2026-12-28), put in its own
file, assets/art/players/motions/chest_control.glb:

    python3 tools/players/chest_control.py <Receive.fbx>     (needs bpy, see fbx_takes.py; the FBX stays out of the project)

In his file he turns to a ball that comes from his right, takes it on the chest at picture HIT, goes down on his legs with
it, and turns back to the front. In the game the ball comes from anywhere: the turn is taken out of the movement (he
always looks at the ball) and printed for data/config/player.json (chest_turn): the game gives it back for the turn he
really has to make (ChestTouch). His hips' way over the ground is written too (chest_hips,
for animation.json): the game moves the player, so it adds that way to the picture (ModelDriver), and his feet stay where they are in the file.
His other file, "Receive 1", is this one mirrored (1 cm at most): the game mirrors it by itself."""
import json
import os
import sys

import numpy as np

import captured_moves
import glb_io

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../assets/art/players/motions/chest_control.glb")
NAME = "controle_poitrine"
# The picture at which the ball meets his chest (its highest and furthest back, just before it sinks); where the ball
# comes from then: his chest, hips and head look between 79 and 102 degrees to his right.
HIT, FROM = 22, -92.0
# His player there: from his toes to the top of his head (m); the middle of his chest on the skin, beside the bone Spine2.
TALL, BREAST = 1.831, np.array([0, .045, .205])
# The ball as it is drawn: its radius, less a centimeter pressed in his shirt, and how much higher it is drawn than it is.
BALL, BALL_LIFT = .122, .022


def bones_only(path):
    """The skeleton of our movements (motions.glb), without any movement."""
    pack = glb_io.read_doc(captured_moves.OUT)
    order = [n["name"].split("_", 1)[-1] for n in pack["nodes"]]
    parents = {}
    for i, node in enumerate(pack["nodes"]):
        for child in node.get("children", []):
            parents[child] = i
    count = len(pack["skins"][0]["joints"]) if pack.get("skins") else len(order)
    bones, globals_ = [], {}
    for i in range(count):
        node = pack["nodes"][i]
        m = np.eye(4)
        m[:3, :3] = glb_io.quat_matrix(np.array(node.get("rotation", [0, 0, 0, 1.0])))
        m[:3, 3] = node.get("translation", [0, 0, 0])
        globals_[i] = globals_[parents[i]] @ m if i in parents else m
        bones.append((order[i], parents.get(i, -1), node.get("rotation", [0, 0, 0, 1.0]), node.get("translation", [0, 0, 0]), globals_[i]))
    return bones


def main(path):
    take = dict(kick="Right", hit=HIT / 60, way=True, hop=True, contact=HIT / 60, length=84 / 60, slowed=1.0)
    times, turns, hips = captured_moves.movement(path, take)
    turn, place, step = captured_moves.world(path)
    yaw = np.degrees(np.unwrap(np.arctan2(turn["Hips"][:, 0, 2], turn["Hips"][:, 2, 2])))
    yaw = np.interp(times, np.arange(len(yaw)) * step, yaw)
    shown = yaw * FROM / yaw[HIT]
    half = -np.radians(shown) / 2
    back = np.stack([0 * half, np.sin(half), 0 * half, np.cos(half)], 1)
    q = turns["Hips"]
    # back * q (x, y, z, w)
    b, a = back, q
    out = np.concatenate([b[:, 3:] * a[:, :3] + a[:, 3:] * b[:, :3] + np.cross(b[:, :3], a[:, :3]), (b[:, 3] * a[:, 3] - (b[:, :3] * a[:, :3]).sum(1))[:, None]], 1)
    turns["Hips"] = out / np.linalg.norm(out, axis=1, keepdims=True)
    bones = bones_only(captured_moves.OUT)
    doc = [b[0] for b in bones]
    # Godot makes a skeleton only of bones that hold a skin: one tiny triangle wears it (build_motions.py).
    dot = dict(pos=np.array([[0, 0, 0], [.001, 0, 0], [0, .001, 0]]), nrm=np.tile([0, 0, 1.0], (3, 1)), uv=np.zeros((3, 2)),
               col=np.ones((3, 4)), joints=np.zeros((3, 4)), weights=np.tile([1.0, 0, 0, 0], (3, 1)), idx=np.array([0, 1, 2]))
    glb_io.write_glb(OUT, bones, {"point": dot}, {NAME: dict(times=times, turns={doc.index(b): t for b, t in turns.items() if b in doc}, hips=hips)})
    # The numbers of the game, lengths as shares of his height: [seconds from the ball, share of the turn]; [seconds from the
    # ball, how far his hips have gone toward the ball, and to the side he turns away from]; [seconds since the ball met his
    # chest, how far the middle of the ball is in front of his hips, how high].
    share = shown / shown[HIT]
    keys = list(range(0, 85, 3))
    print("chest_turn", json.dumps([[round((k - HIT) / 60, 3), round(float(share[k]), 3)] for k in keys]))
    way = np.array([np.sin(np.radians(FROM)), 0, np.cos(np.radians(FROM))])
    side = np.array([way[2], 0, -way[0]]) * -1
    far = (place["Hips"] - place["Hips"][0]) / TALL
    print("chest_hips", json.dumps([[round((k - HIT) / 60, 3), round(float(far[k] @ way), 4), round(float(far[k] @ side), 4)] for k in keys]))
    path = []
    for k in range(HIT, HIT + 10):
        ball = place["Spine2"][k] + turn["Spine2"][k] @ BREAST + turn["Spine2"][k][:, 2] * BALL - np.array([0, BALL_LIFT, 0])
        path.append([round((k - HIT) / 60, 3), round(float((ball - place["Hips"][k]) @ way) / TALL, 4), round(float(ball[1]) / TALL, 4)])
    print("chest_path", json.dumps(path))


if __name__ == "__main__":
    main(sys.argv[1])
