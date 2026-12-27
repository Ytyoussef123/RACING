"""Turns a photographed 3D man (a GLB from Meshy or Tripo, with his colors) into a footballer of the
game: assets/art/players/bodies/man_N.glb and his pictures man_N_photo / _relief / _kit.png.

He comes standing, arms down, in a T-shirt, shorts and shoes, with 800 000 triangles. Here he loses
his jewels, is cut to TRIANGLES, gets a flat map of his own, our skeleton (standing as he stands: the
skin's bind pose) and pictures baked from the full model. What he wears becomes a mask that
assets/shaders/footballer_photo.gdshader colors with the kit of his team.

  python3 -m pip install --target /tmp/bpy bpy scipy numpy pillow
  PYTHONPATH=/tmp/bpy python3 -B tools/players/photo_player.py man.glb 0     (from street-football/)
A new man needs his joints in MEN (meters, feet at 0, facing +Z, his left at +X): look at slices of him.
"""
import json
import multiprocessing
import os
import struct
import sys
import time

import bpy  # first: it brings bmesh and mathutils
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components, dijkstra
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import glb_io  # noqa: E402
import outfit  # noqa: E402
import thigh_weights  # noqa: E402

GAME = os.path.dirname(os.path.dirname(HERE))
BODIES = os.path.join(GAME, "assets/art/players/bodies")
PACK = os.path.join(GAME, "assets/art/players/motionforge/mouvements.glb")
# A body without helper bones (flesh.py adds them last): git show 2e33024^:street-football/assets/art/players/bodies/body_2.glb
WEIGHTS_FROM = os.environ.get("WEIGHTS_FROM", os.path.join(BODIES, "body_2.glb"))
TRIANGLES = 18000
SIZE = 2048
ARMPIT = (.275, .405)  # above his middle: the sleeves are cut free from the shirt up to here
CROTCH = -.18  # above his middle: under it each leg moves alone
WRIST = .15  # above his middle: under it a hand can touch the clothes
EASE = dict(head=.65, cloth=.6, limbs=.66, hands=1)  # how easily each part loses triangles
HEAD_DETAIL = 1.8  # the head is this much bigger while triangles are taken away
NECK_Y = 1.611     # the kit laid flat starts here (as in outfit.py)
START = time.time()


def xyz(*p):
    return np.array(p, float)


# lift: his soles to 0. joints: read on slices of the model. fingers: the ends of his hands.
# shorts, socks, shoe: heights of the leg of the shorts, of the top of his (new, long) socks, of the shoe.
# own: he keeps the clothes of his photograph (then also: the bottom of the collar, sleeves and shirt).
# slit: where the sleeves are glued to the sides of the shirt, from the lowest place up to the armpit.
# touch: up to here his arms touch the shirt (without it: only his hands, WRIST).
# build: False: he keeps the build of his model exactly (no Athlete). sign: where the sides of his shoes bear the
# sign of a real maker (lowest, highest, furthest back and ahead): made plain, the game shows no real brand.
# slit_top: up to here white stains on the sides of his black shirt are painted black.
# seam: where the sleeves are sewn, at the armpit and at the shoulder. face: from the chin to the hair.
def mirrored(joints):
    """The joints of the left side, on both sides."""
    out = dict(joints)
    for name, at in joints.items():
        if name.startswith("Left"):
            out["Right" + name[4:]] = at * [-1, 1, 1]
    return out


MEN = [dict(
    own=True, build=False, slit_top=1.36, sign=(.032, .092, -.075, .07), lift=.952, head_yaw=-.04, head_middle=.008,
    joints={
        "Hips": xyz(0, 1.02, -.02), "Neck": xyz(0, 1.572, -.05), "Head": xyz(.005, 1.652, -.03),
        "HeadTop_End": xyz(.01, 1.857, -.035),
        "LeftShoulder": xyz(.05, 1.53, -.045), "RightShoulder": xyz(-.05, 1.53, -.045),
        "LeftArm": xyz(.172, 1.495, -.06), "RightArm": xyz(-.172, 1.495, -.055),
        "LeftForeArm": xyz(.226, 1.187, -.058), "RightForeArm": xyz(-.23, 1.187, -.05),
        "LeftHand": xyz(.25, .95, -.002), "RightHand": xyz(-.256, .95, .025),
        "LeftUpLeg": xyz(.098, .98, -.015), "RightUpLeg": xyz(-.098, .98, -.015),
        "LeftLeg": xyz(.123, .542, -.047), "RightLeg": xyz(-.137, .542, -.05),
        "LeftFoot": xyz(.172, .092, -.062), "RightFoot": xyz(-.180, .092, -.08),
        "LeftToeBase": xyz(.205, .03, .10), "RightToeBase": xyz(-.225, .03, .075)},
    fingers={"Left": xyz(.238, .80, .055), "Right": xyz(-.248, .80, .065)},
    collar=1.59, sleeve=1.235, hem=.95, shorts=.63, socks=.235, shoe=.115, touch=.285, ease=dict(limbs=.75), slit=(.154, .166), seam=(.187, .206), head=1.652, face=(1.652, 1.814), head_detail=1.2), dict(
    own=True, build=False, strip=.058, lift=.952, head_yaw=0, head_middle=0,
    joints=mirrored({
        "Hips": xyz(0, 1.02, -.01), "Neck": xyz(0, 1.572, -.04), "Head": xyz(0, 1.645, -.01),
        "HeadTop_End": xyz(0, 1.90, 0), "LeftShoulder": xyz(.055, 1.53, -.035), "LeftArm": xyz(.19, 1.495, -.035),
        "LeftForeArm": xyz(.262, 1.187, -.034), "LeftHand": xyz(.286, .945, .07), "LeftUpLeg": xyz(.10, .98, -.005),
        "LeftLeg": xyz(.135, .542, -.018), "LeftFoot": xyz(.178, .092, -.066), "LeftToeBase": xyz(.21, .03, .085)}),
    fingers={"Left": xyz(.245, .76, .12), "Right": xyz(-.245, .76, .12)},
    collar=1.57, sleeve=1.287, hem=.875, shorts=.582, socks=.512, shoe=.132, ease=dict(limbs=.75), slit=(.188, .197), seam=(.2, .215), head=1.63, face=(1.61, 1.84)), dict(
    own=True, build=False, strip=.058, lift=.952, head_yaw=0, head_middle=0,
    joints=mirrored({
        "Hips": xyz(0, 1.02, -.01), "Neck": xyz(0, 1.572, -.045), "Head": xyz(0, 1.645, -.02),
        "HeadTop_End": xyz(0, 1.90, -.01), "LeftShoulder": xyz(.055, 1.53, -.04), "LeftArm": xyz(.185, 1.495, -.045),
        "LeftForeArm": xyz(.325, 1.187, -.058), "LeftHand": xyz(.465, .955, .018), "LeftUpLeg": xyz(.10, .98, -.008),
        "LeftLeg": xyz(.137, .542, -.022), "LeftFoot": xyz(.177, .092, -.062), "LeftToeBase": xyz(.20, .03, .08)}),
    fingers={"Left": xyz(.495, .79, .05), "Right": xyz(-.495, .79, .05)},
    collar=1.57, sleeve=1.272, hem=.864, shorts=.612, socks=.485, shoe=.126, slit=(.199, .2), seam=(.21, .22), head=1.63, face=(1.605, 1.83))]


def say(*what):
    print("%3.0fs" % (time.time() - START), *what, flush=True)


def unit(a):
    return a / (np.linalg.norm(a, axis=-1, keepdims=True) + 1e-12)


def ramp(x, wide):
    """0 to 1 around x = 0."""
    return np.clip(.5 + x / wide, 0, 1)


def normals(pos, tri):
    face = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    out = np.zeros_like(pos)
    for k in range(3):
        np.add.at(out, tri[:, k], face)
    return unit(out)


def sample(image, uv):
    h, w = image.shape[:2]
    x, y = np.clip(uv[..., 0] * w - .5, 0, w - 1.001), np.clip(uv[..., 1] * h - .5, 0, h - 1.001)
    i, j = x.astype(int), y.astype(int)
    a, b = (x - i)[..., None], (y - j)[..., None]
    return (image[j, i] * (1 - a) + image[j, i + 1] * a) * (1 - b) + (image[j + 1, i] * (1 - a) + image[j + 1, i + 1] * a) * b


