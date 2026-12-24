"""Movements of real people followed image by image in a video (track_video.py), put on the players'
skeleton. Nothing is posed by hand: only the clock is changed, because the videos are slower than the game.

A body looks along +Z, his left is +X, the ground is y = 0 (as keyed_moves.py)."""
import json
import os

import numpy as np

import mocap
from keyed_moves import FPS, _leg, _unit

HERE = os.path.dirname(os.path.abspath(__file__))
# "ahead": the way he looks in the image (1 right, -1 left). "stand": the foot that holds him.
# "face": a video of the same movement seen from the front and how many seconds later it happens there: it gives
# what goes to his left or right, which the side view can only guess.
# "kicker_ahead": seconds of the video when the right leg is the one in front: the tracker takes one leg for the
# other when they cross, this puts them right.
# "clock": [seconds in the movement, seconds in the video].
TAKES = {
    # Contact at 0.5 s, the ball is let go at 0.8 s, then he walks on.
    "controle_aerien": dict(ahead=1, stand="Left", clock=[[0, 1.75], [.5, 3.45], [.8, 4.25], [1.2, 5.3]]),
    # At the speed of the video, contact at 1.8 s; a kick is fast, so it is smoothed much less.
    "passe_longue_video": dict(ahead=1, stand="Left", soft=5, face=("passe_longue_face", 2.9), clock=[[0, 1.35], [.45, 1.8], [1.3, 2.65]]),
    # A cross of a ball that lies still (the video turned left to right: he kicks with the left foot in it). It is a
    # slow motion, 4 times too slow until the contact at 2.42 s; the foot is put down 0.24 s before it.
    "centre_arret": dict(ahead=1, stand="Left", soft=5, kicker_ahead=(2.3, 4.9),
                         clock=[[0, .75], [.21, 1.38], [.45, 2.42], [.62, 2.8], [.95, 3.7], [1.3, 4.6]]),
    # A cross on the run (turned and slowed down like the one above), contact at 4.25 s of the video.
    "centre_course": dict(ahead=1, stand="Left", soft=5, clock=[[0, 2.85], [.24, 3.57], [.45, 4.25], [.62, 4.7], [.95, 5.55], [1.3, 6.4]]),
}
SOFT = 13  # images of the smoothing window (cubic, so the peaks stay), unless "soft" is given
WIDER = 1.35  # the tracker's hips and shoulders are farther apart than the joints of the players
HEAD_TURN = .5  # the tracker turns a head seen from the side too much toward the camera
NOSE_DROP = 14  # degrees the nose is lower than the ears when he looks straight ahead


def _calm(values, soft):
    """Without the images where the tracker jumps for an instant, then Savitzky-Golay smoothing."""
    values = np.concatenate([values[:1], np.median([values[:-2], values[1:-1], values[2:]], axis=0), values[-1:]])
    half = soft // 2
    x = np.arange(-half, half + 1)
    kernel = np.linalg.pinv(np.vander(x, 4, increasing=True))[0]
    wide = np.concatenate([2 * values[:1] - values[half:0:-1], values, 2 * values[-1:] - values[-2:-half - 2:-1]])
    return np.apply_along_axis(lambda v: np.convolve(v, kernel[::-1], "valid"), 0, wide)


def _clock(points, at):
    """The time in the video at each time of the movement: a smooth curve that never goes back."""
    t, v = np.array(points, dtype=float).T
    step = np.diff(v) / np.diff(t)
    slope = np.concatenate([step[:1], 2 * step[:-1] * step[1:] / (step[:-1] + step[1:]), step[-1:]])
    i = np.clip(np.searchsorted(t, at, side="right") - 1, 0, len(t) - 2)
    h = t[i + 1] - t[i]
    u = (at - t[i]) / h
    return ((2 * u**3 - 3 * u**2 + 1) * v[i] + (u**3 - 2 * u**2 + u) * h * slope[i]
            + (-2 * u**3 + 3 * u**2) * v[i + 1] + (u**3 - u**2) * h * slope[i + 1])


