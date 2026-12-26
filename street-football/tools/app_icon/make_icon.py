"""Makes every size of the app icon from the user's picture (needs Pillow).

    python3 tools/app_icon/make_icon.py [folder for the Play Store picture]

picture.jpg: the user's picture (Nano Banana). man.webp, ball.webp: the player and the ball cut out of it.
Android shows only the middle 2/3 of an adaptive icon, so the picture is drawn 1.5 times wider than
what is seen: CANVAS is everything, SEEN is the icon.
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps

HERE = Path(__file__).parent
GAME = HERE.parent.parent
OUT = GAME / "assets/art/app_icon"
SEEN = 1024
EDGE = SEEN // 4
CANVAS = SEEN + 2 * EDGE
# Pixels of picture.jpg: the wall is its left part (the S) joined to its right part (the 5), behind the man.
WALL_SCALE = 0.93
WALL_TOP = 384
WALL_LEFT_X = 40
WALL_LEFT_WIDTH = 400
WALL_RIGHT_X = 1346
WALL_FADE = 60
# Pixels of the icon.
MAN_SCALE = 1.12
MAN_POS = (-125, 50)
BALL_CENTER = (430, 815)
BALL_RADIUS = 185
SHADOW = (2, 6, 20)


def wall() -> Image.Image:
    picture = Image.open(HERE / "picture.jpg").convert("RGB")
    side = round(SEEN / WALL_SCALE)
    right_x = WALL_RIGHT_X - WALL_LEFT_WIDTH
    image = picture.crop((right_x, WALL_TOP, right_x + side, WALL_TOP + side))
    left = picture.crop((WALL_LEFT_X, WALL_TOP, WALL_LEFT_X + WALL_LEFT_WIDTH + WALL_FADE, WALL_TOP + side))
    mask = Image.new("L", left.size, 255)
    draw = ImageDraw.Draw(mask)
    for x in range(WALL_FADE):
        draw.line((WALL_LEFT_WIDTH + x, 0, WALL_LEFT_WIDTH + x, side), fill=255 - x * 255 // WALL_FADE)
    image.paste(left, (0, 0), mask)
    image = image.resize((SEEN, SEEN), Image.LANCZOS)
    for effect, amount in ((ImageEnhance.Color, 1.35), (ImageEnhance.Contrast, 1.12), (ImageEnhance.Brightness, 1.12)):
        image = effect(image).enhance(amount)
    # Around what is seen, the wall goes on as in a mirror.
    big = Image.new("RGB", (SEEN * 3, SEEN * 3))
    for row in range(3):
        for column in range(3):
            tile = ImageOps.mirror(image) if column != 1 else image
            big.paste(ImageOps.flip(tile) if row != 1 else tile, (column * SEEN, row * SEEN))
    start = SEEN - EDGE
    return big.crop((start, start, start + CANVAS, start + CANVAS))


def cutout(name: str, scale: float, contrast: float, light: float) -> Image.Image:
    image = Image.open(HERE / name)
    alpha = image.getchannel("A").point(lambda v: 0 if v < 40 else min(255, int((v - 40) * 1.25)))
    image.putalpha(alpha)
    image = image.crop(alpha.getbbox())
    image = image.resize((round(image.width * scale), round(image.height * scale)), Image.LANCZOS)
    alpha = image.getchannel("A")
    color = ImageEnhance.Brightness(ImageEnhance.Contrast(image.convert("RGB")).enhance(contrast)).enhance(light)
    color.putalpha(alpha)
    return color


def put(under: Image.Image, image: Image.Image, x: int, y: int, blur: int, strength: float) -> Image.Image:
    x, y = x + EDGE, y + EDGE
    alpha = Image.new("L", under.size)
    alpha.paste(image.getchannel("A"), (x, y))
    small = alpha.resize((CANVAS // 4, CANVAS // 4)).filter(ImageFilter.GaussianBlur(blur / 4))
    shadow = small.resize(under.size, Image.BILINEAR).point(lambda v: int(v * strength))
    under = Image.composite(Image.new("RGB", under.size, SHADOW), under, shadow)
    under.paste(image.convert("RGB"), (x, y), image.getchannel("A"))
    return under


def monochrome(size: int) -> Image.Image:
    """The one-color icon of Android 13 "themed icons": a 5 that holds a ball."""
    n = size * 4
    image = Image.new("L", (n, n))
    draw = ImageDraw.Draw(image)
    unit = n * 0.5 / 660
    middle = n / 2

    def at(x: float, y: float) -> tuple[float, float]:
        return middle + (x - 0.12 * y) * unit, middle + y * unit

    def band(radius: float) -> list:
        return [at(radius * math.cos(math.radians(a)), 92 + radius * math.sin(math.radians(a))) for a in range(-142, 149, 2)]

    draw.polygon(band(256) + band(168)[::-1], fill=255)
    draw.polygon([at(205, -306), at(205, -218), at(-123, -218), at(-123, -15), at(-211, 20), at(-211, -306)], fill=255)
    cx, cy = at(0, 92)
    ball = 128 * unit
    draw.ellipse((cx - ball, cy - ball, cx + ball, cy + ball), fill=255)
    spots = [(0.0, 0.0, 0.36, -90)] + [(0.92 * math.cos(math.radians(a)), 0.92 * math.sin(math.radians(a)), 0.30, a + 180) for a in range(-90, 270, 72)]
    for x, y, r, turn in spots:
        draw.regular_polygon((cx + x * ball, cy + y * ball, r * ball), 5, rotation=-(turn + 90), fill=0)
    alpha = image.resize((size, size), Image.LANCZOS)
    result = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    result.putalpha(alpha)
    return result


def rounded(image: Image.Image, size: int) -> Image.Image:
    mask = Image.new("L", (size * 4, size * 4))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * 4 - 1, size * 4 - 1), size * 4 * 0.23, fill=255)
    result = image.resize((size, size), Image.LANCZOS).convert("RGBA")
    result.putalpha(mask.resize((size, size), Image.LANCZOS))
    return result


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    back = wall()
    full = put(back, cutout("man.webp", MAN_SCALE, 1.08, 1.18), *MAN_POS, 30, 0.75)
    ball = cutout("ball.webp", 1.0, 1.0, 1.2)
    ball = ball.resize((2 * BALL_RADIUS, round(2 * BALL_RADIUS * ball.height / ball.width)), Image.LANCZOS)
    full = put(full, ball, BALL_CENTER[0] - BALL_RADIUS, BALL_CENTER[1] - BALL_RADIUS, 26, 0.8)
    seen = full.crop((EDGE, EDGE, EDGE + SEEN, EDGE + SEEN))
    # The whole picture is in the front layer: the loading screen of Android 12 and later shows only that one.
    full.resize((432, 432), Image.LANCZOS).save(OUT / "adaptive_front.png")
    back.resize((432, 432), Image.LANCZOS).filter(ImageFilter.GaussianBlur(6)).save(OUT / "adaptive_back.png")
    monochrome(432).save(OUT / "adaptive_one_color.png")
    rounded(seen, 192).save(OUT / "launcher.png")
    rounded(seen, 512).save(GAME / "icon.png")
    # Loading screen of the game: the icon in the middle of a see-through 16:9 picture.
    splash = Image.new("RGBA", (1920, 1080), (0, 0, 0, 0))
    splash.paste(rounded(seen, 480), (720, 300))
    splash.save(GAME / "assets/art/ui/boot_logo.png")
    if len(sys.argv) > 1:
        seen.resize((512, 512), Image.LANCZOS).save(Path(sys.argv[1]) / "play-store-icon-512.png")
        seen.save(Path(sys.argv[1]) / "app-icon-1024.png")


main()
