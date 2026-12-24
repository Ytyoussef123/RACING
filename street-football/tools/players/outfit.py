"""Dresses a body: cuts it into skin and eyes, and makes the shirt, shorts, socks, boots and hair.
Every vertex gets its region (read by assets/shaders/footballer.gdshader), a trim mask and a baked
ambient shade. All in game axes: Y up, facing +Z, meters."""
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

REGIONS = ["skin", "hands", "eyes", "shirt_front", "shirt_back", "sleeves", "shorts", "socks", "boots", "hair"]
TRIANGLES = dict(skin=5200, eyes=280, shirt=1900, shorts=1000, socks=700, hair_short=900, hair_afro=900,
                 hair_long=1100, hair_mohawk=500)
SHADE_RAYS, SHADE_REACH = 40, .22


def smooth_step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Human:
    def __init__(self, pos, faces, face_uv, groups, joint, bone_names, weights):
        self.pos, self.faces, self.face_uv, self.groups = pos, faces, face_uv, groups
        self.joint, self.bones, self.weights = joint, bone_names, weights
        self.eyes = [pos[groups["helper-%s-eye" % s] > .5].mean(0) for s in "lr"]
        self.eye_radius = float(np.ptp(pos[groups["helper-l-eye"] > .5][:, 0]) / 2)
        best = np.array(bone_names)[weights.argmax(1)]
        self.arm = np.array([("Arm" in b or "Hand" in b) for b in best])
        self.foot = np.array([("Foot" in b or "Toe" in b) for b in best])
        self.hand = np.array(["Hand" in b for b in best])

    def hairline(self, p):
        """Height of the hairline around the head: above the forehead, over the ears, low on the nape."""
        eye = self.eyes[0]
        back = smooth_step(.035, .135, eye[2] - p[..., 2])
        side = smooth_step(.035, .065, np.abs(p[..., 0])) * (1 - back)
        return eye[1] + .062 - .10 * back - .018 * side


class Part:
    """A piece of mesh: vertices, faces (vertex indices), uv per face corner, weights per vertex."""

    def __init__(self, human, face_ids):
        used = sorted({v for f in face_ids for v in human.faces[f]})
        at = {v: i for i, v in enumerate(used)}
        self.source = np.array(used)
        self.pos = human.pos[used].copy()
        self.weights = human.weights[used].copy()
        self.faces = [[at[v] for v in human.faces[f]] for f in face_ids]
        self.uv = [list(human.face_uv[f]) for f in face_ids]

    def normals(self):
        n = np.zeros_like(self.pos)
        for f in self.faces:
            p = self.pos[f]
            n[f] += np.cross(p[1] - p[0], p[-1] - p[0]) if len(f) == 3 else np.cross(p[2] - p[0], p[3] - p[1])
        return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)

    def border_edges(self):
        seen = {}
        for f in self.faces:
            for a, b in zip(f, f[1:] + f[:1]):
                seen[(min(a, b), max(a, b))] = None if (min(a, b), max(a, b)) in seen else (a, b)
        return [e for e in seen.values() if e]

    def border(self):
        mask = np.zeros(len(self.pos), bool)
        for a, b in self.border_edges():
            mask[[a, b]] = True
        return mask

    def smooth(self, rounds):
        pairs = np.array([(a, b) for f in self.faces for a, b in zip(f, f[1:] + f[:1])])
        pairs = np.concatenate([pairs, pairs[:, ::-1]])
        count = np.bincount(pairs[:, 0], minlength=len(self.pos))[:, None]
        still = self.border()
        for _ in range(rounds):
            total = np.zeros_like(self.pos)
            np.add.at(total, pairs[:, 0], self.pos[pairs[:, 1]])
            self.pos = np.where(still[:, None], self.pos, .5 * self.pos + .5 * total / np.maximum(count, 1))

    def reduce(self, triangles):
        """Fewer triangles, keeping uvs and weights (Blender's collapse)."""
        me = bpy.data.meshes.new("part")
        me.from_pydata(self.pos.tolist(), [], self.faces)
        layer = me.uv_layers.new(name="uv")
        layer.data.foreach_set("uv", np.array([c for f in self.uv for c in f], "f4").ravel())
        ob = bpy.data.objects.new("part", me)
        bpy.context.collection.objects.link(ob)
        for b in range(self.weights.shape[1]):
            g = ob.vertex_groups.new(name=str(b))
            for v in np.nonzero(self.weights[:, b] > .001)[0]:
                g.add([int(v)], float(self.weights[v, b]), "REPLACE")
        now = sum(len(f) - 2 for f in self.faces)
        mod = ob.modifiers.new("less", "DECIMATE")
        mod.ratio, mod.use_collapse_triangulate = min(1.0, triangles / now), True
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier="less")
        me = ob.data
        self.pos = np.array([tuple(v.co) for v in me.vertices])
        self.weights = np.zeros((len(self.pos), self.weights.shape[1]))
        for v in me.vertices:
            for g in v.groups:
                self.weights[v.index, int(ob.vertex_groups[g.group].name)] = g.weight
        self.faces, self.uv = [], []
        me.calc_loop_triangles()
        for t in me.loop_triangles:
            self.faces.append(list(t.vertices))
            self.uv.append([tuple(me.uv_layers[0].data[li].uv) for li in t.loops])
        bpy.data.objects.remove(ob)


