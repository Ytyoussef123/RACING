"""Movements captured from a video by an outside program (DeepMotion: a BVH with Mixamo bone names), put in
assets/art/players/motions/motions.glb beside the others:

    python3 tools/players/captured_moves.py <file.bvh> <name> [<own.glb>]     (numpy; <name> from TAKES)

With <own.glb> the movement gets a file of its own there: branches that each add one to motions.glb cannot be joined.
A movement made in Mixamo on one of our men (FBX) is read in the same way (needs bpy, see fbx_takes.py). The file itself stays out of the project. body.json model_clips chooses which movement the game plays.
A body looks along +Z, his left is +X, the ground is y = 0 (as video_moves.py)."""
import os
import sys

import numpy as np

import glb_io

HERE = os.path.dirname(os.path.abspath(__file__))
PACK = os.path.join(HERE, "../../assets/art/players/motionforge/mouvements.glb")
OUT = os.path.join(HERE, "../../assets/art/players/motions/motions.glb")
FPS = 60
# kick: the foot that meets the ball, "after" seconds later than it is fastest. contact: when, in the movement of the game (seconds). length: of the movement.
# touch, instead of kick: when he takes a ball that comes to him, in the capture; +Z is then the way he looked before it.
# way: the ball already goes to +Z in the file. mirror: he kicks with his left foot, our clips kick with the right one. hop: keep his jumps (the file knows the ground, see solved_capture/).
# path: the way of the hips over the ground is kept too (from where he starts), for a movement whose feet go where the file has them (SidePass).
# soft: made easy to join to a run: seconds each part is smoothed over; lean, legs_lean: share of the side lean kept by the chest and by the legs (in the run-up, at the ball);
# lift: an arm held so many degrees higher than recorded, coming, there, there, gone (seconds of the capture).
#   hips: (height he runs at, share kept of how far the hips go under or over it).
# slowed: how many times slower than life the video is (here a step lasts 1.0 s and the knee 0.33 s to straighten, as at 24 pictures a second of a film of 60).
TAKES = {"passe_longue_deepmotion": dict(kick="Right", after=.07, contact=.45, length=1.3, slowed=2.5),
         "centre_course_deepmotion": dict(kick="Right", after=.07, contact=.45, length=1.3, slowed=2.5),
         "controle_face_deepmotion": dict(touch=1.55, contact=.45, length=1.1, slowed=2.5),
         "centre_aile_video": dict(kick="Right", hit=.6, way=True, hop=True, contact=.6, length=1.35, slowed=1.0),
         # The volley of the user's video (2026-12-27), re-timed to the video (football/volley/volley_retimed.bvh): the foot meets
         # the ball 0.09 s of the video after it is fastest; the video is 2.5 times slower than life.
         "volee_deepmotion": dict(kick="Right", after=.09, contact=.45, length=1.3, slowed=2.5),
         # The user's shot at a jog (2026-12-28, Mixamo "Strike Foward Jog", made on the striker): real speed, 60 pictures a second.
         # The foot is lowest and fastest at picture 24.5. His two other files are this one mirrored, and mirrored on the spot.
         "frappe_footing": dict(kick="Right", hit=24.5 / 60, way=True, hop=True, contact=.4, length=1.29, slowed=1.0,
                                # His left hand went 2 cm into the thigh that comes up (pictures 30 to 36): that arm is a little higher there.
                                lift=dict(arm="Left", degrees=5, at=(.42, .52, .6, .72))),
         # The user's passes (2026-12-28, Mixamo "Soccer Pass", made on his detailed player): see side_passes.py.
         **{"passe_cote_%d" % way: dict(kick="Right", hit=hit / 60, way=True, hop=True, path=True, mirror=left, contact=.4, length=1.6, slowed=1.0)
            for way, hit, left in ((0, 26.6, True), (20, 25, False), (40, 23.8, True), (55, 22.6, False))},
         # The user's little chips on the run (2026-12-28, Mixamo "Chip" to "Chip 3", made on his detailed player): real speed. There is no ball
         # in the files: it is where the toes get under it, low and still fast, just after the foot is fastest (pictures 28 and 23).
         # Chip (1 is its mirror): the ball goes 40 degrees across him, to his left. Chip 3 (2 is its mirror): straight on.
         "pique_aile": dict(kick="Right", hit=30.6 / 60, way=True, hop=True, contact=.45, length=1.4, slowed=1.0),
         "pique_devant": dict(kick="Right", hit=24.6 / 60, way=True, hop=True, contact=.4, length=1.4, slowed=1.0),
         # The user's slide tackle (2026-12-28, Mixamo "Soccer Tackle", made on his full model): real speed, 60 pictures a second, whole.
         # 0 is its first picture. ground: how high the ball of a foot that stands is in the file (m); he lies down, his feet do not tell.
         # The file for the other leg is this one mirrored.
         "tacle_glisse": dict(kick="Right", hit=0, way=True, ground=.03, contact=0, length=1.765, slowed=1.0)}


