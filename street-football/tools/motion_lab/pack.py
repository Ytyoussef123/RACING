"""Packs the files of the motion lab page (index.html) from the recordings of tests/motion_lab.tscn.

    python3 tools/motion_lab/pack.py <out folder> before=<lab.json> [after=<lab.json>] [wing=<lab.json>] [old=<bodies folder>]   (numpy, Pillow)

Writes moves.json (bones, looks, frames as base64 int16), bodies.json (the human bodies that are
used) and the skin and cloth textures as small JPEG data. old=: the bodies and maps of the version
before, shown on the "before" side. Only the finished poses of the players go in
the page, never the source movement files."""
import base64
import io
import json
import os
import shutil
import struct
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "../../assets/art/players/bodies")


def b64(array):
    return base64.b64encode(array.tobytes()).decode()


def read_glb(path):
    raw = open(path, "rb").read()
    size = struct.unpack("<I", raw[12:16])[0]
    return json.loads(raw[20:20 + size]), raw[28 + size:]


def body(path, hairs):
    doc, blob = read_glb(path)

    def get(i):
        acc = doc["accessors"][i]
        view = doc["bufferViews"][acc["bufferView"]]
        kind = {5126: "<f4", 5121: "u1", 5123: "<u2"}[acc["componentType"]]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[acc["type"]]
        data = np.frombuffer(blob, kind, acc["count"] * wide, view.get("byteOffset", 0) + acc.get("byteOffset", 0))
        return data.reshape(-1, wide)

    nodes = doc["nodes"]
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    joints = doc["skins"][0]["joints"]
    bones = [{"n": nodes[j]["name"].split("_", 1)[1], "p": joints.index(parent[j]) if parent.get(j) in joints else -1,
              "t": [round(v, 5) for v in nodes[j].get("translation", [0, 0, 0])]} for j in joints]
    out = {"bones": bones, "inverse": [round(float(v), 6) for v in get(doc["skins"][0]["inverseBindMatrices"]).reshape(-1)], "meshes": {}}
    for mesh in doc["meshes"]:
        if mesh["name"] != "body" and mesh["name"] not in hairs:
            continue
        part = mesh["primitives"][0]
        a = {k: get(v) for k, v in part["attributes"].items()}
        weights = np.round(a["WEIGHTS_0"] * 255)
        weights[:, 0] += 255 - weights.sum(1)
        out["meshes"][mesh["name"]] = {
            "pos": b64(np.round(a["POSITION"] * 16000).astype("<i2")),
            "nrm": b64(np.round(a["NORMAL"] * 32000).astype("<i2")),
            "uv": b64(np.round(np.clip(a["TEXCOORD_0"], 0, 1) * 65535).astype("<u2")),
            "col": b64(a["COLOR_0"].astype("u1")), "joints": b64(a["JOINTS_0"].astype("u1")),
            **({"kit": b64(a["TEXCOORD_1"].astype("<f4"))} if "TEXCOORD_1" in a else {}),
            "weights": b64(weights.astype("u1")), "idx": b64(get(part["indices"]).astype("<u2"))}
    return out


def moves(path):
    lab = json.load(open(path))
    for case in lab["cases"].values():
        case["ball"] = b64(np.round(np.array(case["ball"]) * 1000).astype("<i2"))
        for one in case["cast"].values():
            one["frames"] = len(one["at"])
            row = np.concatenate([np.array(one.pop("at")) * 1000, np.array(one.pop("turn")) * 32000,
                                  np.array(one.pop("hips")) * 10000, np.array(one.pop("bones")) * 32000], 1)
            one["data"] = b64(np.round(row).astype("<i2"))
    return lab


def man_pictures(name):
    """The pictures of a photographed man (tools/players/photo_player.py); his kit and its trims without alpha."""
    own = not os.path.exists(os.path.join(ART, name + "_kit.png"))
    size = (2048, 2048) if own else (1024, 1024)
    out = {name + "_photo": picture(name + "_photo.png", size), name + "_relief": picture(name + "_relief.png", (1024, 1024))}
    if not own:
        # Apart before they shrink: Pillow would blacken the kit where there is no trim.
        kit = [c.resize(size, Image.BOX) for c in Image.open(os.path.join(ART, name + "_kit.png")).split()]
        for part, im in (("_kit", Image.merge("RGB", kit[:3])), ("_trim", kit[3])):
            data = io.BytesIO()
            im.save(data, "PNG")
            out[name + part] = "data:image/png;base64," + base64.b64encode(data.getvalue()).decode()
    return out


def picture(name, size, art=ART):
    im = Image.open(os.path.join(art, name)).convert("RGB").resize(size, Image.LANCZOS)
    out = io.BytesIO()
    im.save(out, "JPEG", quality=88)
    return "data:image/jpeg;base64," + base64.b64encode(out.getvalue()).decode()


def bodies(looks, art):
    out = {}
    for name in sorted({l["body"] for l in looks.values()}):
        hairs = {"hair_" + l["hair_style"] for l in looks.values() if l["body"] == name}
        out[name] = body(os.path.join(art, name + ".glb"), hairs)
    return out


def main(out, sources):
    os.makedirs(out, exist_ok=True)
    old = sources.pop("old", None)
    wing = moves(sources.pop("wing")) if "wing" in sources else None
    data = {k: moves(p) for k, p in sources.items()}
    first = data["before"]
    looks = first["looks"]
    old_looks = {k: dict(v) for k, v in looks.items()}
    for other in data.values():
        looks.update(other["looks"])
    # Only the situations that changed are shown twice.
    after = {k: c for k, c in data.get("after", {}).get("cases", {}).items() if c["cast"] != first["cases"][k]["cast"]}
    print("changed:", ", ".join(after))
    page = {"fps": first["fps"], "bones": first["bones"], "looks": looks, "before": first["cases"],
            "after": after, "old": {"looks": old_looks}}
    json.dump(page, open(os.path.join(out, "moves.json"), "w"), separators=(",", ":"))
    if wing:
        json.dump({"fps": wing["fps"], "bones": wing["bones"], "looks": wing["looks"], "before": wing["cases"], "after": {}},
                  open(os.path.join(out, "moves_wing.json"), "w"), separators=(",", ":"))
        looks = {**looks, **{"wing " + k: l for k, l in wing["looks"].items()}}
    now = {"skin_light": (512, 512), "skin_dark": (512, 512), "head_marks": (768, 1408), "eye": (256, 256), "hair": (256, 256), "cloth": (512, 512), "digits": (1280, 192)}
    pack = {"bodies": bodies(looks, ART), "textures": {k: picture(k + ".png", v) for k, v in now.items()}}
    for name in pack["bodies"]:
        if name.startswith("man_"):
            pack["textures"].update(man_pictures(name))
            continue
        head = "head_" + name[-1]
        pack["textures"][head] = picture(head + ".png", (768, 1408))
    if old:
        sizes = {"skin_detail": (1024, 1024), "skin_hair": (512, 512)}
        pack["old"] = {"bodies": bodies(old_looks, old), "textures": {k: picture(k + ".png", v, old) for k, v in sizes.items()}}
    json.dump(pack, open(os.path.join(out, "bodies.json"), "w"), separators=(",", ":"))
    shutil.copy(os.path.join(HERE, "index.html"), out)
    for f in sorted(os.listdir(out)):
        print("%s: %d kB" % (f, os.path.getsize(os.path.join(out, f)) // 1024))


if __name__ == "__main__":
    main(sys.argv[1], dict(a.split("=", 1) for a in sys.argv[2:]))
