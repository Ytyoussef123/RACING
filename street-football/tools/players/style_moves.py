"""Puts recordings of the 100STYLE dataset (Ian Mason, ianxmason.com/100style, CC BY 4.0) on our players' skeleton, for the trial
scene tests/recording_film.gd. From street-football/:

    python -I tools/players/style_moves.py <folder of the .bvh files> <out.json> [<body.glb>]     (numpy)

<body.glb>: the man who wears them (his own lengths, or his feet slide); none: the skeleton of the movements' pack.

Each piece of PIECES becomes the turns of his bones 60 times a second, and the way of his hips over the court (m, as long as his own legs
make it). Nothing is written in the project: a movement that is taken goes into a .glb (captured_moves.add_movement), as the others.
fast: played so many times faster. way: degrees he looks at the start (0: +X)."""
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import bone_map  # noqa: E402
import captured_moves  # noqa: E402
import glb_io  # noqa: E402
import mocap  # noqa: E402
import warm_ups  # noqa: E402

FPS = 60
# How far a back may lean forward (degrees), more than when he stands: our players stand up straight.
LEANS = 5.0
# Our bone -> the recording's joint.
JOINTS = bone_map.names("100style")
# Where he only stands.
STANDS = ("ID", 6.0, 26.0)
# name: file, from, to (seconds).
PIECES = {
    "first_steps": ("FR", 4.75, 6.6), "stop_walk": ("FW", 96.7, 99.2), "stop_then_back": ("TR1", 10.0, 13.6), "back_then_forward": ("TR1", 13.0, 16.2),
    "forward_then_side": ("TR1", 37.3, 40.1), "side_change": ("SR", 45.0, 48.2), "side_change_2": ("SR", 13.1, 15.8), "side_left": ("SR", 8.7, 10.3),
    "side_right": ("SR", 44.8, 46.4), "backward": ("BR", 7.8, 9.9), "turn_jog": ("FR", 15.8, 18.0), "jog": ("FR", 7.6, 9.6), "walk": ("FW", 84.0, 87.0),
    "side_walk": ("SW", 60.0, 63.0), "idle": ("ID", 8.0, 16.0)}


class Style(mocap.Recording):
    """A recording with this dataset's joints (centimetres, 60 pictures a second)."""

    def __init__(self, path):
        unit, mocap.UNIT = mocap.UNIT, .01
        super().__init__(path)
        mocap.UNIT = unit

    def onto(self, skeleton, stands):
        """`stands` (standing): what each level of his trunk shows when he only stands is taken off, or our men lean forward."""
        bones, mocap.BONES = mocap.BONES, JOINTS
        was = {JOINTS[b]: self.turns[JOINTS[b]] for b in stands}
        self.turns.update({JOINTS[b]: self.turns[JOINTS[b]] @ m.T for b, m in stands.items()})
        out = super().onto(skeleton)
        self.turns.update(was)
        mocap.BONES = bones
        return out

    def standing(self, start, end):
        """{bone of the trunk: how it is turned while he stands, seen from where his hips look}"""
        i, j = int(start * self.fps), int(end * self.fps)
        look = self.turns["Hips"][i:j, :, 2]
        back = mocap.axis_turn("Y", -np.degrees(np.arctan2(look[:, 0], look[:, 2])))
        out = {}
        for bone in ("Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"):
            u, _, v = np.linalg.svd((back @ self.turns[JOINTS[bone]][i:j]).mean(0))
            out[bone] = u @ v
            m = out[bone]
            print("    %-7s standing: %.0f degrees ahead, %.0f aside, %.0f turned" % (bone, np.degrees(np.arctan2(m[2, 1], m[1, 1])), np.degrees(np.arctan2(m[0, 1], m[1, 1])), np.degrees(np.arctan2(m[0, 2], m[2, 2]))))
        return out

    def floor(self):
        """How high the ball of a foot and his ankle are while it stands still (the ground itself: pushing off, the recorded joint goes some cm lower than
        where it stood, and with that lowest place as the ground his men stood 5 cm over it)."""
        high = []
        for side in ("Left", "Right"):
            toe = self.places[side + "Toe"]
            goes = np.linalg.norm(np.gradient(toe[:, [0, 2]], axis=0), axis=1) * self.fps
            flat = np.abs(toe[:, 1] - self.places[side + "Ankle"][:, 1]) < 1.15 * np.abs(self.rest[side + "Toe"][1] - self.rest[side + "Ankle"][1])
            high.append(np.stack([toe, self.places[side + "Ankle"]], 1)[(goes < .08) & flat, :, 1])
        return np.median(np.concatenate(high), 0)

    def leg(self):
        return sum(np.linalg.norm(self.rest[a] - self.rest[b]) for a, b in (("LeftHip", "LeftKnee"), ("LeftKnee", "LeftAnkle")))