def dress(h):
    j, pos = h.joint, h.pos
    ankle, knee, hip, neck = j["LeftFoot"][1], j["LeftLeg"][1], j["Hips"][1], j["Neck"][1]
    shoulder, elbow = j["LeftArm"][0], j["LeftForeArm"][0]
    body, tights = h.groups["body"] > .5, h.groups["helper-tights"] > .5
    eye = (h.groups["helper-l-eye"] > .5) | (h.groups["helper-r-eye"] > .5)
    pick = {k: [] for k in ("skin", "eyes", "shirt", "shorts", "socks", "scalp")}
    for i, f in enumerate(h.faces):
        c = pos[f].mean(0)
        arm = h.arm[f].sum() >= 2
        along = (abs(c[0]) - shoulder) / (elbow - shoulder)
        if tights[f].all():
            if (along < .74) if arm else (hip - .09 < c[1] < neck + .03):
                pick["shirt"].append(i)
            if not arm and knee + .09 < c[1] < hip + .06:
                pick["shorts"].append(i)
        elif eye[f].all():
            pick["eyes"].append(i)
        elif body[f].all():
            if not arm and c[1] < knee - .05:
                if c[1] > ankle - .03 and not (h.foot[f].all() and c[1] < ankle):
                    pick["socks"].append(i)
            elif not ((along < .6) if arm else (knee + .15 < c[1] < neck - .035)):
                pick["skin"].append(i)
                if c[1] > h.hairline(c) + .006 and h.groups["ears"][f].max() < .3:
                    pick["scalp"].append(i)

    parts = {k: Part(h, pick[k]) for k in ("skin", "eyes", "socks")}
    shirt = parts["shirt"] = Part(h, pick["shirt"])
    level(shirt, lambda p: p[:, 1] < hip, 1, hip - .085)
    level(shirt, lambda p: (np.abs(p[:, 0]) > shoulder + .05) & (p[:, 1] > hip + .1), 0, shoulder + .74 * (elbow - shoulder))
    shirt.smooth(5)
    y = shirt.pos[:, 1]
    loose = .011 + .017 * np.clip((neck - .2 - y) / .35, 0, 1)
    sleeve = np.clip((np.abs(shirt.pos[:, 0]) - shoulder) / (elbow - shoulder), 0, 1)
    near_shoulder = np.exp(-((np.abs(shirt.pos[:, 0]) - shoulder) / .07) ** 2) * (y > neck - .2)
    loose = np.where(y > neck - .02, .006, loose * (1 - .65 * near_shoulder) + .007 * sleeve)
    shirt.pos += shirt.normals() * loose[:, None]
    shorts = parts["shorts"] = Part(h, pick["shorts"])
    level(shorts, lambda p: p[:, 1] < hip - .1, 1, knee + .10)
    shorts.smooth(6)
    y = shorts.pos[:, 1]
    flare = .006 + .012 * np.clip((hip - y) / .12, 0, 1) + .034 * np.clip((hip - .05 - y) / (hip - knee - .12), 0, 1)
    shorts.pos += shorts.normals() * flare[:, None]
    parts["socks"].pos += parts["socks"].normals() * .005
    for style in ("short", "afro", "long", "mohawk"):
        parts["hair_" + style] = hair(h, pick["scalp"], style)
    for name, part in parts.items():
        if name in TRIANGLES:
            part.reduce(TRIANGLES[name])
    parts["boots"] = boots(h, ankle)

    solid = [parts[k] for k in ("skin", "shirt", "shorts", "socks", "boots")]
    shade = Shade(solid)
    corners = {k: finish(h, k, p, shade, neck, shoulder) for k, p in parts.items()}
    out = {"body": join([corners[k] for k in ("skin", "eyes", "shirt", "shorts", "socks", "boots")])}
    for style in ("short", "afro", "long", "mohawk"):
        out["hair_" + style] = join([corners["hair_" + style]])
    return out


