"""Records the match commentary: data/commentary/<language>.json -> assets/audio/commentary/<language>/*.ogg

The voice is computer-made: Kokoro-82M (Apache 2.0, github.com/hexgrad/kokoro), a blend of two of its
voices, so it is nobody's voice. Kokoro speaks calmly; the pitch is then raised and widened with WORLD
(pyworld, MIT) to make the voice lively, excited or shouting.

  pip install kokoro-onnx soundfile scipy pyworld "setuptools<80"
  get kokoro-v1.0.onnx and voices-v1.0.bin from github.com/thewh1teagle/kokoro-onnx (release
  model-files-v1.0) into a folder outside the repository, then from street-football/:
  python3 tools/commentary/record.py <folder> [language] [only=goal,save]
Needs ffmpeg with libvorbis. Files: <group>_<number>, name_<player> and name_<player>_loud, crew_<crew>,
score_<leader>_<other> ("two one, to") and score_<n>_<n> ("one all").
"""
import json
import os
import subprocess
import sys

import numpy as np
import pyworld
from kokoro_onnx import Kokoro
from scipy.signal import butter, sosfilt

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
RATE = 24000
FRAME = 0.005
VOICES = {"en": ("en-gb", {"bm_george": 0.5, "am_fenrir": 0.5})}
# speed of the voice; pitch: how much higher; melody: how much wider the ups and downs;
# hold: how many times longer the loudest vowel is held; loud: RMS of the spoken parts.
STYLES = {
    "calm": {"speed": 1.08, "pitch": 1.0, "melody": 1.0, "hold": 1.0, "loud": 0.13},
    "lively": {"speed": 1.14, "pitch": 1.12, "melody": 1.2, "hold": 1.0, "loud": 0.145},
    "excited": {"speed": 1.16, "pitch": 1.32, "melody": 1.3, "hold": 1.15, "loud": 0.16},
    "shout": {"speed": 0.95, "pitch": 1.5, "melody": 1.25, "hold": 6.0, "loud": 0.19},
}
PEAK = 0.89


def hold_vowel(f0, sp, ap, times):
    """Repeats the frames around the loudest voiced moment: "Goal!" -> "Goooal!"."""
    if times <= 1.0:
        return f0, sp, ap
    power = np.sqrt(sp.sum(axis=1)) * (f0 > 0)
    peak = int(np.argmax(np.convolve(power, np.ones(9) / 9, "same")))
    a = b = peak
    while a > 0 and f0[a - 1] > 0 and power[a - 1] > power[peak] * 0.6:
        a -= 1
    while b < len(f0) - 1 and f0[b + 1] > 0 and power[b + 1] > power[peak] * 0.6:
        b += 1
    place = np.concatenate([np.arange(a), np.linspace(a, b, int((b - a + 1) * times)), np.arange(b + 1, len(f0))])
    low = np.floor(place).astype(int)
    high = np.minimum(low + 1, len(f0) - 1)
    part = (place - low)[:, None]
    near = np.round(place).astype(int)
    return f0[near], np.exp(np.log(sp[low]) * (1 - part) + np.log(sp[high]) * part), ap[near]


def act(x, style):
    if style["pitch"] == 1.0 and style["melody"] == 1.0:
        return x
    x = x.astype(np.float64)
    f0, t = pyworld.harvest(x, RATE, frame_period=FRAME * 1000)
    if not (f0 > 0).any():
        return x
    sp = pyworld.cheaptrick(x, f0, t, RATE)
    ap = pyworld.d4c(x, f0, t, RATE)
    f0, sp, ap = hold_vowel(f0, sp, ap, style["hold"])
    voiced = f0 > 0
    middle = np.median(f0[voiced])
    f0[voiced] = np.clip(middle * style["pitch"] * (f0[voiced] / middle) ** style["melody"], 70, 420)
    return pyworld.synthesize(f0.astype(np.float64), sp.copy(order="C"), ap.copy(order="C"), RATE, FRAME * 1000)