def on_him(rec, start, end, skeleton, joint, stands):
    """World turns and hips of a piece, his first look to +Z, his first place under (0, 0)."""
    i, j = int(round(start * rec.fps)), int(round(end * rec.fps))
    size = sum(np.linalg.norm(joint[a] - joint[b]) for a, b in (("LeftUpLeg", "LeftLeg"), ("LeftLeg", "LeftFoot"))) / rec.leg()
    whole = rec.onto(skeleton, stands)
    look = (whole["Hips"][i:i + 20] @ skeleton["Hips"][2].T)[:, :, 2].mean(0)
    straight = mocap.axis_turn("Y", np.array(-np.degrees(np.arctan2(look[0], look[2]))))
    rec.straight = straight
    turns = {b: straight @ m[i:j] for b, m in whole.items()}
    hips = (rec.places["Hips"][i:j] - rec.places["Hips"][i] * [1, 0, 1]) @ straight.T * size
    return turns, hips, size


def feet_there(rec, start, end, turns, size, skeleton, joint):
    """His feet where the recorded person set them, at his size: thigh and shin are found again from hip to ankle, the knee on the side
    where it was. Copying the turns alone, a foot on the ground went along at 0.2 to 0.5 m/s."""
    i, j = int(round(start * rec.fps)), int(round(end * rec.fps))
    straight = rec.straight
    floor, ankle_floor = rec.floor()
    first = rec.places["Hips"][i] * [1, 0, 1]
    out = dict(turns)
    places = lambda name: (rec.places[name][i:j] - first) @ straight.T * size
    # His thighs hang where the recorded person's do: our hips bone is higher than that.
    middle = (joint["LeftUpLeg"] + joint["RightUpLeg"]) / 2 - joint["Hips"]
    hips = (places("LeftHip") + places("RightHip")) / 2 - turns["Hips"] @ skeleton["Hips"][2].T @ middle
    # The ball of the foot as high over the court as his own shoe wants it.
    lift = joint["LeftToeBase"][1] - floor * size
    # His hips as high over his ankles as the recorded person's: on a lower shoe his leg would not reach the ground.
    lower = joint["LeftFoot"][1] - ankle_floor * size
    hips[:, 1] += lower
    for s in ("Left", "Right"):
        hip, knee, ankle, ball = (joint[s + b] for b in ("UpLeg", "Leg", "Foot", "ToeBase"))
        long, short = np.linalg.norm(knee - hip), np.linalg.norm(ankle - knee)
        foot = turns[s + "Foot"] @ skeleton[s + "Foot"][2].T
        # From where the ball of his foot is, back to his ankle.
        there = places(s + "Toe") + [0, lift, 0]
        there[:, 1] = np.maximum(there[:, 1], ball[1])
        goal = there - (foot @ (ball - ankle))
        top = hips + (turns["Hips"] @ skeleton["Hips"][2].T @ (hip - joint["Hips"]))
        line = goal - top
        far = np.linalg.norm(line, axis=1, keepdims=True)
        line = line / far
        far = np.minimum(far, .9985 * (long + short))
        was = (places(s + "Knee") + [0, lower, 0]) - top
        bend = was - line * np.sum(was * line, 1, keepdims=True)
        ahead = (turns["Hips"] @ skeleton["Hips"][2].T)[:, :, 2]
        ahead = ahead - line * np.sum(ahead * line, 1, keepdims=True)
        bend = bend + ahead * .02
        bend /= np.linalg.norm(bend, axis=1, keepdims=True)
        along = (far ** 2 + long ** 2 - short ** 2) / (2 * far)
        side = np.sqrt(np.maximum(0, long ** 2 - along ** 2))
        there = top + line * along + bend * side
        end_at = top + line * far
        for bone, a, b, way in (("UpLeg", top, there, knee - hip), ("Leg", there, end_at, ankle - knee)):
            now = turns[s + bone] @ skeleton[s + bone][2].T
            out[s + bone] = np.stack([mocap.turn(now[f] @ way, b[f] - a[f]) @ now[f] for f in range(len(hips))]) @ skeleton[s + bone][2]
    return out, hips


def main(folder, out, body=captured_moves.PACK):
    skeleton = glb_io.read_skeleton(body)
    joint = {b: v[3] for b, v in skeleton.items()}
    recs, written = {STANDS[0]: Style(os.path.join(folder, "Neutral_%s.bvh" % STANDS[0]))}, {}
    stands = recs[STANDS[0]].standing(*STANDS[1:])
    for name, (take, start, end) in PIECES.items():
        if take not in recs:
            recs[take] = Style(os.path.join(folder, "Neutral_%s.bvh" % take))
        rec = recs[take]
        turns, hips, size = on_him(rec, start, end, skeleton, joint, stands)
        print(name, "size %.3f" % size)
        turns = warm_ups.upright(turns, skeleton, joint, LEANS)
        turns, hips = feet_there(rec, start, end, turns, size, skeleton, joint)
        bones = [b for b in skeleton if b in turns]
        local = {}
        for b in bones:
            above = skeleton[b][0]
            local[b] = np.round(glb_io.matrix_quat((np.swapaxes(turns[above], 1, 2) if above in turns else np.eye(3)) @ turns[b]), 5).tolist()
        written[name] = {"hips": np.round(hips, 4).tolist(), "turns": local, "size": size}
    json.dump({"fps": FPS, "rest": joint["Hips"].tolist(), "moves": written}, open(out, "w"))


if __name__ == "__main__":
    main(*sys.argv[1:4])