def read_glb(path):
    """The json of a GLB and a reader of its accessors."""
    with open(path, "rb") as f:
        raw = f.read()
    size = struct.unpack("<I", raw[12:16])[0]
    doc, base = json.loads(raw[20:20 + size]), 28 + size

    def view(index):
        v = doc["bufferViews"][index]
        return raw[base + v.get("byteOffset", 0):][:v["byteLength"]]

    def accessor(index):
        a = doc["accessors"][index]
        wide = {"MAT4": 16, "VEC4": 4, "VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        kind = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        return np.frombuffer(view(a["bufferView"]), kind, a["count"] * wide, a.get("byteOffset", 0)).reshape(-1, wide)
    return doc, view, accessor


class Surface:
    """The full model: welded points, triangles, uv of each corner, the photograph, and what each point is."""

    def __init__(self, path, man):
        import io
        doc, view, accessor = read_glb(path)
        part = doc["meshes"][0]["primitives"][0]
        pos, uv = accessor(part["attributes"]["POSITION"]), accessor(part["attributes"]["TEXCOORD_0"])
        tri = accessor(part["indices"]).reshape(-1, 3).astype(int)
        color = doc["materials"][part["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        picture = view(doc["images"][doc["textures"][color]["source"]]["bufferView"])
        self.photo = np.asarray(Image.open(io.BytesIO(picture)).convert("RGB")).astype(np.float32) / 255
        _, first, welded = np.unique(np.round(pos, 5), axis=0, return_index=True, return_inverse=True)
        welded = welded.ravel()
        self.man, self.uv, self.tri = man, uv[tri], welded[tri]
        self.pos = pos[first].astype(float) + [0, man["lift"], 0]
        count = len(self.pos)
        corner = sample(self.photo, self.uv.reshape(-1, 2))
        times = np.bincount(self.tri.ravel(), minlength=count)
        self.color = np.stack([np.bincount(self.tri.ravel(), corner[:, k], count) / times for k in range(3)], 1)
        edges = np.unique(np.sort(np.concatenate([self.tri[:, [0, 1]], self.tri[:, [1, 2]], self.tri[:, [2, 0]]]), 1), axis=0)
        both = (np.r_[edges[:, 0], edges[:, 1]], np.r_[edges[:, 1], edges[:, 0]])
        near = coo_matrix((np.ones(len(edges) * 2, np.float32), both), (count, count)).tocsr()
        self.around = diags(1 / np.asarray(near.sum(1)).ravel()) @ near
        length = np.linalg.norm(self.pos[edges[:, 0]] - self.pos[edges[:, 1]], axis=1) + 1e-7
        self.roads = coo_matrix((length, (edges[:, 0], edges[:, 1])), (count, count)).tocsr()
        self.nrm = normals(self.pos, self.tri)

    def soft(self, x, rounds):
        x = x.astype(np.float32)
        for _ in range(rounds):
            x = .4 * x + .6 * (self.around @ x)
        return x

    def far(self, start, limit):
        """Meters to walk on the surface from the points of `start`."""
        return np.minimum(dijkstra(self.roads, False, np.where(start)[0], min_only=True, limit=limit), limit)

    def spread(self, value, inside, rounds):
        """Carries `value` a little outside of where it is known."""
        inside, value = inside.astype(np.float32), value.astype(np.float32)
        for _ in range(rounds):
            total = self.around @ inside
            new = (inside < .5) & (total > .01)
            more = self.around @ (value * (inside if value.ndim == 1 else inside[:, None]))
            more /= np.maximum(total, .01) if value.ndim == 1 else np.maximum(total, .01)[:, None]
            value = np.where(new if value.ndim == 1 else new[:, None], more, value)
            inside = np.where(new, 1, inside)
        return value

    def find_arms(self):
        """Arms and hands, also where they touch the clothes: the nearer of arm and trunk, walking on
        the surface; below the wrist, what has the color of skin."""
        man, pos, y = self.man, self.pos, self.pos[:, 1] - self.man["lift"]
        side = abs(pos[:, 0])
        hands = np.zeros(len(pos), bool)
        for name in ("Left", "Right"):
            a, b = man["joints"][name + "Hand"], man["fingers"][name]
            t = np.clip((pos - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
            hands |= (self.color.max(1) > .15) & (np.linalg.norm(pos - a - t[:, None] * (b - a), axis=1) < .03) & (y < 0)
        arm = self.far(((side > .25) & (y > .05) & (y < .45)) | hands, .45)
        trunk = self.far(((side < .14) & (y > -.05) & (y < .6)) | (y < -.3), .45)
        self.arm = (arm < trunk) & (y < .33)
        brown = self.soft(abs(self.color[:, 0] - self.color[:, 2] - .2) < .155, 8) > .45
        ids = np.where(brown & (side > .165) & (y < -.02) & (y > -.21))[0]
        _, piece = connected_components(self.roads[ids][:, ids], False)
        hand = np.zeros(len(pos), bool)
        for k in np.argsort(-np.bincount(piece))[:2]:
            hand[ids[piece == k]] = True
        self.arm = self.soft(np.where(y < -.03, hand, self.arm), 4) > .5

    def keep_clothes(self):
        """His own outfit stays on the photograph: only what moves like cloth has to be known."""
        man, y = self.man, self.pos[:, 1]
        shirt = np.where(self.arm | (abs(self.pos[:, 0]) > .2), y > man["sleeve"], y > man["hem"]) & (y < man["collar"])
        shorts = ~self.arm & (y <= man["hem"]) & (y > man["shorts"])
        self.wears = np.stack([shirt, shorts, (y < man["socks"]) & (y >= man["shoe"]), y < man["shoe"]], 1).astype(np.float32)
        self.tone = np.median(self.color[self.arm & (y < man["sleeve"] - .05)], 0)
        if "sign" in man:
            self.plain_shoes(*man["sign"])

    def plain_shoes(self, low, high, back, ahead):
        """The sides of his shoes without the maker's sign, in form and in color."""
        y, z = self.pos[:, 1], self.pos[:, 2]
        side = self.soft(abs(self.nrm[:, 0]), 20) > .55
        self.plain = self.soft((y > low) & (y < high) & (z > back) & (z < ahead) & side, 12)
        share = self.plain[:, None]
        for _ in range(400):
            self.pos = np.where(share > .001, self.pos * (1 - share) + (self.around @ self.pos) * share, self.pos)
        self.nrm = normals(self.pos, self.tri)
        self.fill = self.soft(self.color, 150)
        # The model has white stains on the black shirt where the arms touched it.
        shirt = ~self.arm & (y > self.man["hem"] + .05) & (y < self.man["slit_top"]) & (abs(self.pos[:, 0]) > .09)
        stain = shirt & (self.soft(shirt & (self.color.max(1) > .16), 6) > .02)
        self.fill[stain] = np.median(self.color[shirt], 0)
        self.plain = np.maximum(self.plain, self.soft(stain, 2))
        say("shoes made plain:", int((self.plain > .5).sum()), "points,", int(stain.sum()), "points of stains")

    def undress(self):
        """Masks of what he wears, his skin without jewels, the trims and the folds."""
        man, pos = self.man, self.pos
        y, side = pos[:, 1] - man["lift"], abs(pos[:, 0])
        top, bottom = self.color.max(1), self.color.min(1)
        dark, white = top < .13, (bottom > .42) | ((top > .3) & (top - bottom < .22 * top))
        collar = .655 - .35 * (pos[:, 2] + .03)
        trunk = (y < collar) & (y > .30)
        trunk |= (y > man["shorts"] - man["lift"]) & (y <= .30) & ~self.arm
        trunk |= self.arm & (y > .24)
        middle = (abs(pos[:, 2] + .02) < .2) & (side < .15) & (y < .55) & (y > 0)
        cloth = self.soft(trunk & (dark | white | middle), 24) > .5
        self.find_collar(cloth, y)
        self.find_hem(y)
        cloth = np.where((y > .45) & (y < .7) & (side < .2), self.below_collar(pos) > 0, cloth)
        # Where an arm touched him the photograph has a stain of skin on the clothes.
        cloth |= (y > .1) & (y < .5) & ~self.arm
        cloth |= (y > .31) & (y < .5)
        cloth |= (y > man["shorts"] - man["lift"] + .025) & (y < .1) & ~self.arm
        shirt = cloth & ((y > self.hem(pos)) | (y > .2))
        shorts = cloth & ~shirt & ~self.arm
        socks, shoe_top = man["socks"] - man["lift"], man["shoe"] - man["lift"]
        shoe = self.soft(y < shoe_top + .35 * np.clip(pos[:, 2] + .02, 0, .09), 8)
        # shirt, shorts, socks, boots
        self.wears = np.stack([self.soft(shirt, 18), self.soft(shorts, 18), np.where(y > socks - .1, ramp(socks - y, .01), 1 - shoe), shoe], 1)
        bare, boots = self.wears.max(1) < .5, shoe > .5
        ear = (abs(pos[:, 0] - man["head_middle"]) > .062) & (pos[:, 2] < .0) & (y > .70)
        jewel = bare & white & ((y < .70) | ear) & (y < .80)
        jewel = (self.soft(jewel, 8) > .05) & bare
        skin = bare & ~jewel & ~dark & (top > .17) & (y < .72)
        self.tone = np.median(self.color[skin & (y < .6)], 0)
        fill = self.color.copy()
        fill[jewel] = self.color[skin][cKDTree(pos[skin]).query(pos[jewel], 30)[1]].mean(1)
        # Under the edge of the clothes the skin goes on, so that no other color shows there.
        shadow = self.soft(bare & dark & (y < collar + .04), 4) > .05
        clean = bare & ~jewel & ~white & ~shadow
        self.fill = np.where((self.spread(np.ones(len(pos)), clean, 14) > 0)[:, None], self.spread(np.where(clean[:, None], fill, self.tone), clean, 14), self.tone)
        self.fill[jewel] = fill[jewel]
        # The lamps of the photograph shine on his ears and in his hair like more jewels.
        behind = self.soft((pos[:, 2] < -.07) & (y > .74) & (top > .25), 4) > .02
        shiny = (ear & (y < .82) & (top > .36)) | behind
        self.fill[shiny] = np.where(behind[:, None], .06, self.color * (.36 / np.maximum(top, .36))[:, None])[shiny]
        self.cover = np.maximum(self.soft(jewel | (shadow & bare) | shiny, 2), ramp(self.wears.max(1) - .35, .2)) * (y < .9)
        # The surface closes over the necklace, the bracelet, the watch and the earrings.
        gone = self.soft(jewel | ((y > .50) & (y < .70) & white & (side < .12)), 5) > .08
        gone &= (side < .07) | (y < .66) | ear
        for _ in range(250):
            self.pos = np.where(gone[:, None], self.around @ self.pos, self.pos)
        # Street shoes lose their seams and their maker's sign.
        for _ in range(30):
            self.pos = np.where(boots[:, None], .5 * self.pos + .5 * (self.around @ self.pos), self.pos)
        self.nrm = normals(self.pos, self.tri)
        self.trim = self.trims(y, side, shirt, socks)
        smooth = self.pos.copy()
        for _ in range(45):
            smooth = self.around @ smooth
        self.fold = self.soft(np.clip(.5 + ((self.pos - smooth) * self.nrm).sum(1) / .009, 0, 1), 6)
        say("undressed: skin", (self.tone * 255).round(), "jewels", int(jewel.sum()), "points")

    def around_neck(self, pos):
        """Where a place is around the neck (0..1), and how far out and down from it."""
        x, z = pos[:, 0], pos[:, 2] + .05
        return (np.arctan2(x, z) + np.pi) / (2 * np.pi), np.hypot(x, z) - pos[:, 1]

    def find_collar(self, cloth, y):
        """The edge of the collar as one even line around the neck."""
        a, b = self.roads.nonzero()
        edge = a[(cloth[a] != cloth[b]) & (y[a] > .45) & (abs(self.pos[a, 0]) < .16)]
        turn, out = self.around_neck(self.pos[edge])
        slot, count = (turn * 48).astype(int) % 48, 48
        line = np.array([np.median(out[slot == k]) if (slot == k).sum() > 4 else np.nan for k in range(count)])
        known = np.where(~np.isnan(line))[0]
        line = np.interp(np.arange(count), known, line[known], period=count)
        line = ndimage.gaussian_filter1d(ndimage.median_filter(line, 7, mode="wrap"), 2, mode="wrap")
        self.collar = line

    def below_collar(self, pos):
        """Meters below the edge of the collar (less than 0: on the neck)."""
        turn, out = self.around_neck(pos)
        return (out - np.interp(turn * 48 - .5, np.arange(48), self.collar, period=48)) / 1.3

    def find_hem(self, y):
        """The bottom of the shirt all around him: where the cloth turns under."""
        pos, count = self.pos, 48
        turn = (np.arctan2(pos[:, 0], pos[:, 2] + .02) + np.pi) / (2 * np.pi) * count
        slot = turn.astype(int) % count
        under = ~self.arm & (y > -.075) & (y < .03) & (self.nrm[:, 1] < -.55) & (np.hypot(pos[:, 0] * .8, pos[:, 2] + .02) > .09)
        lip = np.full(count, np.nan)
        for k in range(count):
            here = y[under & (slot == k)]
            if len(here) > 12:
                lip[k] = np.percentile(here, 35)
        known = np.where(~np.isnan(lip))[0]
        lip = np.interp(np.arange(count), known, lip[known], period=count)
        for _ in range(3):
            lip = np.median(np.stack([np.roll(lip, k) for k in range(-4, 5)]), 0)
        self.lip = ndimage.gaussian_filter1d(lip, 1.5, mode="wrap")

    def hem(self, pos):
        """The height of the bottom of the shirt on this side of him (0: the middle of the model)."""
        turn = (np.arctan2(pos[:, 0], pos[:, 2] + .02) + np.pi) / (2 * np.pi) * len(self.lip)
        return np.interp(turn - .5, np.arange(len(self.lip)), self.lip, period=len(self.lip))

    def trims(self, y, side, shirt, socks):
        """The collar, the ends of the sleeves, the top of the socks."""
        edge = self.soft(self.far(~shirt, .04), 30)
        trim = ramp(.015 - edge, .004) * (y > .45)
        for sign in (1, -1):
            sleeve = shirt & (self.pos[:, 0] * sign > .2) & (y > .2) & (y < .42)
            at = np.linspace(.21, .30, 7)
            low = np.array([np.percentile(y[sleeve & (abs(side - x) < .012)], 2) for x in at])
            slope, start = np.polyfit(at, low, 1)
            zone = (self.pos[:, 0] * sign > .19) & (y > .2) & (y < .42)
            trim = np.where(zone, ramp(start + slope * side + .017 - y, .004), trim)
        trim = self.spread(trim, shirt | (y < -.3), 6)
        return np.where(y < -.3, ramp(y - socks + .022, .004), trim)

    def cut_hands_free(self):
        """Hands and sleeves that touch the clothes would pull them along: the triangles between go."""
        count = self.arm[self.tri].sum(1)
        web = (count > 0) & (count < 3) & (self.pos[self.tri].mean(1)[:, 1] < self.man["lift"] + self.man.get("touch", WRIST))
        self.tri, self.uv = self.tri[~web], self.uv[~web]


MUSCLE_LIGHT = 28  # how much lighter a muscle is than a hollow, per meter


class Athlete:
    """His clothes hang on him like a tube and a generated man has narrow shoulders and short legs: moving, there
    is no body to see. This gives him the build of one of our bodies: its depth and waist (plus some room for
    the cloth), its shoulders, its legs. Face, arms, outfit and pictures stay his own."""

    ROOM = 1.05  # the clothes are this much bigger than the shirt of our body
    LEVELS = np.linspace(-.25, 1.0, 26)  # from the hips (0) to the neck (1)

    def __init__(self, man, pos, arm):
        doc, _, accessor = read_glb(WEIGHTS_FROM)
        part = [m for m in doc["meshes"] if m["name"] == "body"][0]["primitives"][0]["attributes"]
        skin = doc["skins"][0]
        names = [glb_io.short(doc["nodes"][i]["name"]) for i in skin["joints"]]
        bind = np.linalg.inv(accessor(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))
        model = accessor(part["POSITION"]).astype(float)
        main = np.array(names)[accessor(part["JOINTS_0"])[np.arange(len(model)), accessor(part["WEIGHTS_0"]).argmax(1)]]
        size = man["joints"]["HeadTop_End"][1] / bind[names.index("HeadTop_End")][1, 3]
        theirs = {n: bind[i][:3, 3] * size for i, n in enumerate(names)}
        model = model * size
        self.joints = own = man["joints"]
        self.top = man["lift"] + ARMPIT[1]
        self.seam = man["slit"][1]
        inner = ~np.array(["Arm" in n or "Hand" in n for n in main])
        now, want = self.outline(pos[~arm], own), self.outline(model[inner], theirs)
        share = np.divide(want * self.ROOM, now, out=np.ones_like(now), where=now > .02)
        # Never fatter than he is; the chest and the shorts a little, the waist fully.
        share = np.clip(share, .7, 1)
        self.share = ndimage.gaussian_filter1d(share, 1.5, axis=0, mode="nearest")
        self.share[:, 0] = np.where(self.LEVELS > .55, 1, self.share[:, 0])
        self.share = ndimage.gaussian_filter1d(self.share, 1.0, axis=0, mode="nearest")
        fade = np.clip((self.LEVELS + .25) / .2, 0, 1)[:, None] * np.clip((1.0 - self.LEVELS) / .15, 0, 1)[:, None]
        self.share = 1 - (1 - self.share) * fade
        self.wide = max(0, theirs["LeftArm"][0] * .97 - own["LeftArm"][0])
        self.rows = [0, man["shoe"], own["Hips"][1], own["Neck"][1], 3], \
            [0, 0, theirs["Hips"][1] - own["Hips"][1]] + [min(.03, theirs["Neck"][1] - own["Neck"][1])] * 2
        say("athlete: waist x%.2f, front x%.2f, back x%.2f, shoulders +%.0f cm, hips +%.0f cm, neck +%.0f cm" % (
            *self.share[8:14].min(0), self.wide * 100, self.rows[1][2] * 100, self.rows[1][3] * 100))

    def outline(self, pos, joints):
        """Half the width, and how far the front and the back are from the spine, at each level."""
        hips, neck = joints["Hips"], joints["Neck"]
        level = (pos[:, 1] - hips[1]) / (neck[1] - hips[1])
        out = []
        for at in self.LEVELS:
            here = pos[abs(level - at) < .035]
            ahead = here[:, 2] - (hips[2] + (neck[2] - hips[2]) * at)
            out.append([np.percentile(abs(here[:, 0]), 97), np.percentile(ahead, 97), -np.percentile(ahead, 3)] if len(here) > 8 else [0, 0, 0])
        return np.array(out)

    def shape(self, pos, arm):
        hips, neck = self.joints["Hips"], self.joints["Neck"]
        out, y = pos.copy(), pos[:, 1]
        level = (y - hips[1]) / (neck[1] - hips[1])
        # Under the armpit an arm keeps its form; above it the sleeve goes with the shoulder.
        loose = arm & (y < self.top)
        share = np.stack([np.interp(level, self.LEVELS, self.share[:, k]) for k in range(3)], 1)
        share[loose] = 1
        spine = hips[2] + (neck[2] - hips[2]) * level
        ahead = pos[:, 2] - spine
        # From front to back without a crease at the sides.
        front = np.clip(.5 + ahead / .12, 0, 1)
        out[:, 0] *= share[:, 0]
        out[:, 2] = spine + ahead * (share[:, 1] * front + share[:, 2] * (1 - front))
        blade = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
        muscles = self.muscles(pos, level, loose, ahead)
        out[:, 2] += np.where(ahead > 0, muscles, -muscles)
        self.relief = muscles
        side = np.where(arm, 1, blade((abs(pos[:, 0]) - .05) / (self.seam - .05)) * blade((y - self.top + .16) / .16))
        out[:, 0] += np.sign(pos[:, 0]) * self.wide * side * (y > self.top - .7)
        out[:, 1] += np.interp(np.where(arm, np.maximum(y, self.top), y), *self.rows)
        return out

    def muscles(self, pos, level, loose, ahead):
        """What shows of an athlete through his shirt, in meters: chest, shoulder blades, the hollow of the back
        between them, the hollow under the chest."""
        x = abs(pos[:, 0])
        hill = lambda x0, wide, y0, high: np.exp(-((x - x0) / wide) ** 2 - ((level - y0) / high) ** 2)
        front, back = np.clip((ahead - .02) / .05, 0, 1), np.clip((-ahead - .02) / .05, 0, 1)
        chest = .012 * hill(.085, .06, .73, .11) - .009 * hill(.06, .09, .46, .10) - .006 * hill(0, .02, .68, .14)
        spine = .009 * hill(.095, .05, .74, .15) - .014 * hill(0, .028, .60, .26) - .008 * hill(.05, .09, .24, .13)
        return np.where(loose, 0, chest * front + spine * back)

    def joint(self, name, at):
        limb = "Arm" in name or "Hand" in name
        moved = self.shape(at[None], np.array([limb]))[0]
        # The trunk is thinner around its bones, they stay where they are in depth.
        return np.array([moved[0], moved[1], at[2]])


class Rig:
    """Our skeleton standing as he stands, and the weights of one of our bodies put on him."""

    def __init__(self, man):
        self.pack = glb_io.read_skeleton(PACK)
        doc, _, accessor = read_glb(WEIGHTS_FROM)
        part = [m for m in doc["meshes"] if m["name"] == "body"][0]["primitives"][0]["attributes"]
        skin = doc["skins"][0]
        self.names = names = [glb_io.short(doc["nodes"][i]["name"]) for i in skin["joints"]]
        bind = np.linalg.inv(accessor(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))
        pos, nrm = accessor(part["POSITION"]).astype(float), accessor(part["NORMAL"]).astype(float)
        joints, share = accessor(part["JOINTS_0"]), accessor(part["WEIGHTS_0"]).astype(float)
        self.weights = np.zeros((len(pos), len(names)))
        for k in range(4):
            np.add.at(self.weights, (np.arange(len(pos)), joints[:, k]), share[:, k])
        source = {n: bind[i][:3, 3] for i, n in enumerate(names)}
        self.fit = fit = dict(man["joints"])
        low, high = source["Hips"], source["Neck"]
        for n in ("Spine", "Spine1", "Spine2"):
            f = (source[n][1] - low[1]) / (high[1] - low[1])
            fit[n] = fit["Hips"] * (1 - f) + fit["Neck"] * f + [0, 0, source[n][2] - low[2] * (1 - f) - high[2] * f]
        for side in ("Left", "Right"):
            fit[side + "Toe_End"] = fit[side + "ToeBase"] + [0, -.02, .06]
        self.turn = {n: np.eye(3) for n in names}
        for side in ("Left", "Right"):
            for a, b in (("Arm", "ForeArm"), ("ForeArm", "Hand"), ("UpLeg", "Leg"), ("Leg", "Foot")):
                self.turn[side + a] = between(self.pack[side + b][3] - self.pack[side + a][3], fit[side + b] - fit[side + a])
            self.turn[side + "Hand"] = self.turn[side + "ForeArm"]
            ahead = fit[side + "ToeBase"] - fit[side + "Foot"]
            for n in ("Foot", "ToeBase", "Toe_End"):
                self.turn[side + n] = about_y(np.arctan2(ahead[0], ahead[2]))
        at, facing = np.zeros_like(pos), np.zeros_like(pos)
        for i, n in enumerate(names):
            at += self.weights[:, i:i + 1] * ((pos - source[n]) @ self.turn[n].T + fit[n])
            facing += self.weights[:, i:i + 1] * (nrm @ self.turn[n].T)
        self.facing, self.tree = unit(facing), cKDTree(at)
        self.turn["Head"] = about_y(man["head_yaw"])
        self.lift, self.head, self.slit = man["lift"], man["head"], man["slit"]

    def weigh(self, pos, nrm, tri, arm, stood):
        """`stood`: the points before Athlete: the heights in MEN are measured there."""
        far, near = self.tree.query(pos, 24)
        same_side = np.einsum("ijk,ik->ij", self.facing[near], nrm) > .1
        share = np.where(same_side, 1, 1e-6) / (far + .004) ** 2
        w = np.einsum("ij,ijk->ik", share / share.sum(1)[:, None], self.weights[near])
        edges = np.unique(np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), 1), axis=0)
        both = (np.r_[edges[:, 0], edges[:, 1]], np.r_[edges[:, 1], edges[:, 0]])
        around = coo_matrix((np.ones(len(edges) * 2), both), (len(pos), len(pos))).tocsr()
        around = diags(1 / np.maximum(1, np.asarray(around.sum(1)).ravel())) @ around
        arm_bone = np.array(["Arm" in n or "Hand" in n for n in self.names])
        high, side = stood[:, 1] - self.lift, np.sign(pos[:, 0])
        # How much an arm may pull the trunk (and the trunk an arm), and a leg the other leg.
        mixed = np.clip((high - ARMPIT[0]) / (ARMPIT[1] + .015 - ARMPIT[0]), 0, 1)
        joined = high > CROTCH
        stranger = np.zeros((len(pos), len(self.names)))
        for i, n in enumerate(self.names):
            if arm_bone[i]:
                stranger[:, i] = np.where(arm, 0, 1 - mixed)
            else:
                stranger[:, i] = np.where(arm, 1 - mixed, 0)
                if n.endswith(("Leg", "Foot", "ToeBase", "Toe_End")):
                    other = side < 0 if n.startswith("Left") else side > 0
                    stranger[:, i] = np.maximum(stranger[:, i], other & ~joined)
        keep = 1 - stranger

        def tidy(w):
            """Below the armpit the arms follow only arm bones, the trunk none of them; a leg only itself."""
            w = w * keep
            empty = w.sum(1) < 1e-6
            for kind in (False, True):
                good, bad = np.where(~empty & (arm == kind))[0], np.where(empty & (arm == kind))[0]
                if len(bad):
                    w[bad] = w[good[cKDTree(pos[good]).query(pos[bad])[1]]]
            return w / w.sum(1)[:, None]
        w = tidy(w)
        # Where a sleeve or a leg begins the cloth is held by both sides of the fold.
        for _ in range(10):
            w = tidy(.5 * w + .5 * (around @ w))
        for at, wide, bones in [((0, CROTCH), .3, {"Hips": .7})] + [
                ((s * self.slit[1], ARMPIT[1]), .13, {n + "Arm": .5, n + "Shoulder": .15, "Spine2": .35}) for s, n in ((1, "Left"), (-1, "Right"))]:
            hold = np.clip(1 - np.hypot(stood[:, 0] - at[0], high - at[1]) / wide, 0, 1)
            hold = (hold * hold * (3 - 2 * hold))[:, None]
            held = np.array([bones.get(n, 0.) for n in self.names])
            w = (1 - hold) * w + hold * (held + (1 - held.sum()) * w)
        for _ in range(6):
            w = .5 * w + .5 * (around @ w)
        self.bend(w, pos)
        self.bend_back(w, pos[:, 1])
        head = stood[:, 1] > self.head
        w[head] = 0
        w[head, self.names.index("Head")] = 1
        # The crotch hold and the smoothing above leave the hips on the whole thigh, which then goes flat when
        # the leg swings high (2026-12-27): below the hip the trunk lets go of it (thigh_weights.py).
        return thigh_weights.release(pos, w, self.names, self.fit)

    def bend(self, w, pos):
        """The tidying above spreads a joint over the whole limb, which then bends like rubber: here an elbow, a
        knee, a wrist and an ankle bend within a few centimeters, as on our bodies."""
        for side in ("Left", "Right"):
            for limb, soft in ((("Arm", "ForeArm", "Hand"), (.045, .03)), (("UpLeg", "Leg", "Foot"), (.065, .04))):
                own = [self.names.index(side + n) for n in limb]
                last = own[2:] + [self.names.index(side + n) for n in ("ToeBase", "Toe_End") if limb[2] == "Foot" and side + n in self.names]
                a, b, c = (self.fit[side + n] for n in limb)
                part = lambda way, at, wide: np.clip(.5 + (pos - at) @ unit(way) / (2 * wide), 0, 1)
                smooth = lambda x: x * x * (3 - 2 * x)
                low, end = smooth(part(c - a, b, soft[0])), smooth(part(c - b, c, soft[1]))
                every = own[:2] + last
                mass, inner = w[:, every].sum(1), w[:, last] + 1e-9
                w[:, own[0]], w[:, own[1]] = mass * (1 - low), mass * low * (1 - end)
                w[:, last] = (mass * low * end)[:, None] * inner / inner.sum(1)[:, None]

    def bend_back(self, w, y):
        """The same for the trunk: each height follows its own part of the spine, and above the hips no thigh
        pulls on the back."""
        fit = self.fit
        spine = [self.names.index(n) for n in ("Hips", "Spine", "Spine1", "Spine2")]
        middle = lambda a, b: (fit[a][1] + fit[b][1]) / 2
        at = [fit["Hips"][1], middle("Spine", "Spine1"), middle("Spine1", "Spine2"), middle("Spine2", "Neck")]
        thighs = [self.names.index(n) for n in ("LeftUpLeg", "RightUpLeg")]
        held = np.clip((y - fit["Hips"][1]) / .12, 0, 1)[:, None]
        loose = (w[:, thighs] * held).sum(1)
        w[:, thighs] *= 1 - held
        mass = w[:, spine].sum(1) + loose
        for k, i in enumerate(spine):
            w[:, i] = mass * np.interp(y, at, np.eye(4)[k])

    def bones(self):
        """The skeleton for glb_io.write_glb: resting in the T-pose of the movements, bound as he stands."""
        rest, fit, pack = {}, self.fit, self.pack
        for b in self.names:
            parent, at = pack[b][0], pack[b][3]
            if parent not in rest:
                rest[b] = fit[b].copy()
            elif b.endswith(("ForeArm", "Hand", "Foot")) or (b.endswith("Leg") and not b.endswith("UpLeg")):
                rest[b] = rest[parent] + unit(at - pack[parent][3]) * np.linalg.norm(fit[b] - fit[parent])
            elif "Toe" in b:
                rest[b] = rest[parent] + self.turn[parent].T @ (fit[b] - fit[parent])
            else:
                rest[b] = rest[parent] + fit[b] - fit[parent]
        lift = [0, fit["LeftFoot"][1] - rest["LeftFoot"][1], 0]
        rest = {b: p + lift for b, p in rest.items()}
        out = []
        for b in self.names:
            parent, local, rot, _ = pack[b]
            matrix = np.eye(4)
            matrix[:3, :3], matrix[:3, 3] = self.turn[b] @ rot, fit[b]
            offset = pack[parent][2].T @ (rest[b] - rest[parent]) if parent in rest else rest[b]
            out.append((b, self.names.index(parent) if parent in self.names else -1, local, offset, matrix))
        return out


def between(a, b):
    a, b = unit(a), unit(b)
    v = np.cross(a, b)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + a @ b)


def about_y(angle):
    c, s = np.cos(angle), np.sin(angle)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


class Light:
    """The model with few triangles and its flat map."""

    def __init__(self, full):
        self.full, self.lift = full, full.man["lift"]
        self.reduce()
        self.unfold()

    def reduce(self):
        full, start = self.full, self.lift + .648
        detail = full.man.get("head_detail", HEAD_DETAIL)
        grow = lambda y: 1 + (detail - 1) * np.clip((y - start) / .08, 0, 1)
        table = np.linspace(-.1, 2.1, 8001)
        big = start + (table - start) * grow(table)
        f = grow(full.pos[:, 1])
        warped = np.stack([full.pos[:, 0] * f, start + (full.pos[:, 1] - start) * f, (full.pos[:, 2] + .03) * f - .03], 1)
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o)
        me = bpy.data.meshes.new("man")
        me.vertices.add(len(warped))
        me.vertices.foreach_set("co", warped.ravel())
        me.loops.add(len(full.tri) * 3)
        me.loops.foreach_set("vertex_index", full.tri.ravel().astype("i4"))
        me.polygons.add(len(full.tri))
        me.polygons.foreach_set("loop_start", np.arange(len(full.tri), dtype="i4") * 3)
        me.update(calc_edges=True)
        ob = bpy.data.objects.new("man", me)
        bpy.context.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        # The hands stay closed: the face and the clothes keep more of the triangles.
        y = full.pos[:, 1] - self.lift
        cloth = (y > -.37) & (y < .62) & ~(full.arm & (y < .3))
        head = y >= .62
        keep = ob.vertex_groups.new(name="keep")
        hands = full.arm & (y < .02)
        for part, here in (("head", head), ("cloth", cloth), ("hands", hands), ("limbs", ~cloth & ~head & ~hands)):
            keep.add(np.where(here)[0].tolist(), full.man.get("ease", {}).get(part, EASE[part]), "REPLACE")
        mod = ob.modifiers.new("less", "DECIMATE")
        mod.vertex_group = "keep"
        mod.ratio, mod.use_collapse_triangulate = TRIANGLES / len(full.tri), True
        bpy.ops.object.modifier_apply(modifier="less")
        self.mesh = ob.data
        p = np.array([v.co for v in self.mesh.vertices])
        y = np.interp(p[:, 1], big, table)
        f = grow(y)
        p = np.stack([p[:, 0] / f, y, (p[:, 2] + .03) / f - .03], 1)
        self.mesh.vertices.foreach_set("co", p.ravel())
        self.cut_sleeves_free(ob)
        p = np.array([v.co for v in self.mesh.vertices])
        tree = cKDTree(full.pos)
        arm = full.arm[tree.query(p, 3)[1]].sum(1) >= 2
        bm = bmesh.new()
        bm.from_mesh(self.mesh)
        web = [f for f in bm.faces if 0 < sum(arm[v.index] for v in f.verts) < 3 and f.calc_center_median().y < self.lift + full.man.get("touch", WRIST)]
        bmesh.ops.delete(bm, geom=web, context="FACES_ONLY")
        bm.to_mesh(self.mesh)
        bm.free()
        self.mend()
        self.pos = np.array([v.co for v in self.mesh.vertices])
        arm = full.arm[tree.query(self.pos, 3)[1]].sum(1) >= 2
        self.tri = np.array([list(q.vertices) for q in self.mesh.polygons])
        own = normals(self.pos, self.tri)
        near = full.nrm[tree.query(self.pos, 10)[1]]
        near = near * (np.einsum("ijk,ik->ij", near, own) > .2)[..., None]
        self.nrm = unit(near.sum(1) + own * .5)
        if not full.man.get("build", True):
            # A sock is a smooth tube, its folds are in the picture of the slopes: with the fold in both, the cuff had
            # gray patches the size of the triangles.
            i = np.r_[self.tri[:, 0], self.tri[:, 1], self.tri[:, 2]]
            j = np.r_[self.tri[:, 1], self.tri[:, 2], self.tri[:, 0]]
            low = ((self.pos[:, 1] < full.man["socks"] + .05) & (self.pos[:, 1] > full.man["shoe"] + .03))[:, None]
            for _ in range(6):
                around = self.nrm.copy()
                np.add.at(around, i, self.nrm[j])
                np.add.at(around, j, self.nrm[i])
                self.nrm = np.where(low, unit(around), self.nrm)
        seam = np.interp(self.pos[:, 1] - self.lift, [.33, .56], full.man["seam"])
        self.arm = np.where(self.pos[:, 1] > self.lift + ARMPIT[1] - .004, abs(self.pos[:, 0]) > seam, self.loose(arm))
        self.part_arms()
        self.smooth_sides(tree)
        say("light:", len(self.tri), "triangles,", len(web), "between hand and clothes")

    @staticmethod
    def drop_bits(bm):
        """Pieces of a few triangles that hang in the air."""
        seen = set()
        for first in list(bm.faces):
            if first in seen:
                continue
            piece, ways = {first}, [first]
            while ways:
                for edge in ways.pop().edges:
                    for f in edge.link_faces:
                        if f not in piece:
                            piece.add(f)
                            ways.append(f)
            seen |= piece
            if len(piece) < 40:
                for f in piece:
                    f.tag = True
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.tag], context="FACES_ONLY")

    def part_arms(self):
        """The last triangles between an arm and the shirt go, and the two holes are closed: else a raised arm
        pulls a flap of cloth out of his side."""
        self.mesh.update()
        bm = bmesh.new()
        bm.from_mesh(self.mesh)
        faces = [f for f in bm.faces if 0 < sum(self.arm[v.index] for v in f.verts) < len(f.verts)
                 and WRIST - .05 < f.calc_center_median().y - self.lift < ARMPIT[1] - .035]
        bmesh.ops.delete(bm, geom=faces, context="FACES_ONLY")
        self.drop_bits(bm)
        for kind in (False, True):
            self.close(bm, kind)
        # Plates that stand in the air between the sleeve and the shirt.
        skin = BVHTree.FromPolygons(self.full.pos.tolist(), self.full.tri.tolist())
        plates = []
        for f in bm.faces:
            at = f.calc_center_median()
            if .05 < at.y - self.lift < ARMPIT[1] and .1 < abs(at.x) < .32:
                near, way, _, _ = skin.find_nearest(at)
                if (at - near).dot(way) > .006:
                    plates.append(f)
        bmesh.ops.delete(bm, geom=plates, context="FACES_ONLY")
        say("plates in the air:", len(plates))
        say("arm parted from the shirt:", len(faces), "triangles, left open:", sum(e.is_boundary for e in bm.edges))
        bm.to_mesh(self.mesh)
        bm.free()
        self.tri = np.array([list(q.vertices) for q in self.mesh.polygons])

    def smooth_sides(self, tree):
        """Where an arm or a hand touched the clothes, small points of cloth stay: they go back in line."""
        edges = np.concatenate([self.tri[:, [0, 1]], self.tri[:, [1, 2]], self.tri[:, [2, 0]]])
        count = len(self.pos)
        roads = coo_matrix((np.ones(len(edges)), edges.T), (count, count)).tocsr()
        roads = ((roads + roads.T) > 0).astype(float)
        near = cKDTree(self.full.pos[self.full.arm]).query(self.pos)[0] < .035
        side = near & ~self.arm & (self.pos[:, 1] - self.lift < ARMPIT[1]) & (np.asarray(roads.sum(1)).ravel() > 0)
        around = diags(1 / np.maximum(1, np.asarray(roads.sum(1)).ravel())) @ roads
        moved = np.zeros(count, bool)
        for _ in range(6):
            line = around @ self.pos
            out = side & (np.linalg.norm(line - self.pos, axis=1) > .009)
            self.pos[out] = line[out]
            moved |= out
        self.mesh.vertices.foreach_set("co", self.pos.astype("f4").ravel())
        self.mesh.update()
        say("points of cloth put back in line:", moved.sum())

    def close(self, bm, kind):
        """Closes the open edges of the arms (`kind` True) or of the rest, each side on its own."""
        after = {}
        for e in bm.edges:
            if e.is_boundary and all(self.arm[v.index] == kind for v in e.verts):
                loop = e.link_loops[0]
                # The new face goes the other way along the edge.
                after.setdefault(loop.link_loop_next.vert, []).append(loop.vert)
        while after:
            ends = {v for ways in after.values() for v in ways}
            first = next((v for v in after if v not in ends), next(iter(after)))
            line = [first]
            while line[-1] in after:
                ways = after[line[-1]]
                then = ways.pop()
                if not ways:
                    del after[line[-1]]
                if then in line:
                    line = line[line.index(then):]
                    break
                line.append(then)
            if len(line) > 2 and not bm.faces.get(line):
                bmesh.ops.triangulate(bm, faces=[bm.faces.new(line)])

    def loose(self, arm):
        """Under the armpits an arm is a piece of its own: every point of a piece without the middle of him."""
        high, out = self.pos[:, 1] - self.lift, arm.copy()
        ids = np.where((high < ARMPIT[1] - .004) & (high > WRIST))[0]
        edges = np.concatenate([self.tri[:, [0, 1]], self.tri[:, [1, 2]]])
        roads = coo_matrix((np.ones(len(edges)), edges.T), (len(arm), len(arm))).tocsr()
        _, piece = connected_components(roads[ids][:, ids], False)
        for k in range(piece.max() + 1):
            here = ids[piece == k]
            if abs(self.pos[here, 0]).min() > .13:
                # find_arms stops at the sleeve: a piece that goes out this far is an arm with its sleeve.
                out[here] = arm[here].mean() > .5 or abs(self.pos[here, 0]).max() > .23
            elif abs(self.pos[here, 0]).max() < .23:
                out[here] = False
            else:
                # The slit did not go through everywhere: find_arms knows the arm below the sleeve, above it what
                # is outside of the slit is the arm.
                out[here] = np.where(high[here] < .3, arm[here], abs(self.pos[here, 0]) > np.interp(high[here], ARMPIT, self.full.man["slit"]))
                say("an arm still holds to the shirt:", len(here), "points,",
                    int((np.ptp(out[self.tri[np.isin(self.tri, here).all(1)]].astype(int), 1) > 0).sum()), "triangles between")
        return out

    def cut_sleeves_free(self, ob):
        """The model has the sleeves glued to the sides of the shirt: a thin slit up to the armpit, closed on
        both sides, so that a swinging arm does not pull the shirt along."""
        slit_at = self.full.man["slit"]
        before = bmesh.new()
        before.from_mesh(ob.data)
        solid = BVHTree.FromBMesh(before)
        before.free()
        for side in (1, -1):
            corners = [(side * slit_at[k] + dx, self.lift + ARMPIT[k], z) for k in (0, 1) for dx in (-.003, .003) for z in (-.165, .06)]
            me = bpy.data.meshes.new("slit")
            me.from_pydata(corners, [], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])
            bm = bmesh.new()
            bm.from_mesh(me)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=7, use_grid_fill=True)
            bm.to_mesh(me)
            bm.free()
            slit = bpy.data.objects.new("slit", me)
            bpy.context.collection.objects.link(slit)
            mod = ob.modifiers.new("slit", "BOOLEAN")
            mod.operation, mod.solver, mod.object = "DIFFERENCE", "EXACT", slit
            bpy.context.view_layer.objects.active = ob
            bpy.ops.object.modifier_apply(modifier="slit")
            bpy.data.objects.remove(slit)
        self.mesh = ob.data
        bm = bmesh.new()
        bm.from_mesh(self.mesh)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        # Where his surface is not clean the walls of the slit also stand outside of him.
        walls = []
        for f in bm.faces:
            at = f.calc_center_median()
            y = at.y - self.lift
            line = np.interp(y, ARMPIT, slit_at)
            if 0 < y < ARMPIT[1] + .01 and abs(abs(abs(at.x) - line) - .003) < 4e-4 and abs(f.normal.x) > .9:
                near, way, _, _ = solid.find_nearest(at)
                if (at - near).dot(way) > .002:
                    walls.append(f)
        say("walls outside of him:", len(walls))
        bmesh.ops.delete(bm, geom=walls, context="FACES")
        bmesh.ops.dissolve_degenerate(bm, dist=1e-4, edges=bm.edges)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.to_mesh(self.mesh)
        bm.free()

    def mend(self):
        """After the cuts: no loose bits of a few triangles in the air, no holes."""
        bm = bmesh.new()
        bm.from_mesh(self.mesh)
        self.drop_bits(bm)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        # The model was closed: every hole comes from the cuts, under an arm or behind a hand.
        filled = bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)["faces"]
        bmesh.ops.triangulate(bm, faces=filled)
        say("holes closed:", len(filled), "left:", sum(e.is_boundary for e in bm.edges))
        bm.to_mesh(self.mesh)
        bm.free()

    def unfold(self):
        """The flat map: the face in one piece, seen from the front, and bigger than the rest."""
        def edit(*jobs):
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            for job in jobs:
                job()
            bpy.ops.object.mode_set(mode="OBJECT")

        def read():
            uv = np.zeros(len(self.tri) * 6, "f4")
            self.mesh.uv_layers[0].data.foreach_get("uv", uv)
            return uv.reshape(-1, 3, 2).astype(float)
        edit(lambda: bpy.ops.uv.smart_project(angle_limit=1.2, island_margin=.002, area_weight=0, scale_to_bounds=False))
        uv, p, tri, up = read(), self.pos, self.tri, self.lift
        c, face = p[tri].mean(1), np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
        front = (c[:, 1] > self.full.man["face"][0]) & (c[:, 1] < self.full.man["face"][1]) & (c[:, 2] > 0) & (unit(face)[:, 2] > .22) & (abs(c[:, 0] - self.full.man["head_middle"]) < .085)
        uv[front] = p[tri[front]][:, :, :2] + [5, 0]
        # Seen from the side an arm lies over the shirt: in one piece they would share the same pixels.
        uv[self.arm[tri].sum(1) >= 2] += [10, 0]
        key = np.concatenate([tri.reshape(-1, 1), np.round(uv.reshape(-1, 2) * 1e5).astype(np.int64)], 1)
        corner = np.unique(key, axis=0, return_inverse=True)[1].ravel().reshape(-1, 3)
        count = corner.max() + 1
        links = (np.r_[corner[:, 0], corner[:, 1]], np.r_[corner[:, 1], corner[:, 2]])
        island = connected_components(coo_matrix((np.ones(len(tri) * 2), links), (count, count)), False)[1][corner[:, 0]]
        area = np.linalg.norm(face, axis=1)
        e1, e2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]
        flat = np.bincount(island, abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]))
        head, hand = c[:, 1] > up + .66, (abs(c[:, 0]) > .2) & (c[:, 1] < up + .05) & (c[:, 1] > .75)
        want = np.where(head & (c[:, 2] > -.005), 3.6, np.where(head, .55, np.where(hand, 1.5, 1.0)))
        size = np.maximum(np.bincount(island, area), 1e-12)
        scale = np.bincount(island, area * want) / size * np.sqrt(size / np.maximum(flat, 1e-12))
        middle = np.stack([np.bincount(island, uv[:, :, k].mean(1)) / np.bincount(island) for k in (0, 1)], 1)[island][:, None]
        uv = (uv - middle) * scale[island][:, None, None] + middle
        self.mesh.uv_layers[0].data.foreach_set("uv", uv.astype("f4").ravel())
        edit(lambda: bpy.ops.uv.select_all(action="SELECT"), lambda: bpy.ops.uv.pack_islands(margin=.007, rotate=True, scale=True))
        self.uv = read()
        # The last rows of his pictures are left free for the edge of his shirt (shirt_hem.py paints it there).
        self.uv[..., 1] = (1 - self.uv[..., 1]) * (1 - self.full.man.get("strip", 0))
        # One vertex per place and uv, with its tangent (the way u goes; v goes up in the picture).
        key = np.concatenate([tri.reshape(-1, 1), np.round(self.uv.reshape(-1, 2) * 4e4).astype(np.int64)], 1)
        rows, idx = np.unique(key, axis=0, return_inverse=True)
        self.idx, self.vertex = idx.ravel().reshape(-1, 3), rows[:, 0]
        self.flat = np.zeros((len(rows), 2))
        self.flat[self.idx.ravel()] = self.uv.reshape(-1, 2)
        q1, q2 = p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]]
        e1, e2 = self.uv[:, 1] - self.uv[:, 0], self.uv[:, 2] - self.uv[:, 0]
        det = (e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0])[:, None]
        det = np.where(abs(det) < 1e-14, 1e-14, det)
        right, high = unit((q1 * e2[:, 1:] - q2 * e1[:, 1:]) / det), unit((q1 * e2[:, :1] - q2 * e1[:, :1]) / det)
        t, b = np.zeros((len(rows), 3)), np.zeros((len(rows), 3))
        for k in range(3):
            np.add.at(t, self.idx[:, k], right * area[:, None])
            np.add.at(b, self.idx[:, k], high * area[:, None])
        n = self.nrm[self.vertex]
        self.tangent = unit(t - n * (t * n).sum(1)[:, None])
        self.hand = np.where((np.cross(n, self.tangent) * b).sum(1) < 0, -1.0, 1.0)

    def texels(self):
        """For every pixel of the pictures: its triangle (-1: none) and its place in it."""
        owner, place = np.full((SIZE, SIZE), -1, np.int32), np.zeros((SIZE, SIZE, 2), np.float32)
        shared = 0
        for f, (a, b, c) in enumerate(self.uv * SIZE - .5):
            low = np.maximum(np.floor(np.minimum(np.minimum(a, b), c) - .6), 0).astype(int)
            high = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c) + .6), SIZE - 1).astype(int)
            x, y = np.meshgrid(np.arange(low[0], high[0] + 1), np.arange(low[1], high[1] + 1))
            det = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            if abs(det) < 1e-9:
                continue
            u = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / det
            v = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / det
            ok = (u >= -1e-4) & (v >= -1e-4) & (u + v <= 1 + 1e-4)
            shared += (owner[y[ok], x[ok]] >= 0).sum()
            owner[y[ok], x[ok]] = f
            place[y[ok], x[ok]] = np.stack([u[ok], v[ok]], 1)
        say("pixels of two triangles (should be about none):", shared)
        return owner, place