def finish(x, loud):
    """Trims the silence, then the sound of a commentary box: no rumble, clear, every clip of a style as loud."""
    x = sosfilt(butter(2, 110, "highpass", fs=RATE, output="sos"), x)
    x = x + 0.35 * sosfilt(butter(2, [2200, 5200], "bandpass", fs=RATE, output="sos"), x)
    size = int(0.01 * RATE)
    level = np.sqrt(np.convolve(x ** 2, np.ones(size) / size, "same"))
    heard = np.flatnonzero(level > level.max() * 0.03)
    a, b = max(0, heard[0] - int(0.01 * RATE)), min(len(x), heard[-1] + int(0.05 * RATE))
    x, level = x[a:b], level[a:b]
    slow = np.convolve(level, np.ones(size * 4) / (size * 4), "same") + 1e-5
    x = x * (np.maximum(slow, level.max() * 0.1) / level.max()) ** -0.35
    spoken = np.abs(x) > np.abs(x).max() * 0.05
    x = x * loud / np.sqrt((x[spoken] ** 2).mean())
    x = np.where(np.abs(x) > 0.6, np.sign(x) * (0.6 + (PEAK - 0.6) * np.tanh((np.abs(x) - 0.6) / (PEAK - 0.6))), x)
    fade = np.minimum(1, np.minimum(np.arange(len(x)) / (0.005 * RATE), np.arange(len(x))[::-1] / (0.03 * RATE)))
    return x * fade


def clips(script):
    """Every file to record: name -> (text, style, is it phonetic)."""
    out = {}
    for group, lines in script["lines"].items():
        for i, text in enumerate(lines["say"]):
            out[f"{group}_{i}"] = (text, lines["style"], False)
    for player, sound in script["names"].items():
        out[f"name_{player}"] = (sound + ".", "calm", True)
        out[f"name_{player}_loud"] = (sound + "!", "excited", True)
    for crew, text in script["crews"].items():
        out[f"crew_{crew}"] = (text, "lively", False)
    numbers = script["numbers"]
    for a in range(len(numbers)):
        for b in range(a):
            out[f"score_{a}_{b}"] = (f"{numbers[a]} {numbers[b]}, to".capitalize(), "lively", False)
        out[f"score_{a}_{a}"] = (f"{numbers[a]} all.".capitalize() if a else "Nil nil.", "lively", False)
    return out


def main():
    folder = sys.argv[1]
    rest = [a for a in sys.argv[2:] if not a.startswith("only=")]
    only = [a[5:].split(",") for a in sys.argv[2:] if a.startswith("only=")]
    language = rest[0] if rest else "en"
    script = json.load(open(os.path.join(ROOT, "data", "commentary", language + ".json"), encoding="utf-8"))
    out = os.path.join(ROOT, "assets", "audio", "commentary", language)
    os.makedirs(out, exist_ok=True)
    speaker = Kokoro(os.path.join(folder, "kokoro-v1.0.onnx"), os.path.join(folder, "voices-v1.0.bin"))
    accent, blend = VOICES[language]
    voice = sum(share * speaker.get_voice_style(name) for name, share in blend.items())
    wanted = clips(script)
    seconds = 0.0
    for name, (text, style_name, phonetic) in wanted.items():
        if only and not any(name.startswith(o) for o in only[0]):
            continue
        style = STYLES[style_name]
        x, _ = speaker.create(text, voice=voice, speed=style["speed"], lang=accent, is_phonemes=phonetic)
        x = finish(act(x, style), style["loud"])
        seconds += len(x) / RATE
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "3", "-map_metadata", "-1", os.path.join(out, name + ".ogg")],
                       input=x.astype(np.float32).tobytes(), check=True)
    if not only:
        for old in os.listdir(out):
            if old.split(".")[0] not in wanted:
                os.remove(os.path.join(out, old))
    print("RECORDED %.0f seconds" % seconds)


if __name__ == "__main__":
    main()