def _frame(left, up):
    """The turn of a body part whose left and up ways are these (up is kept)."""
    up = _unit(up)
    ahead = _unit(np.cross(left, up))
    return np.stack([np.cross(up, ahead), up, ahead], 1)


def _between(a, b, share):
    """A turn part of the way from a to b."""
    mix = a * (1 - share) + b * share
    return _frame(mix[:, 0], mix[:, 1])


def _legs_right(images, names, first, last):
    """The right leg is the one whose foot is in front between these images; the whole leg is exchanged."""
    right, left = ([names.index(s + n) for n in ("UpLeg", "Leg", "Foot", "Heel", "ToeBase")] for s in ("Right", "Left"))
    for f in range(first, min(last, len(images))):
        if images[f, right[2], 0] < images[f, left[2], 0]:
            images[f, right + left] = images[f, left + right]


def _joints(name, clock, soft, ahead=None):
    """Places in the image (up is +) and guessed places in space of the joints at these seconds of a video."""
    with open(os.path.join(HERE, "video", name + ".json"), encoding="utf-8") as f:
        seen = json.load(f)
    images = np.array(seen["images"], dtype=float)
    if ahead:
        _legs_right(images, seen["joints"], *(int((t - seen["first"]) * seen["fps"]) for t in ahead))
    images = _calm(images, soft)
    frame = (clock - seen["first"]) * seen["fps"]
    images = np.stack([np.stack([np.interp(frame, np.arange(len(images)), images[:, j, k]) for k in range(5)], -1)
                       for j in range(images.shape[1])], 1)
    return ({n: images[:, j, :2] * [1, -1] for j, n in enumerate(seen["joints"])},
            {n: images[:, j, 2:] for j, n in enumerate(seen["joints"])})