def bake(full, light, out):
    owner, place = light.texels()
    rows, columns = np.where(owner >= 0)
    f, uv = owner[rows, columns], place[rows, columns]
    share = np.stack([1 - uv.sum(1), uv[:, 0], uv[:, 1]], 1)
    mix = lambda corners: np.einsum("ij,ijk->ik", share, corners[f])
    at, facing = mix(light.pos[light.tri]), mix(light.nrm[light.tri])
    way = unit(facing)
    # The clothes look at the model without its arms: a forearm that hangs against the shirt would be painted on it.
    trunk = ~light.arm[light.tri].any(1)
    others = np.where(~full.arm[full.tri].all(1))[0]
    all_of_him = BVHTree.FromPolygons(full.pos.tolist(), full.tri.tolist())
    no_arms = BVHTree.FromPolygons(full.pos.tolist(), full.tri[others].tolist())
    global look

    def look(part):
        found = np.zeros((part[1] - part[0], 4))
        for k in range(*part):
            start, down, own = Vector(at[k]), Vector(-way[k]), trunk[f[k]]
            tree = no_arms if own else all_of_him
            hit = tree.ray_cast(start - down * .012, down, .03)
            if hit[0] is None or hit[1].dot(down) > -.1:
                hit = tree.find_nearest(start)
            found[k - part[0]] = (*hit[0], others[hit[2]] if own else hit[2])
        return found
    cuts = np.linspace(0, len(f), 9).astype(int)
    with multiprocessing.get_context("fork").Pool(4) as pool:
        hits = np.concatenate(pool.map(look, list(zip(cuts[:-1], cuts[1:]))))
    tri = hits[:, 3].astype(int)
    corner = full.pos[full.tri[tri]]
    a, b, p = corner[:, 1] - corner[:, 0], corner[:, 2] - corner[:, 0], hits[:, :3] - corner[:, 0]
    aa, ab, bb, pa, pb = [(x * y).sum(1) for x, y in ((a, a), (a, b), (b, b), (p, a), (p, b))]
    det = aa * bb - ab * ab + 1e-18
    v, w = (bb * pa - ab * pb) / det, (aa * pb - ab * pa) / det
    inside = np.clip(np.stack([1 - v - w, v, w], 1), 0, 1)
    inside /= inside.sum(1)[:, None]
    read = lambda values: np.einsum("ij,ijk->ik", inside, values[full.tri[tri]])

    pictures = {"photo": sample(full.photo, np.einsum("ij,ijk->ik", inside, full.uv[tri]))}
    fold = np.ones((len(at), 1))
    if not full.man.get("own"):
        pictures["photo"], pictures["kit"], fold = team_kit(full, at, way, pictures["photo"], read, trunk[f])
    elif hasattr(full, "plain"):
        plain = read(full.plain[:, None])
        pictures["photo"] = pictures["photo"] * (1 - plain) + read(full.fill) * plain
    t = unit(mix(light.tangent[light.idx]))
    side = unit(np.cross(facing, t) * light.hand[light.idx[f, 0]][:, None])
    real = unit(read(full.nrm))
    slope = np.stack([(real * t).sum(1), (real * side).sum(1), np.maximum((real * way).sum(1), np.where(at[:, 1] < full.man["shorts"], .5, .15))], 1)
    # The shader finds the third number of the slope again: its place holds the folds.
    pictures["relief"] = np.concatenate([unit(slope)[:, :2] * .5 + .5, fold], 1)
    nearest = ndimage.distance_transform_edt(owner < 0, return_distances=False, return_indices=True)
    for name, values in pictures.items():
        picture = np.zeros((SIZE, SIZE, values.shape[1]), np.float32)
        picture[rows, columns] = values
        picture = np.clip(np.round(picture[tuple(nearest)] * 255), 0, 255).astype(np.uint8)
        Image.fromarray(picture).save("%s_%s.png" % (out, name))
    say("pictures")


