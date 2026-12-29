"""The user's way of getting back up (Mixamo "Standing Up 2" and "Standing Up 3", made on his own player, 2026-12-28), joined
to the two falls of the game, in its own file assets/art/players/motions/get_up.glb:

    python3 tools/players/get_up.py "<Standing Up 2.fbx>"     (needs bpy, see fbx_takes.py; the FBX stays out of the project)

In his file he lies on his right hip with both hands on the ground, pushes himself up on them, walks his feet under him and stands,
a quarter turn from where his head pointed. "Standing Up 3" is this one mirrored (3 mm at most): the game mirrors by itself.
Each fall of motions.glb is taken until he lies, then its pose goes over into his file in JOIN seconds while his file plays: his
hands go the shortest way over the ground to where they push, his body comes to them. From there every number is his file's.
  releve_ventre: chute_avant (on his belly), then Standing Up 2.
  releve_dos: chute_arriere (on his back, he rolls onto his left hip), then Standing Up 3.
The whole movement is seen from the way he faces at the end (+Z); the way he falls is printed for animation.json (get_up "turns"):
the game turns the player by it when he falls (GetUp). The way of the hips over the ground is in the file: the game moves the player along it."""
import json
import os
import struct
import sys

import numpy as np

import captured_moves as cm
import glb_io

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../assets/art/players/motions/get_up.glb")
FPS = 60
# lies: the moment of the fall at which his file begins; join: seconds until only his file is left; turns: degrees from the way he
# faces at the end to the way he falls (+ to his left); side: mirrored or not; stays: the hand that does not leave its place.
FALLS = {"releve_ventre": dict(fall="chute_avant", lies=.87, join=.42, turns=-68, mirror=False),
         "releve_dos": dict(fall="chute_arriere", lies=.95, join=.5, turns=-72, mirror=True)}
PACK = glb_io.read_skeleton(cm.PACK)
LIMBS = {"LeftHand": ("LeftArm", "LeftForeArm", "LeftHand"), "RightHand": ("RightArm", "RightForeArm", "RightHand"),
         "LeftFoot": ("LeftUpLeg", "LeftLeg", "LeftFoot"), "RightFoot": ("RightUpLeg", "RightLeg", "RightFoot")}


# How high the middle of each part is when it lies on the ground (m, as ground_* in animation.json, a little more).
LIES = {"Hips": .1, "Spine2": .11, "LeftLeg": .06, "RightLeg": .06}
KNEE, ELBOW, WRIST, SHOULDER = .06, .05, .035, .11
# Seconds before he lies from which his limbs prepare to go into the other movement.
READY = .12


def _order():
    out = []

    def add(b):
        if b not in out:
            if PACK[b][0]:
                add(PACK[b][0])
            out.append(b)
    for b in PACK:
        if not any(w in b for w in ("Thumb", "Index", "Middle", "Ring", "Pinky", "_End")):
            add(b)
    return out


ORDER = _order()