def play(name):
    take = TAKES[name]

    def movement(skeleton, joint):
        at = np.arange(0, take["clock"][-1][0], 1 / FPS)
        clock = _clock(take["clock"], at)
        flat, deep = _joints(name, clock, take.get("soft", SOFT), take.get("kicker_ahead"))
        size = {s: [np.linalg.norm(joint[s + a] - joint[s + b]) for a, b in (("UpLeg", "Leg"), ("Leg", "Foot"))] for s in ("Left", "Right")}
        # Meters per pixel: the leg he stands on is as long as the player's.
        stand = take["stand"]

        def scale(flat):
            long = sum(np.linalg.norm(flat[stand + a] - flat[stand + b], axis=1) for a, b in (("UpLeg", "Leg"), ("Leg", "Foot")))
            return sum(size[stand]) / np.percentile(long, 90)

        meters = scale(flat)
        face = None
        if "face" in take:
            face = _joints(take["face"][0], clock + take["face"][1], take.get("soft", SOFT))[0]
            face = {n: v[:, 0] * scale(face) for n, v in face.items()}

        def way(a, b, sure=True):
            """From joint a to joint b. The image is surer than the depth: it gives the plane it shows."""
            d = deep[b] - deep[a]
            if sure:
                d[:, :2] = (flat[b] - flat[a]) * meters
            out = np.stack([-d[:, 2], d[:, 1], d[:, 0]], 1) * [take["ahead"], 1, take["ahead"]]
            if sure and face:
                out[:, 0] = face[b] - face[a]
            return out

        def line(k, wide):
            """From the right to the left hip or shoulder. The tracker sees them too flat: how narrow they look
            in the image tells how far they are turned."""
            d = way("Right" + k, "Left" + k)
            if face:
                return d
            d[:, 0] = np.sign(np.median(d[:, 0])) * np.sqrt(np.maximum(wide**2 - d[:, 1]**2 - d[:, 2]**2, (.3 * wide)**2))
            return d

        middle = {k: (deep["Left" + k] + deep["Right" + k]) / 2 for k in ("Arm", "UpLeg", "Ear")}
        flat_middle = {k: (flat["Left" + k] + flat["Right" + k]) / 2 for k in ("Arm", "UpLeg", "Ear")}
        for k in middle:
            deep["Middle" + k], flat["Middle" + k] = middle[k], flat_middle[k]
            if face:
                face["Middle" + k] = (face["Left" + k] + face["Right" + k]) / 2
        spine, nose = way("MiddleUpLeg", "MiddleArm"), way("MiddleEar", "Nose", False)
        hip_line, shoulder_line = (line(k, WIDER * np.linalg.norm(joint["Left" + k] - joint["Right" + k])) for k in ("UpLeg", "Arm"))
        ear_line = way("RightEar", "LeftEar", False)
        yaw = np.degrees(np.arctan2(-ear_line[:, 2], ear_line[:, 0]))
        back = mocap.axis_turn("Y", -yaw * (1 - HEAD_TURN))
        nose, ear_line = ((back @ v[:, :, None])[..., 0] for v in (nose, ear_line))
        legs = {s: [way(s + "UpLeg", s + "Leg"), way(s + "UpLeg", s + "Foot"), way(s + "Heel", s + "ToeBase")] for s in ("Left", "Right")}
        arms = {s: [way(s + "Arm", s + "ForeArm"), way(s + "ForeArm", s + "Hand")] for s in ("Left", "Right")}

        turns, hips = {b: [] for b in mocap.BONES}, np.zeros((len(at), 3))
        for f in range(len(at)):
            chest = _frame(shoulder_line[f], spine[f])
            pelvis = _frame(hip_line[f], _unit(spine[f]) + np.array([0, 1.0, 0]))
            drop = mocap.axis_turn("X", np.array(-float(NOSE_DROP)))
            head = _frame(ear_line[f], np.cross(nose[f], ear_line[f])) @ drop
            world = {"Hips": pelvis, "Spine": _between(pelvis, chest, .35), "Spine1": _between(pelvis, chest, .7), "Spine2": chest,
                     "Neck": _between(chest, head, .5), "Head": head, "LeftShoulder": chest, "RightShoulder": chest}
            feet = {}
            for s in ("Left", "Right"):
                knee, ankle, sole = (w[f] for w in legs[s])
                hip = pelvis @ (joint[s + "UpLeg"] - joint["Hips"])
                feet[s] = hip + ankle * min(1.0, sum(size[s]) * .995 / np.linalg.norm(ankle))
                # A straight leg does not say where the knee points: then the foot does.
                line = _unit(ankle)
                out = knee - line * (knee @ line)
                points = out * [1, 0, 1] * 4 + _unit(sole * [1, 0, 1]) * .35 + np.array([0, 0, .15])
                world[s + "UpLeg"], world[s + "Leg"] = _leg(hip, feet[s], [points[0], points[2]], *size[s])
                rest = _unit((joint[s + "ToeBase"] - joint[s + "Foot"]) * [1, 0, 1])
                heading, tilt = np.arctan2(sole[0], sole[2]), np.arcsin(np.clip(_unit(sole)[1], -1, 1))
                own = np.arctan2(rest[0], rest[2])
                world[s + "Foot"] = world[s + "ToeBase"] = (mocap.axis_turn("Y", np.degrees(heading)) @ mocap.axis_turn("X", -np.degrees(tilt))
                                                            @ mocap.axis_turn("Y", -np.degrees(own)))
                level = _unit(joint[s + "ForeArm"] - joint[s + "Arm"])
                upper, fore = arms[s][0][f], arms[s][1][f]
                world[s + "Arm"] = mocap.turn(chest @ level, upper) @ chest
                world[s + "ForeArm"] = world[s + "Hand"] = mocap.turn(world[s + "Arm"] @ level, fore) @ world[s + "Arm"]
            # The ground is under the lower foot.
            hips[f, 1] = joint["LeftFoot"][1] - min(feet["Left"][1], feet["Right"][1])
            for b, m in world.items():
                turns[b].append(m @ skeleton[b][2])
        return {b: np.stack(m) for b, m in turns.items()}, hips, FPS
    return movement


MOVEMENTS = {name: play(name) for name in TAKES}