def team_kit(full, at, way, color, read, trunk):
    """At the places `at`: his skin without what he wore, the parts of the kit with their trims, the folds."""
    cover = np.clip(read(full.cover[:, None]) * 1.5, 0, 1)
    color = color * (1 - cover) + read(full.fill) * cover
    # The edges of the clothes come from the points around, not from the ray: between two triangles of
    # the light model the rays lean, and straight edges would wave.
    far, near = cKDTree(full.pos).query(at, 14, workers=-1)
    # A finger that touches the shorts is not a hole in them.
    cloth = np.where(~full.arm)[0]
    far[trunk], other = cKDTree(full.pos[cloth]).query(at[trunk], 14, workers=-1)
    near[trunk] = cloth[other]
    weight = np.where(np.einsum("ijk,ik->ij", full.nrm[near], way) > .2, 1, 1e-4) / (far ** 2 + .003 ** 2)
    weight /= weight.sum(1)[:, None]
    around = lambda values: np.einsum("ij,ij...->i...", weight, values[near])
    wears, trim = around(full.wears), around(full.trim)
    # The top of the socks and its trim are level.
    socks = full.man["socks"] - at[:, 1]
    leg = (abs(socks) < .09)
    wears[leg] = 0
    wears[leg, 2], trim[leg] = ramp(socks[leg], .004), ramp(.022 - socks[leg], .003)
    # So are the collar and the bottom of the shirt.
    below = full.below_collar(at)
    height = at[:, 1] - full.man["lift"]
    neck = (height > .5) & (height < .7) & (abs(at[:, 0]) < .15) & (below < .05)
    wears[neck] = 0
    wears[neck, 0], trim[neck] = ramp(below[neck], .004), ramp(.016 - below[neck], .003)
    above = height - full.hem(at)
    waist = (abs(above) < .04) & (around(full.arm.astype(float)) < .5)
    wears[waist] = 0
    wears[waist, 0], wears[waist, 1] = ramp(above[waist], .003), ramp(-above[waist], .003)
    wears = np.clip((wears - .5) * 3 + .5, 0, 1)
    # Boots are shirt, shorts and socks at once: the fourth channel holds the trims.
    kit = np.concatenate([np.maximum(wears[:, :3], wears[:, 3:]), trim[:, None]], 1)
    return color, kit, around(full.fold)[:, None]


