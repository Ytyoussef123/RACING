"""Films a movement of cases.json in the light of a real court, before and after the changes of an edits file, side by side.

    python3 tools/movement_editor/film.py <movement> <edits.json> <out.mp4> [man=man_2] [views=right,front] [around=66] [before=<edits.json>]

around: the picture of the page (its time x 60) in the middle of the film; without it, the whole movement. before: the
corrections of the left side (none: the game without any). Twice at normal speed, then 4 times slower. Godot, xvfb-run, ffmpeg, Pillow."""
import glob
import json
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "../..")
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def shoot(case, man, view, first, last, edits, out):
    film = case["film"]
    seconds = ["from=%.4f" % (first / 60 - 0.001), "to=%.4f" % (last / 60 + 0.001)]
    more = {"move": ["views=" + view, "alone=1", "from=%d" % first, "to=%d" % last], "kick": ["view=" + view] + seconds}.get(film, ["views=" + view] + seconds)
    subprocess.run(["xvfb-run", "-a", "-s", "-screen 0 480x560x24", "godot", "--path", GAME, "--rendering-driver", "opengl3", "--resolution", "480x560",
                    "res://tests/%s_film.tscn" % film, "--", "out=" + out, "every=2", "man=" + man, "edits=" + os.path.abspath(edits)] + case["args"] + more,
                   capture_output=True, timeout=170, check=True)
    return sorted(glob.glob(out + "/*.jpg"))


def font(size):
    return ImageFont.truetype(FONT, size) if os.path.exists(FONT) else ImageFont.load_default(size)


def main(movement, edits, out, options):
    case = next(c for c in json.load(open(os.path.join(HERE, "cases.json"))) if c["id"] == movement)
    man = options.get("man", case["man"])
    first, last = case["from"], case["to"]
    if "around" in options:
        middle = first + int(options["around"])
        first, last = max(first, middle - 40), min(last, middle + 45)
    with tempfile.TemporaryDirectory() as tmp:
        none = os.path.join(tmp, "none.json")
        json.dump({"on": 0}, open(none, "w"))
        views = options.get("views", "right,front").split(",")
        jobs = [(v, side, e) for v in views for side, e in (("a", options.get("before", none)), ("b", edits))]
        with ThreadPoolExecutor(4) as pool:
            shots = list(pool.map(lambda j: shoot(case, man, j[0], first, last, j[2], os.path.join(tmp, j[0] + j[1])), jobs))
        count = 0
        os.makedirs(os.path.join(tmp, "film"))

        def put(picture, times):
            nonlocal count
            name = os.path.join(tmp, "film", "%05d.jpg")
            picture.save(name % count, quality=93)
            for k in range(1, times):
                os.link(name % count, name % (count + k))
            count += times

        for v, view in enumerate(views):
            before, after = shots[v * 2], shots[v * 2 + 1]
            if not before or len(before) != len(after):
                raise SystemExit("the two films do not have the same pictures (%d, %d)" % (len(before), len(after)))
            frames = []
            for a, b in zip(before, after):
                a, b = Image.open(a), Image.open(b)
                w, h = a.size
                both = Image.new("RGB", (2 * w + 8, h + 56), (10, 18, 48))
                both.paste(a, (0, 56))
                both.paste(b, (w + 8, 56))
                d = ImageDraw.Draw(both)
                d.text((14, 28), "BEFORE", font=font(24), fill=(255, 170, 90), anchor="lm")
                d.text((w + 22, 28), "AFTER", font=font(24), fill=(255, 214, 26), anchor="lm")
                frames.append(both)
            for _ in range(2):
                for f in frames:
                    put(f, 2)
            for f in frames:
                ImageDraw.Draw(f).text((f.width - 14, 28), "4x slower", font=font(20), fill=(200, 215, 255), anchor="rm")
                put(f, 8)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "60", "-i", os.path.join(tmp, "film", "%05d.jpg"), "-c:v", "libx264", "-crf", "25",
                        "-preset", "fast", "-pix_fmt", "yuv420p", "-movflags", "+faststart", out], check=True)
        print("%s: %.1f s, %d kB" % (out, count / 60, os.path.getsize(out) // 1024))


if __name__ == "__main__":
    main(*sys.argv[1:4], dict(a.split("=", 1) for a in sys.argv[4:]))
