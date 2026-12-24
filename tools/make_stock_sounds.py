#!/usr/bin/env python3
"""The market boat's bell and a pin going into cork. Needs numpy. Writes only these two files."""
from pathlib import Path
import wave

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "assets" / "sounds"
rng = np.random.default_rng(1512)


def save(name, sound, peak):
    fade = min(len(sound), int(0.02 * RATE))
    sound = sound.copy()
    sound[-fade:] *= np.linspace(1, 0, fade)
    data = (sound / np.max(np.abs(sound)) * peak * 32767).astype("<i2")
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())


def strike(n, at, hz, loud):
    """One swing of a small brass bell: a few tones that aren't quite in tune, the high ones short."""
    t = np.arange(n) / RATE - at
    on = t >= 0
    out = np.zeros(n)
    for ratio, level, ring in ((0.5, 0.18, 0.9), (1.0, 1.0, 0.62), (1.19, 0.35, 0.5), (2.02, 0.42, 0.3), (2.74, 0.22, 0.17), (4.1, 0.10, 0.07)):
        out[on] += level * np.sin(2 * np.pi * hz * ratio * t[on]) * np.exp(-t[on] / ring)
    return out * loud * np.where(on, np.minimum(1, np.maximum(t, 0) / 0.003), 0)


def bell():
    n = int(2.6 * RATE)
    sound = np.zeros(n)
    for i, (at, loud) in enumerate(((0.0, 0.8), (0.34, 1.0), (0.69, 0.85), (1.06, 0.55), (1.46, 0.3))):
        sound += strike(n, at, 1046 if i % 2 == 0 else 1108, loud)
    save("market_bell", sound, 0.42)


def pin():
    n = int(0.16 * RATE)
    t = np.arange(n) / RATE
    thud = np.sin(2 * np.pi * np.cumsum(np.geomspace(330, 150, n)) / RATE) * np.exp(-t / 0.022)
    grain = np.convolve(rng.normal(size=n), np.ones(5) / 5, "same") * np.exp(-t / 0.012)
    paper = np.diff(rng.normal(size=n + 1)) * np.exp(-((t - 0.055) / 0.018) ** 2) * 0.16
    save("pin", thud + 0.7 * grain + paper, 0.5)


bell()
pin()