def movement_of(path, name):
    """times, {bone: quaternions}, hips of one movement of a GLB."""
    with open(path, "rb") as f:
        data = f.read()
    size = struct.unpack("<I", data[12:16])[0]
    doc, blob = json.loads(data[20:20 + size]), data[28 + size:]

    def read(i):
        a = doc["accessors"][i]
        view, wide = doc["bufferViews"][a["bufferView"]], {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(blob, "<f4", a["count"] * wide, view.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, wide).astype(float)
    take = next(a for a in doc["animations"] if a["name"] == name)
    times, turns, hips = None, {}, None
    for channel in take["channels"]:
        sampler, bone = take["samplers"][channel["sampler"]], doc["nodes"][channel["target"]["node"]]["name"].split("_", 1)[-1]
        times = read(sampler["input"])[:, 0]
        if channel["target"]["path"] == "rotation":
            turns[bone] = read(sampler["output"])
        else:
            hips = read(sampler["output"])
    return times, turns, hips


def matrices(q):
    q = q / np.linalg.norm(q, axis=1, keepdims=True)
    return np.stack([glb_io.quat_matrix(one) for one in q])


def resampled(times, turns, hips, at):
    """The movement at the moments `at`: matrices."""
    i = np.clip(np.searchsorted(times, at, "right") - 1, 0, len(times) - 2)
    k = np.clip((at - times[i]) / (times[i + 1] - times[i]), 0, 1)[:, None]
    local = {b: matrices(np.where((q[i] * q[i + 1]).sum(1, keepdims=True) < 0, -q[i] * (1 - k) + q[i + 1] * k, q[i] * (1 - k) + q[i + 1] * k)) for b, q in turns.items()}
    return local, hips[i] * (1 - k) + hips[i + 1] * k


def forward(local, hips):
    """Where every bone is, and its turn, in the space of the ground."""
    turn, place = {}, {}
    for b in ORDER:
        above, q, rest, at = PACK[b]
        own = local[b] if b in local else np.tile(glb_io.quat_matrix(q), (len(hips), 1, 1))
        if above is None:
            turn[b], place[b] = own, hips.copy()
        else:
            turn[b] = turn[above] @ own
            place[b] = place[above] + np.einsum("nij,j->ni", turn[above], PACK[above][2].T @ (at - PACK[above][3]))
    return turn, place


def yaw(degrees):
    c, s = np.cos(np.radians(degrees)), np.sin(np.radians(degrees))
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def slerp(a, b, share):
    """Matrices between a and b, frame by frame."""
    turn = np.einsum("nji,njk->nik", a, b)
    q = glb_io.matrix_quat(turn)
    q = np.where(q[:, 3:] < 0, -q, q)
    size = np.linalg.norm(q[:, :3], axis=1)
    half = np.arctan2(size, q[:, 3]) * share
    axis = q[:, :3] / np.maximum(size, 1e-9)[:, None]
    return a @ matrices(np.concatenate([axis * np.sin(half)[:, None], np.cos(half)[:, None]], 1))


def arc(a, b):
    """The shortest turn that brings the direction a to b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / max(1e-6, 1 + c)


def spin(axis, angle):
    k = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + np.sin(angle) * k + (1 - np.cos(angle)) * k @ k


def soft(x):
    """0 to 1 without a jolt at either end."""
    x = np.clip(x, 0, 1)
    return x * x * x * (10 - 15 * x + 6 * x * x)


def square(way, line):
    """The part of `way` across `line`, 1 long."""
    out = way - (way @ line) * line
    return out / max(1e-6, np.linalg.norm(out))


def reach(local, hips, limb, goal, share, floor=0, fronts=None, last=None, comes=None):
    """Bends an arm or a leg so that its end is at `goal` (by `share`), its middle joint stays on the side it is, but not under
    `floor` (m): then it goes round to where it lies on the ground. `fronts`: the way the middle joint points at every picture;
    `last`: the way it points in the end, so that it always goes round by the same side; `comes`: how much of all that (0 to 1)."""
    top, middle, end = LIMBS[limb]
    turn, place = forward(local, hips)
    count, some = len(hips), np.flatnonzero(share > 0)
    want = place[end] + (goal - place[end]) * share[:, None]
    ways, outs, wide, along, fars = np.zeros((count, 3)), np.zeros((count, 3)), np.zeros(count), np.zeros(count), np.zeros(count)
    ones, twos = (np.linalg.norm(place[y] - place[x], axis=1) for x, y in ((top, middle), (middle, end)))
    for f in range(count):
        a, b, c = place[top][f], place[middle][f], want[f]
        fars[f] = min(np.linalg.norm(c - a), (ones[f] + twos[f]) * .995)
        ways[f] = (c - a) / np.linalg.norm(c - a)
        outs[f] = square(b - a if fronts is None or share[f] <= 0 else fronts[f], ways[f])
        along[f] = (ones[f] ** 2 - twos[f] ** 2 + fars[f] ** 2) / (2 * fars[f])
        wide[f] = np.sqrt(max(0, ones[f] ** 2 - along[f] ** 2))
    comes = np.ones(count) if comes is None else comes
    own = np.stack([square(place[middle][f] - place[top][f], ways[f]) for f in range(count)])
    outs = np.stack([square(own[f] * (1 - comes[f]) + outs[f] * comes[f], ways[f]) for f in range(count)])
    middles = np.array([(place[top][f] + ways[f] * along[f])[1] for f in range(count)])
    floors = floor * comes + np.minimum(floor, middles + own[:, 1] * wide) * (1 - comes)
    bell = np.hanning(11)[1:-1] / np.hanning(11).sum()
    for again in range(6 if floor else 0):
        # Over the floor, then without a jolt from one picture to the next.
        if again:
            smooth = np.stack([np.convolve(np.pad(outs[:, i], 4, mode="edge"), bell, "valid") for i in range(3)], 1)
            outs = np.stack([square(outs[f] * (1 - comes[f]) + smooth[f] * comes[f], ways[f]) if share[f] > 0 else outs[f] for f in range(count)])
        for f in some:
            high, least = middles[f], floors[f]
            if high + outs[f][1] * wide[f] < least - (.004 if again == 5 else 0):
                # The turn round the line from top to end that brings it up to the floor, by the side where it goes.
                up = np.array([0, 1., 0]) - ways[f][1] * ways[f]
                steep = np.linalg.norm(up)
                level = np.cross(ways[f], up / steep)
                lift = np.clip((least - high) / max(1e-6, wide[f] * steep), -1, 1)
                outs[f] = lift * up / steep + np.sqrt(1 - lift ** 2) * level * (1 if (outs[f] if last is None else last) @ level >= 0 else -1)
    for f in some:
        a, b, c, one, two, far, way = place[top][f], place[middle][f], place[end][f], ones[f], twos[f], fars[f], ways[f]
        joint = a + way * along[f] + outs[f] * wide[f]
        first = arc(b - a, joint - a)
        second = arc(first @ (c - b), a + way * far - joint)
        above = turn[PACK[top][0]][f]
        upper, lower = first @ turn[top][f], second @ first @ turn[middle][f]
        if "Foot" in limb:
            # A knee is a hinge: the thigh and the shin turn round themselves until it bends the way it can.
            down, on = (joint - a) / one, (a + way * far - joint) / two
            hinge = np.cross(down, on)
            bent = np.linalg.norm(hinge)
            if bent > .02:
                now = upper @ PACK[top][2].T @ [1., 0, 0]
                now = now - (now @ down) * down
                hinge = hinge / bent
                angle = np.arctan2(np.cross(now, hinge) @ down, now @ hinge) * soft((bent - .02) / .3) * comes[f]
                upper = spin(down, angle) @ upper
                now = lower @ PACK[middle][2].T @ [1., 0, 0]
                now = now - (now @ on) * on
                lower = spin(on, np.arctan2(np.cross(now, hinge) @ on, now @ hinge) * soft((bent - .02) / .3) * comes[f]) @ lower
        local[top][f] = above.T @ upper
        local[middle][f] = upper.T @ lower
        if "Hand" in limb:
            # The hand keeps its own turn over the ground. A foot goes with its shin: nothing stands on it yet, an ankle wrung
            # in the join turns the whole leg in the game (JointLimits).
            local[end][f] = lower.T @ turn[end][f]


def knee_front(movement, limb):
    """The way each picture's knee points (its thigh's own front, or the way it is bent)."""
    turn, place = forward(*movement)
    top, middle, end = LIMBS[limb]
    way = place[end] - place[top]
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    front = np.cross(way, turn[top] @ (PACK[top][2].T @ [1., 0, 0]))
    return front / np.linalg.norm(front, axis=1, keepdims=True)


def between(one, two, share):
    """Directions from `one` to `two`, over the ball."""
    angle = np.arccos(np.clip((one * two).sum(1), -1, 1))
    sine = np.maximum(1e-6, np.sin(angle))
    return one * (np.sin((1 - share) * angle) / sine)[:, None] + two * (np.sin(share * angle) / sine)[:, None]


def mirrored(local, hips):
    flip = np.diag([-1., 1., 1.])
    whole = {b: turn @ PACK[b][2].T for b, turn in forward(local, hips)[0].items()}

    def other(b):
        return b.replace("Left", "#").replace("Right", "Left").replace("#", "Right")
    out = {b: flip @ whole[other(b)] @ flip @ PACK[b][2] for b in whole}
    return {b: out[b] if PACK[b][0] is None else np.einsum("nji,njk->nik", out[PACK[b][0]], out[b]) for b in out if b in local}, hips * [-1, 1, 1]


def lifted(local, hips):
    """A body that lies does not go into the ground: the recorded falls do, by up to 7 cm. The whole of him comes up; where only
    the shoulder he lies on is too low, his back bends for it."""
    _, place = forward(local, hips)
    lack = np.max([least - place[b][:, 1] for b, least in LIES.items()], 0)
    bell = np.hanning(11)[1:-1] / np.hanning(11).sum()

    def gently(x):
        return np.convolve(np.pad(np.maximum(0, x), 4, mode="edge"), bell, "valid")
    hips = hips + np.outer(gently(lack), [0, 1, 0])
    turn, place = forward(local, hips)
    lack = gently(SHOULDER - np.minimum(place["LeftArm"][:, 1], place["RightArm"][:, 1]))
    for f in np.flatnonzero(lack > 0):
        way = place["Neck"][f] - place["Spine"][f]
        flat = np.linalg.norm(way[[0, 2]])
        axis = np.cross(way, [0, 1, 0]) / flat
        local["Spine"][f] = turn["Hips"][f].T @ spin(axis, lack[f] / max(.3, flat)) @ turn["Spine"][f]
    return hips


def ankles(local, hips, first, free=12, most=22):
    """A foot in the air does not point further from the fold of its knee than the game lets it (JointLimits turns the whole leg
    for what is over): in his file it does, by 10 degrees, on the way to its place."""
    turn, place = forward(local, hips)
    for top, middle, end in (LIMBS["LeftFoot"], LIMBS["RightFoot"]):
        goes = np.linalg.norm(np.gradient(place[end.replace("Foot", "ToeBase")], axis=0)[:, [0, 2]], axis=1) * FPS
        for f in range(first, len(hips)):
            up, low = place[middle][f] - place[top][f], place[end][f] - place[middle][f]
            up, low = up / np.linalg.norm(up), low / np.linalg.norm(low)
            axis = np.cross(up, low)
            if np.linalg.norm(axis) < .25 or goes[f] < .5:
                continue
            toes = square(turn[end][f] @ PACK[end][2].T @ [0, 0, 1.], low)
            ahead = np.cross(axis / np.linalg.norm(axis), -low)
            away = np.degrees(np.arctan2(np.cross(ahead, toes) @ -low, ahead @ toes))
            over = max(0, abs(away) - free)
            kept = (most - free) * (1 - np.exp(-over / (most - free)))
            back = np.radians((over - kept) * np.sign(away)) * soft((goes[f] - .5) / 1.5)
            local[end][f] = turn[middle][f].T @ spin(low, back) @ turn[end][f]


def upright(local, hips, first):
    """In his file his feet sink into the ground as he straightens up (4 cm at the end: his hips are lower than the pack's): the
    whole of him comes up with them, from the picture `first` on."""
    _, place = forward(local, hips)
    lack = np.maximum(0, -np.minimum(place["LeftToeBase"][:, 1], place["RightToeBase"][:, 1]))
    lack[:first] = 0
    bell = np.hanning(23)[1:-1] / np.hanning(23).sum()
    return hips + np.outer(np.convolve(np.pad(lack, 10, mode="edge"), bell, "valid"), [0, 1, 0])


def join(name, his, say=print):
    setup = FALLS[name]
    times, turns, way = movement_of(cm.OUT, setup["fall"])
    count = len(his[1])
    first = int(round(setup["lies"] * FPS))
    at = np.arange(first + count) / FPS
    fall, fall_hips = resampled(times, turns, way, np.minimum(at, times[-1]))
    # The game holds his hips where he falls; the way of the recording is not used.
    fall_hips = fall_hips * [0, 1, 0]
    fall_hips = lifted(fall, fall_hips)
    turned = yaw(setup["turns"])
    fall["Hips"] = turned @ fall["Hips"]
    mine, mine_hips = mirrored(*his) if setup["mirror"] else his
    mine = {b: np.concatenate([np.repeat(m[:1], first, 0), m]) for b, m in mine.items()}
    mine_hips = np.concatenate([np.repeat(mine_hips[:1], first, 0), mine_hips]) - mine_hips[0] * [1, 0, 1]
    # He is there when his hands are: his body comes to them, they hardly move.
    k = first + int(setup["join"] * FPS)
    _, a = forward(fall, fall_hips)
    mine_hips = upright(mine, mine_hips, k)
    _, b = forward(mine, mine_hips)
    weights = setup.get("hands", (.5, .5))
    off = sum(w * (a[h][first] - b[h][k]) for h, w in zip(("LeftHand", "RightHand"), weights)) * [1, 0, 1]
    off = off * setup.get("comes", 1.0)
    mine_hips = mine_hips + off
    b = {j: p + off for j, p in b.items()}
    s = soft((at - setup["lies"]) / setup["join"])
    # His feet hang from his ankles as in his file before his knees bend: in the fall they are wrung, the game would turn the leg.
    comes = soft((at - setup["lies"] + READY) / (READY + .18))
    whole = {j: slerp(fall[j], mine[j], comes if "Foot" in j or "Toe" in j else s) if j in fall else mine[j].copy() for j in mine}
    hips = fall_hips * (1 - s)[:, None] + mine_hips * s[:, None]
    for limb in LIMBS:
        # From its place in the fall to its place in his file: over the ground when it is far.
        start, end = a[limb], b[limb]
        far = np.linalg.norm((end[k] - start[first]) * [1, 0, 1])
        goal = start * (1 - s)[:, None] + end * s[:, None]
        goal[:, 1] += np.sin(np.pi * s) * min(.07, far * .2) * (1 if "Hand" in limb else .6)
        if "Hand" in limb:
            goal[:, 1] = np.maximum(goal[:, 1], WRIST * comes + np.minimum(goal[:, 1], WRIST) * (1 - comes))
        inside = (at >= setup["lies"] - READY) & (s < 1)
        if "Hand" in limb:
            # In his file his wrists are in the ground while his hands carry him (3 cm): they lie on it.
            inside |= (at >= setup["lies"]) & (end[:, 1] < WRIST)
        else:
            inside |= (at >= setup["lies"]) & (b[LIMBS[limb][1]][:, 1] < KNEE)
        fronts = last = None
        if "Foot" in limb:
            # The front of the knee goes from where it points in the fall to where it points in his file, the short way.
            one, two = (knee_front(x, limb) for x in ((fall, fall_hips), (mine, mine_hips)))
            fronts, last = between(one, two, s), two[k]
        reach(whole, hips, limb, goal, inside.astype(float), ELBOW if "Hand" in limb else KNEE, fronts, last, comes)
        say("%s %s goes %.2f m in the join" % (name, limb, far))
    ankles(whole, hips, k)
    _, made = forward(whole, hips)
    for j, least in list(LIES.items()) + [("LeftHand", .03), ("RightHand", .03), ("LeftForeArm", .045), ("RightForeArm", .045)]:
        low = made[j][first:, 1]
        if low.min() < least - .002:
            say("%s: %s is at %.3f m at %.2f s" % (name, j, low.min(), at[first + low.argmin()]))
    quats = {}
    for j, m in whole.items():
        quats[j] = glb_io.matrix_quat(m)
    say("%s: hips go %.2f m to the hands, then %s" % (name, np.linalg.norm(off), np.round(hips[-1], 2)))
    return at, quats, hips


def main(path):
    take = dict(kick="Right", hit=0, way=True, ground=.03, path=True, contact=0, length=99 / 60, slowed=1.0)
    times, turns, hips = cm.movement(path, take)
    his = {b: matrices(q) for b, q in turns.items() if b in ORDER}, hips
    if os.path.exists(OUT):
        os.remove(OUT)
    cm.own_file(OUT)
    nodes = [n["name"].split("_", 1)[-1] for n in glb_io.read_doc(OUT)["nodes"]]
    for name in FALLS:
        at, quats, way = join(name, his)
        glb_io.add_movement(OUT, name, at, {nodes.index(b): q for b, q in quats.items() if b in nodes}, way)
        nodes = [n["name"].split("_", 1)[-1] for n in glb_io.read_doc(OUT)["nodes"]]


if __name__ == "__main__":
    main(sys.argv[1])