def level(part, where, axis, value):
    """Straightens a hem: its border vertices all go to the same height (or arm length)."""
    hem = part.border() & where(part.pos)
    part.pos[hem, axis] = value if axis == 1 else np.sign(part.pos[hem, axis]) * value


def hair(h, scalp, style):
    eye, top = h.eyes[0], h.joint["HeadTop_End"][1]
    keep = scalp
    if style == "mohawk":
        keep = [f for f in scalp if abs(h.pos[h.faces[f]].mean(0)[0]) < .026]
    part = Part(h, keep)
    part.smooth(2)
    n, p, edge = part.normals(), part.pos, part.border()
    up = np.clip((p[:, 1] - eye[1] - .03) / (top - eye[1] - .04), 0, 1)
    lumps = np.sin(p[:, 0] * 210 + 9 * np.sin(p[:, 2] * 60)) * np.sin(p[:, 2] * 170 + p[:, 1] * 90)
    if style == "short":
        out = .004 + .014 * up + .0035 * lumps * up
    elif style == "afro":
        out = .034 + .022 * up + .004 * lumps
    elif style == "long":
        out = .010 + .012 * up + .002 * lumps
    else:
        out = .040 + .012 * up + .006 * lumps
    part.pos = p + n * np.where(edge, .012 if style == "afro" else -.001, out)[:, None]
    if style == "long":
        for step in range(3):
            lower_back(part, eye, first=step == 0)
    return part


def lower_back(part, eye, first):
    """Long hair: the back edge goes on down to the shoulders, one ring at a time."""
    limit = eye[2] - .075
    edges = [e for e in part.border_edges() if all(part.pos[v][2] < limit and (first or v in part.ring) for v in e)]
    new = {}
    for v in {v for e in edges for v in e}:
        new[v] = len(part.pos) + len(new)
    order = list(new)
    drop = part.pos[order] + np.array([0, -.042, -.013 if first else -.002])
    part.pos = np.concatenate([part.pos, drop])
    part.weights = np.concatenate([part.weights, part.weights[order]])
    for a, b in edges:
        part.faces.append([b, a, new[a], new[b]])
        part.uv.append([(0, 0)] * 4)
    part.ring = set(new.values())


def boots(h, ankle):
    """A closed boot around each foot: hulls of slices from heel to toe, with a flat sole."""
    from scipy.spatial import ConvexHull
    around, slices = 16, 15
    pos, weights, faces = [], [], []
    for side in (1, -1):
        mask = h.foot & (h.groups["body"] > .5) & (h.pos[:, 0] * side > 0) & (h.pos[:, 1] < ankle + .012)
        foot, fw = h.pos[mask], h.weights[mask]
        z0, z1 = foot[:, 2].min(), foot[:, 2].max()
        first = len(pos)
        for s in range(slices):
            t = s / (slices - 1)
            z = z0 + (z1 - z0) * (.5 - .5 * np.cos(np.pi * (.06 + .88 * t)))
            near = foot[np.abs(foot[:, 2] - z) < .016][:, :2]
            ring = near[ConvexHull(near).vertices]
            mid = (ring.min(0) + ring.max(0)) / 2
            grow = 1.0 if 0 < s < slices - 1 else .72
            for k in range(around):
                a = 2 * np.pi * k / around
                d = np.array([np.cos(a), np.sin(a)])
                reach = min(hit(mid, d, ring[i], ring[(i + 1) % len(ring)]) for i in range(len(ring)))
                x, y = mid + d * (reach * grow + .005)
                pos.append([x, max(0.0, y if y > .012 else 0.0), z + (.007 * (2 * t - 1))])
                w = fw[np.argsort(((foot - pos[-1]) ** 2).sum(1))[:4]].mean(0)
                weights.append(w)
        for s in range(slices - 1):
            for k in range(around):
                a, b = first + s * around + k, first + s * around + (k + 1) % around
                faces.append([a, b, b + around, a + around])
        for s, flip in ((0, True), (slices - 1, False)):
            ring = [first + s * around + k for k in range(around)]
            faces.append(ring[::-1] if flip else ring)
    part = Part.__new__(Part)
    part.pos, part.weights = np.array(pos), np.array(weights)
    part.faces, part.uv = [], []
    for f in faces:
        for i in range(1, len(f) - 1):
            part.faces.append([f[0], f[i], f[i + 1]])
            part.uv.append([(0, 0)] * 3)
    return part