def dressed(full, light):
    """The skeleton, and the vertices as footballer_photo.gdshader wants them. COLOR: r region, g back of the shirt,
    b ambient shade, a how far ahead of the middle. UV2: the kit laid flat, sleeves beside it."""
    man, v = full.man, light.vertex
    near = cKDTree(full.pos + full.nrm * .012).query(light.pos + light.nrm * .012)[1]
    wears, pos, nrm, arm = full.wears[near][v], light.pos[v], light.nrm[v], light.arm[v]
    region = np.zeros(len(v), int)
    name = outfit.REGIONS.index
    shirt = wears[:, 0] > .5
    region[shirt] = np.where(nrm[shirt, 2] >= 0, name("shirt_front"), name("shirt_back"))
    region[shirt & arm] = name("sleeves")
    for k, part in ((1, "shorts"), (2, "socks"), (3, "boots")):
        region[wears[:, k] > .5] = name(part)
    region[(wears.max(1) < .5) & arm & (pos[:, 1] < man["lift"] + .03)] = name("hands")
    side = np.sign(pos[:, 0])
    top = np.where((side > 0)[:, None], man["joints"]["LeftArm"], man["joints"]["RightArm"])
    sleeve = np.stack([.5 + side * (.215 + np.maximum(0, top[:, 1] + .03 - pos[:, 1]) * .95), .08 + .8 * (pos[:, 2] - top[:, 2])], 1)
    kit = np.where(arm[:, None], sleeve, np.stack([.5 + pos[:, 0], NECK_Y - pos[:, 1]], 1))

    class Solid:
        pos, faces = light.pos, light.tri.tolist()
    shade = outfit.Shade([Solid]).at(light.pos, light.nrm)[v]
    # A dark place (under the edge of a sock) ends softly, not along the triangles.
    if not man.get("rough_shade"):
        size = len(light.pos)
        links = np.concatenate([light.tri[:, [0, 1]], light.tri[:, [1, 2]], light.tri[:, [2, 0]]])
        net = coo_matrix((np.ones(2 * len(links)), (np.r_[links[:, 0], links[:, 1]], np.r_[links[:, 1], links[:, 0]])), (size, size)).tocsr()
        net = diags(1 / np.maximum(1, np.asarray(net.sum(1)).ravel())) @ net
        smooth = outfit.Shade([Solid]).at(light.pos, light.nrm)
        for _ in range(3):
            smooth = .4 * smooth + .6 * (net @ smooth)
        shade = np.where(light.pos[v][:, 1] < man["collar"] - .06, smooth[v], shade)
    shaped, joints = light.pos, man["joints"]
    if man.get("build", True):
        athlete = Athlete(man, light.pos, light.arm)
        shaped = athlete.shape(light.pos, light.arm)
        # On dark cloth the light alone does not show the muscles.
        shade = np.clip(shade * (.86 + MUSCLE_LIGHT * athlete.relief[v]), 0, 1)
        joints = {n: athlete.joint(n, at) for n, at in joints.items()}
    rig = Rig({**man, "joints": joints})
    weights = rig.weigh(shaped, normals(shaped, light.tri), light.tri, light.arm, light.pos)[v]
    # The normals turn as the surface did.
    turned = light.nrm + normals(shaped, light.tri) - normals(light.pos, light.tri)
    pos, nrm = shaped[v], unit(turned)[v]
    best = np.argsort(-weights, 1)[:, :4]
    share = np.take_along_axis(weights, best, 1)
    share /= share.sum(1)[:, None]
    best[share <= 0] = 0
    return rig, dict(pos=pos, nrm=nrm, uv=light.flat, uv2=kit, tan=np.concatenate([light.tangent, light.hand[:, None]], 1),
                col=np.stack([region / 15, (nrm[:, 2] < 0).astype(float), shade, .5 + 2 * pos[:, 2]], 1),
                joints=best, weights=share, idx=light.idx)


def main():
    path, number = sys.argv[1], int(sys.argv[2])
    out = os.path.join(sys.argv[3] if len(sys.argv) > 3 else BODIES, "man_%d" % number)
    man = MEN[number]
    full = Surface(path, man)
    full.find_arms()
    if man.get("own"):
        full.keep_clothes()
    else:
        full.undress()
    full.cut_hands_free()
    light = Light(full)
    bake(full, light, out)
    rig, body = dressed(full, light)
    glb_io.write_glb(out + ".glb", rig.bones(), {"body": body})
    say("man_%d" % number, "tone of his skin (body.json photo_men):", [round(float(x), 3) for x in full.tone])


main()
