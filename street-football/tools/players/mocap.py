"""Reads recorded human movements (BVH files of the CMU motion capture database, converted by
B. Hahne, mocap.cs.cmu.edu) and turns them into movements of the players' skeleton.

The two skeletons do not rest in the same pose, so each bone's turn in the world is copied, after
lining up the limb directions of both rest poses."""
import numpy as np

import glb_io

UNIT = .0254 / .45  # BVH lengths to meters
BONES = {"Hips": "Hips", "Spine": "LowerBack", "Spine1": "Spine", "Spine2": "Spine1", "Neck": "Neck1", "Head": "Head"}
for _s in ("Left", "Right"):
    for _b in ("UpLeg", "Leg", "Foot", "ToeBase", "Shoulder", "Arm", "ForeArm", "Hand"):
        BONES[_s + _b] = _s + _b
CHILD = {}
for _s in ("Left", "Right"):
    for _a, _b in (("UpLeg", "Leg"), ("Leg", "Foot"), ("Foot", "ToeBase"), ("Shoulder", "Arm"), ("Arm", "ForeArm"), ("ForeArm", "Hand")):
        CHILD[_s + _a] = _s + _b


def axis_turn(axis, degrees):
    a = np.radians(degrees)
    c, s, o, i = np.cos(a), np.sin(a), np.zeros_like(a), np.ones_like(a)
    rows = {"X": [[i, o, o], [o, c, -s], [o, s, c]], "Y": [[c, o, s], [o, i, o], [-s, o, c]], "Z": [[c, -s, o], [s, c, o], [o, o, i]]}[axis]
    return np.stack([np.stack(r, -1) for r in rows], -2)


def turn(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), float(a @ b)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1.0 + c)


class Recording:
    """World turns and places of every joint, frame by frame (120 per second)."""

    def __init__(self, path):
        names, parents, offsets, channels, stack = [], [], [], [], []
        lines = open(path).read().split("\n")
        at = 0
        while not lines[at].startswith("MOTION"):
            w = lines[at].split()
            if w and w[0] in ("ROOT", "JOINT"):
                parents.append(stack[-1] if stack else -1)
                stack.append(len(names))
                names.append(w[1])
            elif w and w[0] == "End":
                stack.append(-2)
            elif w and w[0] == "OFFSET" and stack[-1] >= 0:
                offsets.append([float(v) for v in w[1:4]])
            elif w and w[0] == "CHANNELS":
                channels.append(w[2:])
            elif w and w[0] == "}":
                stack.pop()
            at += 1
        data = np.array([[float(v) for v in l.split()] for l in lines[at + 3:] if l.strip()])
        self.fps = 1.0 / float(lines[at + 2].split()[-1])
        self.names, self.rest = names, {}
        self.turns, self.places = {}, {}
        col = 0
        for i, name in enumerate(names):
            local = np.tile(np.eye(3), (len(data), 1, 1))
            shift = np.tile(np.array(offsets[i]), (len(data), 1))
            for ch in channels[i]:
                if ch.endswith("position"):
                    shift[:, "XYZ".index(ch[0])] = data[:, col]
                else:
                    local = local @ axis_turn(ch[0], data[:, col])
                col += 1
            if parents[i] < 0:
                self.turns[name], self.places[name], self.rest[name] = local, shift * UNIT, np.zeros(3)
            else:
                p = names[parents[i]]
                self.turns[name] = self.turns[p] @ local
                self.places[name] = self.places[p] + (self.turns[p] @ (np.array(offsets[i]) * UNIT)[:, None])[..., 0]
                self.rest[name] = self.rest[p] + np.array(offsets[i]) * UNIT
        self.count = len(data)

    def standing_hips(self):
        """Hips height of this person standing: legs straight, soles on the ground."""
        toe = min(self.rest[n][1] for n in ("LeftToeBase", "LeftFoot"))
        leg = sum(np.linalg.norm(self.rest[a] - self.rest[b]) for a, b in (("LeftUpLeg", "LeftLeg"), ("LeftLeg", "LeftFoot")))
        return leg - self.rest["LeftUpLeg"][1] + (self.rest["LeftFoot"][1] - toe)

    def onto(self, skeleton):
        """{bone: world turns} on the pack's skeleton (glb_io.read_skeleton)."""
        out = {}
        for bone, source in BONES.items():
            align = np.eye(3)
            if bone in CHILD:
                a, b = skeleton[bone][3], skeleton[CHILD[bone]][3]
                c, d = self.rest[source], self.rest[BONES[CHILD[bone]]]
                ways = [b - a, d - c]
                if bone.endswith("Foot"):
                    # Both rest with flat soles, but their ankles are not as high: heading only.
                    ways = [w * [1, 0, 1] for w in ways]
                align = turn(*ways)
            out[bone] = self.turns[source] @ align @ skeleton[bone][2]
        return out


class Take(Recording):
    """The same from a take written by fbx_takes.py (T-pose, 60 per second), brought to 120 per second.
    `mirror`: seen in a mirror, a left-footed movement becomes right-footed."""

    def __init__(self, path, mirror=False):
        data = np.load(path)
        flip = np.diag([-1.0, 1, 1])
        self.fps, self.names = 2 * float(data["fps"]), list(BONES.values())
        self.turns, self.places, self.rest = {}, {}, {}
        for bone, name in BONES.items():
            source = bone
            if mirror:
                source = bone.replace("Left", "Right") if "Left" in bone else bone.replace("Right", "Left")
            turn, at, rest = (data[k + source].astype(float) for k in ("turn_", "at_", "rest_"))
            if mirror:
                turn, at, rest = flip @ turn @ flip, at @ flip, flip @ rest
            between = turn[:-1] + turn[1:]
            u, _, v = np.linalg.svd(between)
            self.turns[name] = np.empty((2 * len(turn) - 1, 3, 3))
            self.turns[name][::2], self.turns[name][1::2] = turn, u @ v
            self.places[name] = np.empty((2 * len(at) - 1, 3))
            self.places[name][::2], self.places[name][1::2] = at, (at[:-1] + at[1:]) / 2
            self.rest[name] = rest
        # As in the BVH files, the hips joint is between the thighs' joints.
        self.count = len(self.places[BONES["Hips"]])

    def standing_hips(self):
        return self.rest["Hips"][1]


def play(turns, hips, skeleton, joint):
    """Places of the joints of a body (`joint`: rest places) for world turns and hips places."""
    out = {"Hips": hips}
    for bone in sorted(turns, key=lambda b: depth(b, skeleton)):
        p = skeleton[bone][0]
        if bone != "Hips":
            offset = skeleton[p][2].T @ (joint[bone] - joint[p])
            out[bone] = out[p] + (turns[p] @ offset[:, None])[..., 0]
    return out


def depth(bone, skeleton):
    n = 0
    while skeleton[bone][0] in skeleton:
        bone, n = skeleton[bone][0], n + 1
    return n
