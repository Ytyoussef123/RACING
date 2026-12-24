"""Draws assets/art/players/bodies/cloth.png: the folds of a loose football kit, as a repeating image.
Red and green: slope of the cloth to the right and down (0.5 is flat), blue: height (0 in a fold,
1 on a ridge). Read by assets/shaders/footballer.gdshader. Original, made from noise.

    python3 -I tools/players/cloth_map.py   (from street-football/, needs numpy and Pillow)"""
import os

import numpy as np
from PIL import Image

SIZE = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/art/players/bodies/cloth.png")
rng = np.random.default_rng(12)


def noise(length, width, degrees=0.0):
    """Repeating noise whose streaks are this long and wide (share of the image), turned by `degrees`."""
    f = np.fft.fftfreq(SIZE, 1 / SIZE)
    x, y = np.meshgrid(f, f)
    a = np.radians(degrees)
    along, across = x * np.sin(a) + y * np.cos(a), x * np.cos(a) - y * np.sin(a)
    keep = np.exp(-((along * length) ** 2 + (across * width) ** 2) * 4)
    keep[0, 0] = 0
    n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((SIZE, SIZE))) * keep).real
    return n / n.std()


def ridges(length, width, degrees):
    """Rounded ridges with narrow valleys, here and there."""
    n = np.abs(noise(length, width, degrees))
    here = np.clip(noise(.35, .3) * .5 + .5, 0, 1)
    return np.sqrt(n * n + .02) * here


def main():
    height = 1.0 * ridges(.5, .13, 8) + .8 * ridges(.36, .10, 38) + .8 * ridges(.36, .10, -34) + .35 * ridges(.2, .06, 70)
    f = np.fft.fftfreq(SIZE, 1 / SIZE)
    x, y = np.meshgrid(f, f)
    height = np.fft.ifft2(np.fft.fft2(height) * np.exp(-(x**2 + y**2) / (2 * 26.0**2))).real
    low, high = np.percentile(height, [1, 99])
    height = np.clip((height - low) / (high - low), 0, 1)
    right = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
    down = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2
    most = np.percentile(np.abs(np.stack([right, down])), 99.7)
    image = np.stack([.5 + .5 * np.clip(right / most, -1, 1), .5 + .5 * np.clip(down / most, -1, 1), height], 2)
    Image.fromarray((image * 255 + .5).astype(np.uint8)).save(OUT)
    print("cloth.png, steepest slope %.1f heights per image" % (most * SIZE))


if __name__ == "__main__":
    main()