def read_bvh(path):
    """Names, parents, offsets, channels, one row of numbers per frame, seconds per frame."""
    names, parents, offsets, channels, open_ones = [], [], [], [], []
    now = -1
    with open(path) as f:
        lines = f.read().split("\n")
    at = 0
    while not lines[at].startswith("MOTION"):
        word = lines[at].split()
        at += 1
        if not word:
            continue
        if word[0] in ("ROOT", "JOINT"):
            names.append(word[1])
            parents.append(open_ones[-1] if open_ones else -1)
            offsets.append([0, 0, 0])
            channels.append([])
            now = len(names) - 1
        elif word[0] == "End":
            now = -2
        elif word[0] == "{":
            open_ones.append(now)
        elif word[0] == "}":
            open_ones.pop()
        elif word[0] == "OFFSET" and now >= 0:
            offsets[now] = [float(v) for v in word[1:]]
        elif word[0] == "CHANNELS":
            channels[now] = word[2:]
    count = int(lines[at + 1].split()[1])
    rows = np.array([[float(v) for v in line.split()] for line in lines[at + 3:at + 3 + count]])
    return names, parents, np.array(offsets), channels, rows, float(lines[at + 2].split()[-1])


def about(axis, angle):
    c, s, one, no = np.cos(angle), np.sin(angle), np.ones_like(angle), np.zeros_like(angle)
    rows = {"X": [one, no, no, no, c, -s, no, s, c], "Y": [c, no, s, no, one, no, -s, no, c], "Z": [c, -s, no, s, c, no, no, no, one]}
    return np.stack(rows[axis], -1).reshape(-1, 3, 3)


def world(path):
    if path.endswith(".fbx"):
        import fbx_takes
        take = fbx_takes.read(path)
        return {b: take["turn_" + b].astype(float) for b in fbx_takes.BONES}, {b: take["at_" + b].astype(float) for b in fbx_takes.BONES}, 1 / take["fps"]
    names, parents, offsets, channels, rows, step = read_bvh(path)
    turn, place, k = [], [], 0
    for j, parent in enumerate(parents):
        local, at = np.tile(np.eye(3), (len(rows), 1, 1)), np.tile(offsets[j], (len(rows), 1))
        for name in channels[j]:
            if name.endswith("position"):
                at[:, "XYZ".index(name[0])] = rows[:, k]
            else:
                local = local @ about(name[0], np.radians(rows[:, k]))
            k += 1
        turn.append(local if parent < 0 else turn[parent] @ local)
        place.append(at if parent < 0 else place[parent] + np.einsum("nij,nj->ni", turn[parent], at))
    return dict(zip(names, turn)), dict(zip(names, place)), step


def mirrored(turn, place):
    """The same movement with left and right exchanged (the file's skeleton is the same on both sides)."""
    def other(b):
        return b.replace("Left", "#").replace("Right", "Left").replace("#", "Right")
    flip = np.diag([-1., 1., 1.])
    return {b: flip @ turn[other(b)] @ flip for b in turn}, {b: place[other(b)] @ flip for b in place}


def smoothed(q, width):
    """Quaternions in a row, each mixed with its neighbours (a bell `width` pictures wide)."""
    if width <= 0:
        return q
    far = int(np.ceil(width * 3))
    bell = np.exp(-.5 * (np.arange(-far, far + 1) / width) ** 2)
    padded = np.pad(q, ((far, far), (0, 0)), mode="edge")
    out = np.stack([np.convolve(padded[:, c], bell / bell.sum(), "valid") for c in range(q.shape[1])], 1)
    return out / np.linalg.norm(out, axis=1, keepdims=True)


