"""Movements that several men make together after a goal, posed moment by moment (as human_moves.py) but all of them on the
same ground: the scorer stands at 0 and looks along +z at the first teammate who holds him, his left is +x. Writes
assets/art/players/motions/together.glb (a file of its own: two branches that both add to motions.glb cannot be joined) and
data/config/together.json (where each man stands and turns meanwhile, and what his hands hold).

    python3 tools/players/together.py            (from street-football/)

The camera of the game stands on the +x side: nobody comes between it and the two men in the middle.
A man: `root` [x, z, turned to his left from +z], `feet` on that ground [x, z, ankle height, points, heel up], everything else as in
human_moves.py: hips (from his root), pelvis, chest, head [turned to his left, ahead, to his left], arms (from his chest).
`hands`: what each hand lies on (places.json) of which man, from when until when; the game bends the arm to it on the bodies
that are really there (TogetherHands), the arms posed here only show the way. `after`: not before so many seconds after that man has joined
them. `path`: how far the hand goes round on its way there and back, seen from his chest."""
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_motions  # noqa: E402
import glb_io  # noqa: E402
import keyed_moves  # noqa: E402
import mocap  # noqa: E402
from together_poses import MEN  # noqa: E402

GLB = os.path.join(HERE, "../../assets/art/players/motions/together.glb")
JSON = os.path.join(HERE, "../../data/config/together.json")
FPS, KEEP = 120, 4


def eased(times, values, at):
    """Through the keys without ever going beyond them (feet and places: what stands stays)."""
    t, v = np.array(times, float), np.array(values, float)
    h = np.diff(t)[:, None]
    d = np.diff(v, axis=0) / h
    m = np.zeros_like(v)
    a, b = d[:-1], d[1:]
    w1, w2 = 2 * h[1:] + h[:-1], h[1:] + 2 * h[:-1]
    with np.errstate(divide="ignore", invalid="ignore"):
        m[1:-1] = np.where(a * b > 0, (w1 + w2) / (w1 / np.where(a == 0, 1, a) + w2 / np.where(b == 0, 1, b)), 0)
    m[0], m[-1] = d[0], d[-1]
    at = np.clip(at, t[0], t[-1])
    i = np.clip(np.searchsorted(t, at, side="right") - 1, 0, len(t) - 2)
    u = ((at - t[i]) / (t[i + 1] - t[i]))[:, None]
    hh = (t[i + 1] - t[i])[:, None]
    return (2 * u**3 - 3 * u**2 + 1) * v[i] + (u**3 - 2 * u**2 + u) * hh * m[i] + (-2 * u**3 + 3 * u**2) * v[i + 1] + (u**3 - u**2) * hh * m[i + 1]


def channel(keys, at, late=0.0, exact=False):
    """`keys`: [[time, value...], ...]. `late`: this part of the body comes a little after the others."""
    t = [k[0] for k in keys]
    v = [k[1:] for k in keys]
    if len(t) == 1:
        return np.repeat(np.array(v, float), len(at), 0)
    return eased(t, v, at - late) if exact else keyed_moves._smooth(t, v, at - late)


def steps(keys, at):
    """A foot: [time, x, z, points] each time it stands somewhere; between two places it goes through the air. A fifth number:
    how high the ankle goes on the way there (0.12 if not given); a sixth: seconds the way takes (0.24); a seventh: the
    share of the way, at both ends, in which it only goes up or comes down (0; for the slow steps, that would drag)."""
    out = np.zeros((len(at), 5))
    place = np.array(keys[0][1:4], float)
    out[:, :3] = place
    out[:, 3] = 0
    for k in keys[1:]:
        lands, to = k[0], np.array(k[1:4], float)
        high = k[4] if len(k) > 4 else .12
        takes = k[5] if len(k) > 5 else .24
        u = np.clip((at - (lands - takes)) / takes, 0, 1)
        far = np.linalg.norm(to[:2] - place[:2])
        only = k[6] if len(k) > 6 else 0
        s = np.clip((u - only) / (1 - 2 * only), 0, 1)
        s = s * s * (3 - 2 * s)
        # The heel leaves first and lands first.
        out[:, :3] = np.where((u > 0)[:, None], place + (to - place) * s[:, None], out[:, :3])
        out[:, 3] = np.where((u > 0) & (u < 1), high * np.sin(np.pi * u) ** 1.2, out[:, 3])
        lift = np.where((u > 0) & (u < 1), 38 * min(1, far / .3) * np.sin(np.pi * np.clip(u * 1.35, 0, 1)) - 16 * min(1, far / .4) * np.sin(np.pi * np.clip((u - .62) / .38, 0, 1)), 0)
        before = np.clip((at - (lands - takes - .1)) / .1, 0, 1)
        lift = np.where((u <= 0) & (before > 0), 14 * min(1, far / .3) * before, lift)
        out[:, 4] = np.where((before > 0) & (u < 1), lift, out[:, 4])
        place = to
    return out


