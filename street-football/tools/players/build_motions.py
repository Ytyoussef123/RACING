"""Builds assets/art/players/motions/motions.glb: recorded movements added to the user's MotionForge
pack (standing, stopping, side steps, shots, throws), on the pack's skeleton.

Source: CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu), free to use, BVH conversion by
B. Hahne. From street-football/, with a clone of https://github.com/una-dinosauria/cmu-mocap:
    python -I tools/players/build_motions.py <clone>/data <takes>   (needs numpy)
<takes>: the "Mocap Pack 05 Soccer" of Anderson Rohr (free for commercial projects, not to be shared as a
pack: keep its files out of the repo), written by fbx_takes.py. "mirror": his left foot becomes the right one.
Frames are 120 per second (the takes of the pack, recorded at 60, are doubled when read). "face" turns the movement so that ahead (+Z)
is: "kick" or "throw" the way the right foot or hand goes at the frame "contact", "travel" the way he moves at the
start, "right" the way that makes him move to his right, "body" the way his hips look
(during the frames "turned" if given), "end" the way he goes at the end, "follow" the way his hips look
at every moment (the game turns the player).
The roulette and the player who loses the ball are posed by hand (keyed_moves.py), the control of a falling
ball is followed image by image in a video (video_moves.py).
Without the recordings, one more movement of keyed_moves.py or video_moves.py is added to the file with
    python -I tools/players/build_motions.py --add <name> [<clone>/data]   (the folder for a recorded one)"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import glb_io  # noqa: E402
import human_gaits  # noqa: E402
import human_moves  # noqa: E402
import keyed_moves  # noqa: E402
import mocap  # noqa: E402
import video_moves  # noqa: E402

PACK = os.path.join(HERE, "../../assets/art/players/motionforge/mouvements.glb")
OUT = os.path.join(HERE, "../../assets/art/players/motions/motions.glb")
PACK_TAKES = sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] != "--add" else ""
STEP = 4  # one frame kept out of 4: 30 per second
MOVEMENTS = {
    "debout_calme": dict(take="82_08", frames=(60, 900), face="body", loop=60),
    "debout_attente": dict(take="40_10", frames=(4640, 5120), face="body", loop=60),
    "arret_course": dict(take="16_57", frames=(72, 240), face="travel"),
    "pas_cote": dict(take="78_29", frames=(87, 149), face="right", loop=4),
    "frappe_puissante": dict(take="09_Power_Kick", mirror=True, contact=310, frames=(256, 402), face="kick"),
    "frappe_appuyee": dict(take="11_Penalty_Kick_02", contact=587, frames=(533, 679), face="kick"),
    "passe_interieur": dict(take="08_Side_Foot_Kick", contact=169, frames=(126, 246), face="kick"),
    # A control is the same leg movement the other way round: the open foot goes to the ball and comes back with it.
    "controle_sol": dict(take="08_Side_Foot_Kick", contact=169, frames=(126, 246), face="kick",
                         clock=[(0, 176), (.12, 178), (.24, 171), (.42, 160), (.62, 150), (.9, 146)]),
    "tacle_passe": dict(take="18_Defending_01", contact=573, frames=(537, 645), face="kick"),
    "ramassage_pack": dict(take="17_Goalkeeper_Save_03", frames=(816, 1020), face="body"),
    "gardien_pret": dict(take="17_Goalkeeper_Save_03", frames=(360, 600), face="body"),
    "joie_bras": dict(take="13_Goal_Celebration_02", frames=(24, 414), face="body"),
    "joie_saut": dict(take="14_Goal_Celebration_03", frames=(60, 372), face="body"),
    "joie_genoux": dict(take="12_Goal_Celebration_01", frames=(14, 390), face="body"),
    "passe_longue": dict(take="10_05", contact=301, frames=(247, 400), face="kick"),
    "crochet": dict(take="78_33", frames=(74, 172), face="follow"),
    "frappe_longue": dict(take="10_06", contact=412, frames=(358, 490), face="kick"),
    "frappe_placee": dict(take="10_Penalty_Kick_01", contact=785, frames=(731, 877), face="kick"),
    "lancer_bras_bas": dict(take="33_01", contact=289, frames=(235, 360), face="throw"),
    "epaule": dict(take="78_29", frames=(8, 100), face="right"),
    "desequilibre": dict(take="104_13", frames=(84, 300), face="travel"),
    "feinte": dict(take="78_20", frames=(66, 190), face="end"),
    "roulette": dict(take="78_13", frames=(5, 100), face="body", turned=(50, 72)),
    "garde": dict(take="78_28", frames=(50, 118), face="body", loop=14),
    "lancer_bras_haut": dict(take="33_01", contact=1953, frames=(1899, 2010), face="throw"),
    # Fouled from behind: he goes down on his hands and knees, then his chest, and gets up. The way down is the
    # way up of the recording, played backward and faster.
    "chute_avant": dict(take="77_17", frames=(115, 660), face="body", turned=(560, 640),
                        clock=[(0, 600), (.18, 540), (.42, 340), (.6, 235), (.8, 205), (1.45, 200), (1.9, 250), (2.5, 330),
                               (3.25, 500), (3.8, 590), (4.1, 640)]),
    # His legs are taken from the front: he falls on his back, rolls on his side and gets up.
    "chute_arriere": dict(take="90_18", frames=(70, 300), face="body", turned=(60, 80), clock=[(0, 80), (.5, 138), (1.0, 200)],
                          then=dict(take="139_18", frames=(50, 700), face="body", turned=(600, 690),
                                    clock=[(0, 60), (.45, 110), (1.0, 230), (2.3, 500), (2.7, 570), (3.1, 650)]),
                          blend=.55, unwind=.75),
}


def yaw_turn(direction):
    """The turn around the vertical that brings `direction` to +Z."""
    a = np.degrees(np.arctan2(direction[0], direction[2]))
    return mocap.axis_turn("Y", np.array(-a))


def close_loop(turns, hips, blend):
    """Makes the last `blend` frames run into the first ones."""
    n = len(hips) - blend
    w = np.linspace(0, 1, blend)
    q = {b: glb_io.matrix_quat(m) for b, m in turns.items()}
    out = {}
    for b, m in q.items():
        lead, tail = m[:blend].copy(), m[n:]
        lead[np.sum(lead * tail, 1) < 0] *= -1
        mix = tail * (1 - w[:, None]) + lead * w[:, None]
        out[b] = np.concatenate([mix / np.linalg.norm(mix, axis=1, keepdims=True), m[blend:n]])
    height = np.concatenate([hips[n:] * (1 - w[:, None]) + hips[:blend] * w[:, None], hips[blend:n]])
    return {b: np.stack([glb_io.quat_matrix(v) for v in m]) for b, m in out.items()}, height


def joined(turns, hips, turns_b, hips_b, blend, unwind):
    """The second movement after the first, both lying down where they meet: it is turned so that the body
    lies the same way, and turns back to where he looks in the last `unwind` frames."""
    def lies(spine):
        return np.degrees(np.arctan2(spine[0, 1], spine[2, 1]))
    end = {b: m[-blend:] for b, m in turns.items()}
    off = lies(end["Spine2"][-1]) - lies(turns_b["Spine2"][0])
    n = len(hips_b)
    left = 1 - np.clip((np.arange(n) - (n - unwind)) / (unwind * .9), 0, 1)
    spin = mocap.axis_turn("Y", ((off + 180) % 360 - 180) * left**2 * (3 - 2 * left))
    turns_b = {b: spin @ m for b, m in turns_b.items()}
    w = np.linspace(0, 1, blend)
    w = (w * w * (3 - 2 * w))[:, None]
    out = {}
    for b in turns:
        q, r = glb_io.matrix_quat(end[b]).copy(), glb_io.matrix_quat(turns_b[b][:blend]).copy()
        r[np.sum(q * r, 1) < 0] *= -1
        mix = q * (1 - w) + r * w
        mix /= np.linalg.norm(mix, axis=1, keepdims=True)
        out[b] = np.concatenate([turns[b][:-blend], np.stack([glb_io.quat_matrix(v) for v in mix]), turns_b[b][blend:]])
    hips_b = hips_b - (hips_b[0] - hips[-blend]) * [1, 0, 1]
    return out, np.concatenate([hips[:-blend], hips[-blend:] * (1 - w) + hips_b[:blend] * w, hips_b[blend:]])


def movement(folder, setup, skeleton, joint):
    take = setup["take"]
    if os.path.exists(os.path.join(PACK_TAKES, take + ".npz")):
        recording = mocap.Take(os.path.join(PACK_TAKES, take + ".npz"), setup.get("mirror", False))
    else:
        recording = mocap.Recording(os.path.join(folder, take.split("_")[0].zfill(3), take + ".bvh"))
    turns = recording.onto(skeleton)
    hips = recording.places["Hips"] * joint["Hips"][1] / recording.standing_hips()
    places = mocap.play(turns, hips, skeleton, joint)
    first, last = setup["frames"]
    if setup["face"] in ("kick", "throw"):
        c = setup["contact"]
        limb = places["RightFoot" if setup["face"] == "kick" else "RightHand"]
        ahead = limb[c + 3] - limb[c - 3]
    elif setup["face"] == "travel":
        ahead = hips[first + 30] - hips[first]
    elif setup["face"] == "right":
        way = hips[last] - hips[first]
        ahead = np.array([way[2], 0.0, -way[0]])
    elif setup["face"] == "end":
        ahead = hips[last] - hips[last - 40]
    else:
        a, b = setup.get("turned", (first, last))
        look = turns["Hips"][a:b] @ skeleton["Hips"][2].T
        ahead = look[:, :, 2].mean(0)
    straight = yaw_turn(ahead)
    if setup["face"] == "follow":
        look = (turns["Hips"] @ skeleton["Hips"][2].T)[:, :, 2]
        soft = np.ones(31) / 31
        look = np.stack([np.convolve(np.pad(look[:, k], 15, mode="edge"), soft, "valid") for k in range(3)], 1)
        each = np.stack([yaw_turn(v) for v in look])
        turns = {b: each @ m for b, m in turns.items()}
        straight = np.eye(3)
    turns = {b: (straight @ m)[first:last] for b, m in turns.items()}
    hips = (hips @ straight.T)[first:last]
    # The lowest ankle of the movement stands where it does at rest.
    places = mocap.play(turns, hips, skeleton, joint)
    low = min(np.percentile(places[s + "Foot"][:, 1], 5) for s in ("Left", "Right"))
    hips[:, 1] += joint["LeftFoot"][1] - low
    if "clock" in setup:
        # (seconds, frame of the take) pairs: when each moment is played.
        at, frame = np.array(setup["clock"], float).T
        when = np.interp(np.arange(0, at[-1], 1 / recording.fps), at, frame - first)
        soft = np.ones(9) / 9
        when = np.convolve(np.pad(when, 4, mode="edge"), soft, "valid")
        near = np.clip(np.round(when).astype(int), 0, len(hips) - 1)
        hips = hips[near]
        turns = {b: m[near] for b, m in turns.items()}
    if "then" in setup:
        turns, hips = joined(turns, hips, *movement(folder, setup["then"], skeleton, joint)[:2],
                             int(setup["blend"] * recording.fps), int(setup["unwind"] * recording.fps))
    speed = (hips[-1] - hips[0]) / (len(hips) / recording.fps)
    if "loop" in setup:
        hips[:, [0, 2]] = 0.0
        turns, hips = close_loop(turns, hips, setup["loop"])
    print("  %s: %.2f s, moves (side %.2f, ahead %.2f) m/s" % (take, len(hips) / recording.fps, speed[0], speed[2]))
    return turns, hips, recording.fps


def main(folder, only=""):
    skeleton = glb_io.read_skeleton(PACK)
    joint = {b: v[3] for b, v in skeleton.items()}
    order = sorted(mocap.BONES, key=lambda b: mocap.depth(b, skeleton))
    index = {b: i for i, b in enumerate(order)}
    parent = {b: skeleton[b][0] if skeleton[b][0] in index else None for b in order}
    bones = []
    for b in order:
        p = parent[b]
        up = skeleton[p][2] if p else np.eye(3)
        shift = up.T @ (joint[b] - (joint[p] if p else np.zeros(3)))
        world = np.eye(4)
        world[:3, :3], world[:3, 3] = skeleton[b][2], joint[b]
        bones.append((b, index[p] if p else -1, glb_io.matrix_quat((up.T @ skeleton[b][2])[None])[0], shift, world))
    out = {}
    for name, setup in {**MOVEMENTS, **keyed_moves.MOVEMENTS, **human_moves.MOVEMENTS, **human_gaits.MOVEMENTS, **video_moves.MOVEMENTS}.items():
        if only and name != only:
            continue
        print(name)
        turns, hips, fps = setup(skeleton, joint) if callable(setup) else movement(folder, setup, skeleton, joint)
        keep = np.arange(0, len(hips), STEP)
        if not callable(setup) and "loop" in setup:
            keep = np.append(keep, 0)
        local = {index[b]: glb_io.matrix_quat(((np.swapaxes(turns[parent[b]], 1, 2) if parent[b] else np.eye(3)) @ turns[b])[keep])
                 for b in order}
        out[name] = dict(times=np.arange(len(keep)) * STEP / fps, turns=local, hips=hips[keep])
    if only:
        glb_io.add_movement(OUT, only, **out[only])
        return
    # Godot makes a skeleton only of bones that hold a skin: one tiny triangle wears it.
    dot = dict(pos=np.array([[0, 0, 0], [.001, 0, 0], [0, .001, 0]]), nrm=np.tile([0, 0, 1.0], (3, 1)), uv=np.zeros((3, 2)),
               col=np.ones((3, 4)), joints=np.zeros((3, 4)), weights=np.tile([1.0, 0, 0, 0], (3, 1)), idx=np.array([0, 1, 2]))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    glb_io.write_glb(OUT, bones, {"point": dot}, out)
    print("%s: %d kB" % (os.path.basename(OUT), os.path.getsize(OUT) // 1024))


if __name__ == "__main__":
    if sys.argv[1] == "--add":
        main(sys.argv[3] if len(sys.argv) > 3 else "", sys.argv[2])
    else:
        main(sys.argv[1])
