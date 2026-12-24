#!/usr/bin/env python3
"""Makes the sounds of the little achievement cards and of taking things apart: two soft wooden
bars for the card, a small crack while the left button is held. Needs numpy.
Writes only its own files, assets/sounds/deed*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(16)

def t(s): return np.arange(int(SR * s)) / SR
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 900); x[-n:] *= np.linspace(1, 0, n); x[:40] *= np.linspace(0, 1, 40)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def bar(f, long):
    # A wooden bar under a woollen mallet: the tone, its high neighbour that dies at once, a little thump.
    x = t(long)
    y = np.sin(2 * np.pi * f * x) * np.exp(-x * 5.2) + 0.22 * np.sin(2 * np.pi * f * 3.93 * x) * np.exp(-x * 26)
    y += 0.10 * np.sin(2 * np.pi * f * 2 * x) * np.exp(-x * 9)
    y += 0.16 * band(rng.normal(size=len(x)), 120, 700) * np.exp(-x * 70)
    return y * np.minimum(1, x / 0.005)

def card():
    out = np.zeros(int(SR * 1.5))
    for start, f, loud in ((0.0, 392.0, 0.8), (0.13, 587.33, 1.0)):
        y = bar(f, 1.25); i = int(SR * start); out[i:i + len(y)] += y * loud
    n = int(SR * 0.09); echo = np.zeros_like(out); echo[n:] = out[:-n]
    save("deed", out + 0.2 * band(echo, 150, 1500), 0.5)

def crack():
    # Dry wood giving a little: a few tiny snaps close together.
    out = np.zeros(int(SR * 0.16))
    for start, loud, f in ((0.0, 1.0, 900), (0.028, 0.5, 1500), (0.061, 0.7, 700), (0.09, 0.3, 1900)):
        x = t(0.05)
        y = band(rng.normal(size=len(x)), f * 0.6, f * 1.8) * np.exp(-x * 130) + 0.4 * np.sin(2 * np.pi * f * 0.35 * x) * np.exp(-x * 90)
        i = int(SR * start); m = min(len(y), len(out) - i); out[i:i + m] += y[:m] * loud
    save("deed_crack", out, 0.5)

card()
crack()
