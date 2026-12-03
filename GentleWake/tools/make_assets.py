"""Generates GentleWake's bundled assets (run from the GentleWake/ folder):

    python3 tools/make_assets.py

- GentleWake/gentle_wake.wav : the 28 s backup alarm sound AlarmKit plays.
  Soft pentatonic bells over a warm pad that fade in, no harsh transients.
- GentleWake/Assets.xcassets/AppIcon.appiconset/icon.png : 1024x1024 sunrise icon.
"""
import os
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "GentleWake")


def make_sound(path: str) -> None:
    sr = 44_100
    dur = 28.0
    t = np.arange(int(sr * dur)) / sr
    out = np.zeros_like(t)

    # Warm pad: C major add9, slowly breathing.
    for i, f in enumerate([130.81, 196.0, 261.63, 329.63, 392.0, 587.33]):
        breathe = 0.6 + 0.4 * np.sin(2 * np.pi * (0.07 + 0.02 * i) * t + i)
        out += 0.035 * np.sin(2 * np.pi * f * t) * breathe

    # Gentle bell arpeggio on a C-major pentatonic scale.
    rng = np.random.default_rng(7)
    notes = [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5]
    pattern = [0, 2, 4, 3, 1, 3, 5, 4, 2, 4, 3, 1]
    step = 0.9
    k = 0
    start = 0.4
    while start < dur - 2.5:
        f = notes[pattern[k % len(pattern)]]
        n0 = int(start * sr)
        n = np.arange(int(sr * 3.2))
        n = n[n0 + n < len(t)]
        tt = n / sr
        env = (1 - np.exp(-tt * 120)) * np.exp(-tt * 1.6)
        tone = np.sin(2 * np.pi * f * tt) + 0.22 * np.sin(2 * np.pi * f * 2.76 * tt) * np.exp(-tt * 3)
        out[n0 : n0 + len(n)] += 0.16 * env * tone * (0.8 + 0.2 * rng.random())
        k += 1
        start += step * (1.0 if k % 4 else 1.6)

    # Fade in (starts at 15% so it's never silent), short fade out for a clean loop.
    fade_in = np.clip(t / 8.0, 0, 1)
    envelope = 0.15 + 0.85 * (fade_in**1.5)
    envelope *= np.clip((dur - t) / 1.5, 0, 1)
    out *= envelope

    out = np.tanh(out * 1.4)
    out /= np.max(np.abs(out)) / 0.7
    pcm = (out * 32767).astype("<i2")

    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())


def make_icon(path: str) -> None:
    size = 1024
    y = np.linspace(0, 1, size)[:, None]
    top = np.array([28, 22, 70], dtype=float)
    mid = np.array([196, 70, 90], dtype=float)
    bottom = np.array([255, 170, 90], dtype=float)
    upper = top + (mid - top) * np.clip(y / 0.6, 0, 1)
    grad = np.where(y < 0.6, upper, mid + (bottom - mid) * np.clip((y - 0.6) / 0.4, 0, 1))
    img_arr = np.broadcast_to(grad[:, None, :], (size, size, 3))
    img = Image.fromarray(img_arr.astype(np.uint8), "RGB")

    # Glow behind the sun.
    glow = Image.new("RGB", (size, size), (0, 0, 0))
    ImageDraw.Draw(glow).ellipse((162, 432, 862, 1132), fill=(255, 190, 110))
    glow = glow.filter(ImageFilter.GaussianBlur(90))
    img = Image.fromarray(np.clip(np.asarray(img, dtype=float) + np.asarray(glow, dtype=float) * 0.55, 0, 255).astype(np.uint8))

    draw = ImageDraw.Draw(img)
    # Rising sun.
    draw.ellipse((292, 470, 732, 910), fill=(255, 236, 190))
    # Horizon (hills) covering the bottom of the sun.
    draw.rectangle((0, 760, size, size), fill=(70, 34, 78))
    draw.ellipse((-300, 700, 620, 1100), fill=(90, 40, 90))
    draw.ellipse((420, 720, 1400, 1150), fill=(60, 28, 70))
    # A few stars fading out.
    for x, yy, r in [(180, 170, 7), (330, 110, 5), (820, 150, 6), (700, 260, 4), (900, 330, 5)]:
        draw.ellipse((x - r, yy - r, x + r, yy + r), fill=(255, 240, 220))

    img.save(path, "PNG")


if __name__ == "__main__":
    make_sound(os.path.join(ROOT, "gentle_wake.wav"))
    make_icon(os.path.join(ROOT, "Assets.xcassets", "AppIcon.appiconset", "icon.png"))
    print("done")
