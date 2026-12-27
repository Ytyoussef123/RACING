"""Smooths the cloth under the arms (man_N.glb).

The men were photographed with their arms down: sleeve and shirt touched there and the skin of the file is crumpled where
they met. Arm down, nothing shows. In a run, a torn patch with sharp points came out under the arm.
The points of the folds sharper than SHARP degrees, and those around them, go toward the middle of their neighbours,
place and bones, until the fold is soft.

  python3 -B tools/players/underarm.py <man_N.glb> ...     (after clean_weights.py; may run twice)
"""
import sys

import numpy as np

from shirt_hem import array, read, write

SHARP = 80.0
ROUNDS = 60
# How far a point may go (m), and where the underarm is: beside the body (x), height (y), depth (z).
MOST = 0.022
X, Y, Z = (0.115, 0.235), (1.06, 1.43), (-0.17, 0.09)
# Below this height, the sleeve ends (m).
EDGE = 1.3


def normals(place, faces):
    return np.cross(place[faces[:, 1]] - place[faces[:, 0]], place[faces[:, 2]] - place[faces[:, 0]])


def pairs_of(faces):
    """The two faces on each edge, and the edges."""
    edge = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    face = np.tile(np.arange(len(faces)), 3)
    order = np.lexsort(np.sort(edge, 1).T)
    edge, face = np.sort(edge, 1)[order], face[order]
    same = np.nonzero((edge[1:] == edge[:-1]).all(1))[0]
    return face[same], face[same + 1], edge[same]


def smooth(path):
    doc, blob = read(path)
    part = doc["meshes"][0]["primitives"][0]
    slot = part["attributes"]
    raw = {k: array(doc, blob, slot[k]) for k in ("POSITION", "NORMAL", "JOINTS_0", "WEIGHTS_0")}
    count = len(doc["skins"][0]["joints"])
    _, one = np.unique(np.round(raw["POSITION"], 5), axis=0, return_inverse=True)
    one = one.ravel()
    first = np.zeros(one.max() + 1, int)
    first[one] = np.arange(len(one))
    start = raw["POSITION"][first].astype(float)
    held = np.zeros((len(first), count))
    w = raw["WEIGHTS_0"][first].astype(float)
    np.add.at(held, (np.arange(len(first))[:, None], raw["JOINTS_0"][first]), w / w.sum(1, keepdims=True))
    faces = one[array(doc, blob, part["indices"]).reshape(-1, 3)]
    faces = faces[(faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 0] != faces[:, 2])]
    a, b, edge = pairs_of(faces)
    here = np.ones(len(first), bool)
    for axis, (low, high) in enumerate((X, Y, Z)):
        at = np.abs(start[:, axis]) if axis == 0 else start[:, axis]
        here &= (at > low) & (at < high)
    # The edge of the sleeve is a real edge.
    arm = held[:, [("Arm" in doc["nodes"][j]["name"]) for j in doc["skins"][0]["joints"]]].sum(1)
    here &= (arm < 0.6) | (start[:, 1] > EDGE)
    links = np.concatenate([edge, edge[:, ::-1]])
    near = np.maximum(1, np.bincount(links[:, 0], minlength=len(first))).astype(float)

    def middle(what):
        total = np.zeros_like(what)
        np.add.at(total, links[:, 0], what[links[:, 1]])
        return total / (near if what.ndim == 1 else near[:, None])

    def folds(place):
        n = normals(place, faces)
        n /= np.maximum(1e-12, np.linalg.norm(n, axis=1, keepdims=True))
        sharp = (n[a] * n[b]).sum(1) < np.cos(np.radians(SHARP))
        return sharp & here[edge].all(1)

    place, before, touched = start.copy(), int(folds(start).sum()), np.zeros(len(first), bool)
    for _ in range(ROUNDS):
        sharp = folds(place)
        if not sharp.any():
            break
        soft = np.zeros(len(first))
        soft[edge[sharp].ravel()] = 1.0
        for _ in range(2):
            soft = np.maximum(soft, middle(soft))
        soft *= here
        touched |= soft > 0.0
        place += 0.5 * soft[:, None] * (middle(place) - place)
        gone = place - start
        far = np.linalg.norm(gone, axis=1, keepdims=True)
        place = start + gone * np.minimum(1.0, MOST / np.maximum(1e-9, far))
        held += 0.5 * soft[:, None] * (middle(held) - held)
    # Four bones a point, and the light of the smoothed cloth.
    turn = np.zeros((len(first), 3))
    for k in range(3):
        np.add.at(turn, faces[:, k], normals(place, faces))
    turn /= np.maximum(1e-12, np.linalg.norm(turn, axis=1, keepdims=True))
    bones = np.argsort(-held, axis=1)[:, :4]
    share = np.take_along_axis(held, bones, 1)
    share /= share.sum(1, keepdims=True)
    mine = touched[one]
    new = {k: v.copy() for k, v in raw.items()}
    new["POSITION"][mine] = place[one][mine]
    new["NORMAL"][mine] = turn[one][mine]
    new["JOINTS_0"][mine] = bones[one][mine]
    new["WEIGHTS_0"][mine] = share[one][mine]
    write(path, doc, blob, {slot[k]: v for k, v in new.items()})
    print("%s: under the arms %d sharp folds, now %d; %d points moved, %.1f mm at most" % (path.split("/")[-1], before,
        int(folds(place).sum()), touched.sum(), 1000 * np.linalg.norm(place - start, axis=1).max()))


if __name__ == "__main__":
    for path in sys.argv[1:]:
        smooth(path)