def made(man, skeleton, joint):
    """(turns, hips, root track) of one man, 120 a second."""
    at = np.arange(0, man["seconds"] + 1e-6, 1 / FPS)
    root = channel(man["root"], at, exact=True)
    hop = np.zeros(len(at))
    for starts, takes, high in man.get("hops", []):
        u = (at - starts) / takes
        hop += np.where((u > 0) & (u < 1), 4 * high * u * (1 - u), 0)
    key = {}
    key["hips"] = channel(man["hips"], at) + np.stack([0 * hop, hop, 0 * hop], 1)
    late = man.get("late", .035)
    key["pelvis"] = channel(man["pelvis"], at)
    key["chest"] = channel(man["chest"], at, late)
    key["head"] = channel(man["head"], at, late * 2.2)
    for wave in man.get("waves", []):
        # [what, axis, from, until, how much, seconds of one, where it starts]
        what, axis, a, b, much, long, phase = wave
        w = np.clip((at - a) / .25, 0, 1) * np.clip((b - at) / .25, 0, 1)
        w = w * w * (3 - 2 * w)
        v = much * np.sin(2 * np.pi * ((at - a) / long + phase)) * w
        if what == "root":
            root[:, axis] += v
        else:
            key[what][:, axis] += v
    turn = np.radians(root[:, 2])
    c, s = np.cos(turn), np.sin(turn)
    for side in ("left", "right"):
        foot = steps(man[side + "_foot"], at)
        foot[:, 3] += hop * man.get("hop_feet", 1.0)
        toe = np.clip(hop / .05, 0, 1) * 34
        x, z = foot[:, 0] - root[:, 0], foot[:, 1] - root[:, 1]
        # His left is +x when he looks along +z; seen from his root.
        key[side + "_foot"] = np.stack([c * x - s * z, .09 + foot[:, 3] + .055 * np.sin(np.radians(np.clip(foot[:, 4] + toe, 0, 60))), s * x + c * z], 1)
        key[side + "_turn"] = np.stack([foot[:, 2] - root[:, 2], foot[:, 4] + toe, 0 * x], 1)
        sign = 1 if side == "left" else -1
        out = np.radians(foot[:, 2] - root[:, 2])
        knee = man.get(side + "_knee", .12)
        key[side + "_knee"] = np.stack([np.sin(out) * .8 + sign * knee, np.cos(out)], 1)
        for part in ("arm", "fore"):
            v = channel(man["%s_%s" % (side, part)], at, late * (1.4 if part == "arm" else 2.0))
            key["%s_%s" % (side, part)] = v / np.linalg.norm(v, axis=1, keepdims=True)
    # His left foot stays on his left: legs that cross are a mistake in the poses, and hard to see behind the others.
    apart = key["left_foot"][:, 0] - key["right_foot"][:, 0]
    if apart.min() < 0:
        print("LEGS CROSSED by %.0f cm, %.2f s" % (-apart.min() * 100, at[apart.argmin()]), "for %.2f s" % ((apart < 0).sum() / FPS))
    turns, hips, _ = keyed_moves._posed(key, skeleton, joint)
    return turns, hips, root


def main():
    skeleton = glb_io.read_skeleton(build_motions.PACK)
    joint = {b: v[3] for b, v in skeleton.items()}
    order = sorted(mocap.BONES, key=lambda b: mocap.depth(b, skeleton))
    index = {b: i for i, b in enumerate(order)}
    parent = {b: skeleton[b][0] if skeleton[b][0] in index else None for b in order}
    bones = []
    for b in order:
        p = parent[b]
        up = skeleton[p][2] if p else np.eye(3)
        world = np.eye(4)
        world[:3, :3], world[:3, 3] = skeleton[b][2], joint[b]
        bones.append((b, index[p] if p else -1, glb_io.matrix_quat((up.T @ skeleton[b][2])[None])[0], up.T @ (joint[b] - (joint[p] if p else np.zeros(3))), world))
    movements, tracks = {}, {}
    for name, man in MEN.items():
        print(name)
        turns, hips, root = made(man, skeleton, joint)
        keep = np.arange(0, len(hips), KEEP)
        local = {index[b]: glb_io.matrix_quat(((np.swapaxes(turns[parent[b]], 1, 2) if parent[b] else np.eye(3)) @ turns[b])[keep]) for b in order}
        movements[name] = dict(times=keep / FPS, turns=local, hips=hips[keep])
        tracks[name] = {"seconds": man["seconds"], "every": KEEP / FPS, "root": [[round(float(x), 4), round(float(z), 4), round(float(y), 2)] for x, z, y in root[keep]],
                        "hands": man.get("hands", [])}
        for part in ("holds", "touch"):
            if part in man:
                tracks[name][part] = man[part]
    dot = dict(pos=np.array([[0, 0, 0], [.001, 0, 0], [0, .001, 0]]), nrm=np.tile([0, 0, 1.0], (3, 1)), uv=np.zeros((3, 2)),
               col=np.ones((3, 4)), joints=np.zeros((3, 4)), weights=np.tile([1.0, 0, 0, 0], (3, 1)), idx=np.array([0, 1, 2]))
    glb_io.write_glb(GLB, bones, {"point": dot}, movements)
    note = "Where the men who celebrate together stand and what their hands hold, 30 times a second: written by tools/players/together.py from together_poses.py, do not edit."
    with open(JSON, "w", encoding="utf-8") as f:
        f.write("{\n\t\"_note\": %s,\n%s\n}\n" % (json.dumps(note), ",\n".join("\t%s: %s" % (json.dumps(k), json.dumps(v)) for k, v in tracks.items())))
    print("%d movements, %d kB" % (len(movements), os.path.getsize(GLB) // 1024))


if __name__ == "__main__":
    main()