def hit(origin, d, a, b):
    """Distance from origin along d to segment ab (large when missed)."""
    e = b - a
    den = d[0] * e[1] - d[1] * e[0]
    if abs(den) < 1e-12:
        return 9.0
    q = a - origin
    t, u = (q[0] * e[1] - q[1] * e[0]) / den, (q[0] * d[1] - q[1] * d[0]) / den
    return t if t > 0 and -1e-6 <= u <= 1 + 1e-6 else 9.0


class Shade:
    """How open the sky is around a point (1 open, 0 closed), from rays against the dressed body."""

    def __init__(self, parts):
        verts, faces = [], []
        for p in parts:
            faces += [[v + len(verts) for v in f] for f in p.faces]
            verts += p.pos.tolist()
        self.tree = BVHTree.FromPolygons(verts, faces)
        i = np.arange(SHADE_RAYS) + .5
        up, a = 1 - i / SHADE_RAYS, np.pi * (1 + 5 ** .5) * i
        r = np.sqrt(1 - up * up)
        self.rays = np.stack([r * np.cos(a), up, r * np.sin(a)], 1)

    def at(self, pos, nrm):
        out = np.ones(len(pos))
        for i, (p, n) in enumerate(zip(pos, nrm)):
            t = np.cross(n, [0, 0, 1] if abs(n[2]) < .9 else [1, 0, 0])
            t /= np.linalg.norm(t)
            b = np.cross(n, t)
            dirs = self.rays[:, :1] * t + self.rays[:, 1:2] * n + self.rays[:, 2:] * b
            start = Vector(p + n * .004)
            closed = 0.0
            for d in dirs:
                far = self.tree.ray_cast(start, Vector(d), SHADE_REACH)[3]
                if far is not None:
                    closed += 1 - far / SHADE_REACH
            out[i] = 1 - closed / SHADE_RAYS
        return out


def finish(h, name, part, shade, neck, shoulder):
    """Per-corner vertices: region, uv, trim, shade, depth, four strongest bones."""
    nrm = part.normals()
    light = shade.at(part.pos, nrm)
    edge = part.border().astype(float)
    if name == "boots":
        edge = (part.pos[:, 1] < .012).astype(float)
    elif name in ("skin", "eyes") or name.startswith("hair"):
        edge[:] = 0
    hand = np.array(["Hand" in h.bones[b] for b in part.weights.argmax(1)])
    corner, index = {}, []
    rows = []
    for f, uvs in zip(part.faces, part.uv):
        c = part.pos[f].mean(0)
        flat = np.cross(part.pos[f[1]] - part.pos[f[0]], part.pos[f[2]] - part.pos[f[0]])
        region = name
        if name == "skin" and hand[f].all():
            region = "hands"
        elif name == "shirt":
            region = "sleeves" if abs(c[0]) > shoulder + .02 else ("shirt_front" if flat[2] >= 0 else "shirt_back")
        elif name.startswith("hair"):
            region = "hair"
        for v, base_uv in zip(f, uvs):
            p = part.pos[v]
            if name == "skin":
                uv = (base_uv[0], 1 - base_uv[1])
            elif name == "eyes":
                e = h.eyes[0] if p[0] > 0 else h.eyes[1]
                uv = tuple(.5 + (p[:2] - e[:2]) / h.eye_radius * .5)
            elif region == "shirt_back":
                uv = (.5 - p[0], neck - p[1])
            else:
                uv = (.5 + p[0], neck - p[1])
            key = (v, region, round(uv[0], 5), round(uv[1], 5))
            if key not in corner:
                corner[key] = len(rows)
                rows.append((v, uv, REGIONS.index(region)))
            index.append(corner[key])
    ids = np.array([r[0] for r in rows])
    w = part.weights[ids]
    top = np.argsort(-w, 1)[:, :4]
    tw = np.take_along_axis(w, top, 1)
    tw[tw.sum(1) < 1e-6, 0] = 1
    tw /= tw.sum(1, keepdims=True)
    top[tw == 0] = 0
    col = np.stack([np.array([r[2] for r in rows]) / 15.0, edge[ids], light[ids], .5 + 2 * part.pos[ids][:, 2]], 1)
    return dict(pos=part.pos[ids], nrm=nrm[ids], uv=np.array([r[1] for r in rows]), col=col, joints=top,
                weights=tw, idx=np.array(index).reshape(-1, 3))


def join(pieces):
    out = {k: np.concatenate([p[k] for p in pieces]) for k in ("pos", "nrm", "uv", "col", "joints", "weights")}
    start = np.cumsum([0] + [len(p["pos"]) for p in pieces[:-1]])
    out["idx"] = np.concatenate([p["idx"] + s for p, s in zip(pieces, start)])
    return out