def movement(path, take):
    """times, {bone name: quaternions}, hips: from the capture, at the speed of life."""
    turn, place, step = world(path)
    if take.get("mirror"):
        turn, place = mirrored(turn, place)
    pack = glb_io.read_skeleton(PACK)
    count = len(place["Hips"])
    if "touch" in take:
        hit = int(round(take["touch"] / step))
        way = turn["Hips"][:int(hit * .8), :, 2].mean(0)
    else:
        speed = np.gradient(place[take["kick"] + "ToeBase"], step, axis=0)
        hit = take["hit"] / step if "hit" in take else int(np.linalg.norm(speed[:, [0, 2]], axis=1).argmax())
        # The way the ball goes becomes +Z.
        way = np.array([0, 0, 1.]) if take.get("way") else speed[max(0, hit - 1):hit + 2].mean(0)
    straight = about("Y", np.array([-np.arctan2(way[0], way[2])]))[0]
    chest = straight @ turn["Hips"][int(round(hit))][:, 2]
    print("contact at %.2f s of the capture, hips turned %.0f degrees" % (hit * step, np.degrees(np.arctan2(chest[0], chest[2]))))
    bones = [b for b in pack if b in turn or pack[b][0] in turn]
    whole = {b: straight @ turn[b] @ pack[b][2] for b in bones if b in turn}
    times = np.arange(0, take["length"] + 1e-6, 1 / FPS)
    at = np.clip(((times - take["contact"]) * take["slowed"] + take.get("after", 0)) / step + hit, 0, count - 1.001)
    soft = take.get("soft", {})
    # Little of the side lean in the run-up, more at the ball.
    to_ball = np.clip(((np.arange(count) - hit) * step + .24) / .2, 0, 1)
    to_ball = to_ball * to_ball * (3 - 2 * to_ball)
    kept = lambda pair: pair[0] + (pair[1] - pair[0]) * to_ball
    if "lean" in soft:
        # The spine carries less of the side lean: the whole trunk stands more upright over the hips.
        for b in ("Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "RightShoulder", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftHand", "RightHand"):
            if b in whole:
                up = (straight @ turn["Spine2"])[:, :, 1]
                back = about("Z", np.arctan2(up[:, 0], up[:, 1]) * (1 - kept(soft["lean"])) * (.4 if b == "Spine" else .7 if b == "Spine1" else 1))
                whole[b] = back @ whole[b]
    if "legs_lean" in soft:
        # The legs hang less to one side of the hips: the game's ball is in front of him, not beside him.
        off = np.mean([(place[s + "Foot"] - place["Hips"]) @ straight.T for s in ("Left", "Right")], 0)
        away = smoothed(np.stack([off[:, 0], np.full(len(off), np.median(-off[:, 1]))], 1), .05 / step)
        roll = about("Z", -np.arctan2(away[:, 0], away[:, 1]) * (1 - kept(soft["legs_lean"])))
        for b in [s + part for s in ("Left", "Right") for part in ("UpLeg", "Leg", "Foot", "ToeBase")]:
            if b in whole:
                whole[b] = roll @ whole[b]
    if "lift" in take:
        arm, when = take["lift"]["arm"], np.arange(count) * step
        much = np.interp(when, take["lift"]["at"], (0, 1, 1, 0)) ** 2
        out = (place[arm + "Hand"] - place[arm + "Arm"]) @ straight.T
        axis = np.cross(out, [0, 1., 0])
        axis /= np.linalg.norm(axis, axis=1, keepdims=True)
        half = np.radians(take["lift"]["degrees"]) * (much * (3 - 2 * np.sqrt(much)))[:, None] / 2
        up = np.stack([glb_io.quat_matrix(q) for q in np.concatenate([axis * np.sin(half), np.cos(half)], 1)])
        for b in (arm + "Arm", arm + "ForeArm", arm + "Hand"):
            whole[b] = up @ whole[b]
    turns = {}
    for b in bones:
        if b in whole:
            parent = pack[b][0]
            q = glb_io.matrix_quat(whole[b] if parent not in whole else whole[parent].transpose(0, 2, 1) @ whole[b])
            for i in range(1, len(q)):
                if q[i] @ q[i - 1] < 0:
                    q[i] = -q[i]
            part = "legs" if any(w in b for w in ("Leg", "Foot", "Toe")) else "arms" if any(w in b for w in ("Arm", "Hand", "Shoulder")) else "trunk"
            q = smoothed(q, soft.get(part, 0) / step)
            i = at.astype(int)
            k = (at - i)[:, None]
            q = q[i] * (1 - k) + q[i + 1] * k
            turns[b] = q / np.linalg.norm(q, axis=1, keepdims=True)
    # The hips as high as the lower foot asks for.
    low = []
    for f in range(len(times)):
        here = {}
        for side in ("Left", "Right"):
            chain = ["Hips", side + "UpLeg", side + "Leg", side + "Foot", side + "ToeBase"]
            m, p = np.eye(3), np.zeros(3)
            for b, child in zip(chain, chain[1:]):
                m = m @ glb_io.quat_matrix(turns[b][f])
                p = p + m @ pack[b][2].T @ (pack[child][3] - pack[b][3])
                here[child] = p[1] - pack[child][3][1]
        low.append(min(here[s + b] for s in ("Left", "Right") for b in ("Foot", "ToeBase")))
    window = np.hanning(7) / np.hanning(7).sum()
    low = -np.array(low)
    if take.get("hop") or "ground" in take:
        # The file knows the ground and how the hips go over it: their own path, in our man's size (the lower foot
        # alone would drop them 15 cm at each picture where both feet are in the air).
        chain = ("LeftUpLeg", "LeftLeg", "LeftFoot")
        size = np.linalg.norm(pack[chain[0]][3] - pack[chain[2]][3]) / sum(np.linalg.norm(place[a][0] - place[b][0]) for a, b in zip(chain, chain[1:]))
        path = (np.interp(at, np.arange(count), place["Hips"][:, 1]) - take.get("ground", 0)) * size
        low = path if "ground" in take else path + np.median(low - path)
        if "hips" in soft:
            low = soft["hips"][0] + (low - soft["hips"][0]) * soft["hips"][1]
    height = np.convolve(np.pad(low, 3, mode="edge"), window, "valid")
    flat = np.zeros((2, len(times)))
    if take.get("path"):
        there = (place["Hips"] - place["Hips"][0]) @ straight.T * size
        flat = [np.interp(at, np.arange(count), there[:, c]) for c in (0, 2)]
    return times, turns, np.stack([flat[0], height, flat[1]], 1)


