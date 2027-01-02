"""Writes assets/art/players/motions/warm_up.glb: what the players do before the kick-off (WarmUp), each one a real
person who warms up, recorded: CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu), free to use, BVH conversion
by B. Hahne. From street-football/, with the BVH files of TAKES in one folder:

    python -I tools/players/warm_ups.py <folder of the .bvh files>     (numpy)

A file of its own: branches that each add a movement to motions.glb cannot be joined.
pieces: parts of the recording (seconds), each joined to the next over `join` seconds where he stands in the same way:
a long stretch is held shorter. face: the moment (s) at which his hips look straight ahead (+Z).
quicker: played so many times faster; what he leaps is that much squared lower, as a body that falls.
share: how much of the movement is kept, around how he stands at its beginning: he bends less when he lands.
leans: how far his back may lean forward (degrees), more than when he stands. Players stand up straight here.
down: the farthest he looks down (degrees): the recorded people watched their feet more than a player does.
Hips: x and z are kept, over the feet that stay on the court (WarmUp gives them to LimbPlacer.shift)."""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import captured_moves  # noqa: E402
import glb_io  # noqa: E402
import mocap  # noqa: E402

OUT = os.path.join(HERE, "../../assets/art/players/motions/warm_up.glb")
STEP = 4  # one picture kept out of 4: 30 a second
TAKES = {
    # Three light hops on both feet: lower and livelier than in the recording (as high as a body goes in that time).
    "echauff_sauts": dict(take="49_02", pieces=[(.8, 3.98)], face=(.5, .9), quicker=1.2, share=.68, leans=13, down=12),
    # He runs on the spot, knees up.
    "echauff_genoux": dict(take="14_06", pieces=[(3.95, 8.75)], face=(3.8, 4.2), leans=7, down=10),
    # One arm over his head, he leans to the other side and holds it.
    "echauff_cote": dict(take="14_06", pieces=[(19.3, 22.42)], face=(19.2, 19.5)),
    # He turns his chest to one side then the other, arms loose.
    "echauff_tronc": dict(take="114_10", pieces=[(7.3, 11.5)], face=(11.4, 12.2)),
    # He lifts a knee, opens it to the side and puts it down; then the other one.
    "echauff_hanches": dict(take="77_21", pieces=[(1.35, 5.75)], face=(5.6, 6.2), down=14),
    # A long step back, hands on his hips: the calf.
    "echauff_mollet": dict(take="114_10", pieces=[(18.0, 21.0), (28.9, 30.85)], join=.6, face=(18.0, 21.0), leans=7, down=8),
    # Hands on his hips, he breathes.
    "echauff_souffle": dict(take="114_10", pieces=[(11.3, 14.6)], face=(11.4, 14.0)),
}


def eased(n):
    w = np.linspace(0, 1, n)
    return w * w * (3 - 2 * w)


def mixed(a, b, w):
    """Two rows of quaternions, from a to b."""
    b = b.copy()
    b[np.sum(a * b, 1) < 0] *= -1
    m = a * (1 - w[:, None]) + b * w[:, None]
    return m / np.linalg.norm(m, axis=1, keepdims=True)