def own_file(path):
    """An empty file for movements, with the skeleton of motions.glb."""
    skeleton = glb_io.read_skeleton(OUT)
    names, bones = list(skeleton), []
    for b, (above, turn, world, at) in skeleton.items():
        up, start = (skeleton[above][2], skeleton[above][3]) if above else (np.eye(3), np.zeros(3))
        whole = np.eye(4)
        whole[:3, :3], whole[:3, 3] = world, at
        bones.append((b, names.index(above) if above else -1, turn, up.T @ (at - start), whole))
    # Godot makes a skeleton only of bones that hold a skin: one tiny triangle wears it.
    dot = dict(pos=np.array([[0, 0, 0], [.001, 0, 0], [0, .001, 0]]), nrm=np.tile([0, 0, 1.0], (3, 1)), uv=np.zeros((3, 2)),
               col=np.ones((3, 4)), joints=np.zeros((3, 4)), weights=np.tile([1.0, 0, 0, 0], (3, 1)), idx=np.array([0, 1, 2]))
    glb_io.write_glb(path, bones, {"point": dot})


def main(path, name, out=OUT):
    times, turns, hips = movement(path, TAKES[name])
    print("hips from %.2f to %.2f m" % (hips[:, 1].min(), hips[:, 1].max()))
    if not os.path.exists(out):
        own_file(out)
    doc = glb_io.read_doc(out)
    nodes = [n["name"].split("_", 1)[-1] for n in doc["nodes"]]
    glb_io.add_movement(out, name, times, {nodes.index(b): q for b, q in turns.items() if b in nodes}, hips)


if __name__ == "__main__":
    main(*sys.argv[1:4])