def movement(folder, setup, skeleton, joint):
    """World turns as quaternions, hips (m), pictures a second."""
    rec = mocap.Recording(os.path.join(folder, setup["take"] + ".bvh"))
    turns = rec.onto(skeleton)
    hips = rec.places["Hips"] * joint["Hips"][1] / rec.standing_hips()
    a, b = (int(round(t * rec.fps)) for t in setup["face"])
    look = (turns["Hips"][a:b] @ skeleton["Hips"][2].T)[:, :, 2].mean(0)
    straight = mocap.axis_turn("Y", np.array(-np.degrees(np.arctan2(look[0], look[2]))))
    turns = {k: straight @ m for k, m in turns.items()}
    hips = hips @ straight.T
    q = {k: glb_io.matrix_quat(m) for k, m in turns.items()}
    out, way = None, None
    for start, end in setup["pieces"]:
        i, j = int(round(start * rec.fps)), int(round(end * rec.fps))
        piece, there = {k: v[i:j] for k, v in q.items()}, hips[i:j].copy()
        if out is None:
            out, way = piece, there
            continue
        n = int(setup["join"] * rec.fps)
        w = eased(n)
        # The feet where they are: the second piece is moved over them.
        feet = lambda turn, at, f: np.mean([mocap.play({k: glb_io.quat_matrix(v[f])[None] for k, v in turn.items()}, at[f][None], skeleton, joint)[s + "Foot"][0]
                                            for s in ("Left", "Right")], 0)
        there += (feet(out, way, len(way) - n // 2) - feet(piece, there, n // 2)) * [1, 0, 1]
        out = {k: np.concatenate([v[:-n], mixed(v[-n:], piece[k][:n], w), piece[k][n:]]) for k, v in out.items()}
        way = np.concatenate([way[:-n], way[-n:] * (1 - w[:, None]) + there[:n] * w[:, None], there[n:]])
    return {k: np.stack([glb_io.quat_matrix(v) for v in m]) for k, m in out.items()}, way, rec.fps


def grounded(turns, hips, skeleton, joint, fps):
    """The soles on the court: never under it, and what the recording floats is taken away slowly."""
    places = mocap.play(turns, hips, skeleton, joint)
    low = np.min([places[s + b][:, 1] - joint[s + b][1] for s in ("Left", "Right") for b in ("Foot", "ToeBase")], 0)
    # The floor of the recording: the lowest places of its feet.
    hips = hips.copy()
    hips[:, 1] -= np.percentile(low, 8)
    low = low - np.percentile(low, 8)
    under = np.maximum(0, -low)
    soft = np.hanning(int(.12 * fps) | 1)
    hips[:, 1] += np.convolve(np.pad(under, len(soft) // 2, mode="edge"), soft / soft.sum(), "valid")
    return hips, low


def smaller(turns, hips, skeleton, joint, share):
    """Every joint does this share of what it does in the recording; his soles as high over the court as before."""
    order = sorted(turns, key=lambda b: mocap.depth(b, skeleton))
    local = {b: glb_io.matrix_quat((np.swapaxes(turns[skeleton[b][0]], 1, 2) if skeleton[b][0] in turns else np.eye(3)) @ turns[b]) for b in order}
    out = {}
    for b in order:
        q = mixed(np.tile(local[b][:12].mean(0) / np.linalg.norm(local[b][:12].mean(0)), (len(hips), 1)), local[b], np.full(len(hips), share))
        m = np.stack([glb_io.quat_matrix(v) for v in q])
        out[b] = out[skeleton[b][0]] @ m if skeleton[b][0] in out else m

    def low(t):
        places = mocap.play(t, hips, skeleton, joint)
        return np.min([places[s + b][:, 1] - joint[s + b][1] for s in ("Left", "Right") for b in ("Foot", "ToeBase")], 0)
    hips = hips.copy()
    hips[:, 1] += low(turns) - low(out)
    return out, hips


def knees_bend(turns, skeleton, least=10.):
    """A leg recorded quite straight does not say which way its knee points (the marker data even fold it backward): it
    keeps a few degrees, the knee in front."""
    out = dict(turns)
    for s in ("Left", "Right"):
        thigh, shin, foot = (skeleton[s + b][3] for b in ("UpLeg", "Leg", "Foot"))
        up, low = turns[s + "UpLeg"] @ skeleton[s + "UpLeg"][2].T, turns[s + "Leg"] @ skeleton[s + "Leg"][2].T
        hinge = up[:, :, 0]
        a, b = up @ (shin - thigh), low @ (foot - shin)
        a, b = a / np.linalg.norm(a, axis=1, keepdims=True), b / np.linalg.norm(b, axis=1, keepdims=True)
        now = np.degrees(np.arctan2(np.sum(np.cross(a, b) * hinge, 1), np.sum(a * b, 1)))
        # From `least` on, smoothly into what it does by itself at twice that.
        more = np.where(now < 2 * least, least + least * np.exp(np.minimum(now, 2 * least) / least - 2) - now, 0)
        for bone, part in (("UpLeg", -.5), ("Leg", .5)):
            half = np.radians(more * part)[:, None] / 2
            out[s + bone] = np.stack([glb_io.quat_matrix(q) for q in np.concatenate([hinge * np.sin(half), np.cos(half)], 1)]) @ turns[s + bone]
    return out


def knees_ahead(turns, skeleton, fps, most=16.):
    """A knee points where its foot points, within `most` degrees: the marker data let the knee of a planted leg turn far
    inward (43 degrees, his foot straight). The whole leg turns around the line from hip to ankle, the foot stays.
    A leg that is folded in the air does as recorded."""
    out = dict(turns)
    slow = np.hanning(int(.4 * fps) | 1)
    for s in ("Left", "Right"):
        thigh, shin, foot = (skeleton[s + b][3] for b in ("UpLeg", "Leg", "Foot"))
        up, low = turns[s + "UpLeg"] @ skeleton[s + "UpLeg"][2].T, turns[s + "Leg"] @ skeleton[s + "Leg"][2].T
        line = -(up @ (shin - thigh) + low @ (foot - shin))
        line /= np.linalg.norm(line, axis=1, keepdims=True)
        ahead = np.cross(up[:, :, 0], line)
        toes = (turns[s + "Foot"] @ skeleton[s + "Foot"][2].T)[:, :, 2]
        toes = toes - line * np.sum(toes * line, 1)[:, None]
        away = np.degrees(np.arctan2(np.sum(np.cross(toes, ahead) * line, 1), np.sum(toes * ahead, 1)))
        free = most * .5
        over = np.maximum(0, np.abs(away) - free)
        back = -np.sign(away) * (over - (most - free) * (1 - np.exp(-over / (most - free))))
        a, b = up @ (shin - thigh), low @ (foot - shin)
        folds = np.degrees(np.arccos(np.clip(np.sum(a * b, 1) / np.linalg.norm(a, axis=1) / np.linalg.norm(b, axis=1), -1, 1)))
        back *= np.clip((55 - folds) / 20, 0, 1)
        back = np.convolve(np.pad(back, len(slow) // 2, mode="edge"), slow / slow.sum(), "valid")
        stands = folds < 35
        if stands.any():
            print("    %s knee %.0f degrees away from its foot when he stands on it, now %.0f" % (s, np.abs(away[stands]).max(), np.abs(away + back)[stands].max()))
        half = np.radians(back)[:, None] / 2
        by = np.stack([glb_io.quat_matrix(q) for q in np.concatenate([line * np.sin(half), np.cos(half)], 1)])
        for bone in ("UpLeg", "Leg"):
            out[s + bone] = by @ turns[s + bone]
    return out


def upright(turns, skeleton, joint, most):
    """His back leans forward no further than `most` degrees more than when he stands: the whole trunk with his arms comes
    up, his legs and his head stay as they are, the neck goes half the way."""
    chord = {b: skeleton[b][3] for b in ("Hips", "Neck")}
    up = mocap.play(turns, np.zeros((len(turns["Hips"]), 3)), skeleton, joint)
    up = up["Neck"] - up["Hips"]
    ahead = (turns["Hips"] @ skeleton["Hips"][2].T)[:, :, 2] * [1, 0, 1]
    ahead /= np.linalg.norm(ahead, axis=1, keepdims=True)
    rest = chord["Neck"] - chord["Hips"]
    leans = np.degrees(np.arctan2(np.sum(up * ahead, 1), up[:, 1]) - np.arctan2(rest[2], rest[1]))
    free = most * .5
    over = np.maximum(0, leans - free)
    back = over - (most - free) * (1 - np.exp(-over / (most - free)))
    left = np.stack([ahead[:, 2], 0 * back, -ahead[:, 0]], 1)
    out = dict(turns)
    for bone in turns:
        part = 0 if bone == "Head" or any(x in bone for x in ("Leg", "Foot", "Toe")) else .5 if bone == "Neck" else 1
        half = np.radians(-back * part)[:, None] / 2
        out[bone] = np.stack([glb_io.quat_matrix(q) for q in np.concatenate([left * np.sin(half), np.cos(half)], 1)]) @ turns[bone]
    print("    back leaned %.0f degrees ahead at most, now %.0f" % (leans.max(), (leans - back).max()))
    return out


def head_up(turns, skeleton, most):
    """He looks down no further than `most` degrees: the head comes up, the neck with half of it."""
    look = (turns["Head"] @ skeleton["Head"][2].T)[:, :, 2]
    down = np.degrees(np.arctan2(-look[:, 1], np.linalg.norm(look[:, [0, 2]], axis=1)))
    free = most * .5
    over = np.maximum(0, down - free)
    up = over - (most - free) * (1 - np.exp(-over / (most - free)))
    flat = look * [1, 0, 1]
    left = np.stack([flat[:, 2], 0 * down, -flat[:, 0]], 1) / np.linalg.norm(flat, axis=1, keepdims=True)
    for bone, part in (("Neck", .5), ("Head", 1)):
        half = np.radians(-up * part)[:, None] / 2
        tilt = np.stack([glb_io.quat_matrix(q) for q in np.concatenate([left * np.sin(half), np.cos(half)], 1)])
        turns = {**turns, bone: tilt @ turns[bone]}
    return turns


def over_his_feet(turns, hips, skeleton, joint):
    """x and z of the hips, from standing with the feet where they rest, back there at the end."""
    places = mocap.play(turns, hips, skeleton, joint)
    rest = np.mean([joint[s + "Foot"] for s in ("Left", "Right")], 0) - joint["Hips"]
    mid = np.mean([places[s + "Foot"] for s in ("Left", "Right")], 0)
    first, last = (mid[k] - rest for k in (0, -1))
    drift = first + (last - first) * np.linspace(0, 1, len(hips))[:, None]
    out = hips.copy()
    out[:, [0, 2]] -= drift[:, [0, 2]]
    return out, np.linalg.norm((last - first)[[0, 2]])


def main(folder):
    skeleton = glb_io.read_skeleton(captured_moves.PACK)
    joint = {b: v[3] for b, v in skeleton.items()}
    if os.path.exists(OUT):
        os.remove(OUT)
    captured_moves.own_file(OUT)
    names = [n["name"].split("_", 1)[-1] for n in glb_io.read_doc(OUT)["nodes"]]
    for name, setup in TAKES.items():
        turns, hips, fps = movement(folder, setup, skeleton, joint)
        if "leans" in setup:
            turns = upright(turns, skeleton, joint, setup["leans"])
        turns = knees_ahead(knees_bend(turns, skeleton), skeleton, fps)
        hips, low = grounded(turns, hips, skeleton, joint, fps)
        if "share" in setup:
            turns, hips = smaller(turns, hips, skeleton, joint, setup["share"])
        turns = head_up(turns, skeleton, setup.get("down", 25))
        if "quicker" in setup:
            hips[:, 1] -= np.maximum(0, low - .01) * (1 - setup["quicker"] ** -2)
            fps *= setup["quicker"]
        hips, drift = over_his_feet(turns, hips, skeleton, joint)
        keep = np.arange(0, len(hips), STEP)
        local = {}
        for b in turns:
            above = skeleton[b][0]
            local[names.index(b)] = glb_io.matrix_quat(((np.swapaxes(turns[above], 1, 2) if above in turns else np.eye(3)) @ turns[b])[keep])
        glb_io.add_movement(OUT, name, np.arange(len(keep)) * STEP / fps, local, hips[keep])
        print("%-16s %.2f s, feet off the court %.0f %% of the time, drift %.2f m, highest leap %.2f m, hips go %.2f m aside, %.2f m ahead" % (
            name, len(hips) / fps, 100 * np.mean(low > .03), drift, low.max() * setup.get("quicker", 1) ** -2, np.ptp(hips[:, 0]), np.ptp(hips[:, 2])))
    print("%s: %d kB" % (os.path.basename(OUT), os.path.getsize(OUT) // 1024))


if __name__ == "__main__":
    main(sys.argv[1])
