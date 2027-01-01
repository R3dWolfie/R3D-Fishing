#!/usr/bin/env python3
"""Makes the sounds of the fields: the tractor's soft putt and its horn, earth turned over, a seed dropped in,
something picked, and of the packing table: a thing put down in straw, a lid, string pulled tight, a postal gull.
Needs numpy. Writes only its own files, assets/sounds/tractor_*, field_*, box_* and post_gull."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(4217)

def t(s): return np.arange(int(SR * s)) / SR
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def noise(x, lo, hi): return band(rng.normal(size=len(x)), lo, hi)
def tone(x, f): return np.sin(2 * np.pi * np.cumsum(f * np.ones(len(x))) / SR)
def put(whole, at, y, loud=1.0):
    i = int(SR * at); y = y[:max(0, len(whole) - i)]; whole[i:i + len(y)] += y * loud
def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 700); x[-n:] *= np.linspace(1, 0, n); x[:60] *= np.linspace(0, 1, 60)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def putt():
    # A round little thump with a hum under it.
    x = t(0.24)
    y = tone(x, 92 + 70 * np.exp(-x * 42)) * np.exp(-x * 17) + 0.28 * tone(x, 184) * np.exp(-x * 24) + 0.16 * noise(x, 120, 700) * np.exp(-x * 40)
    save("tractor_putt", y, 0.52)

def horn():
    # Two friendly notes on something like a toy trumpet.
    out = np.zeros(int(SR * 0.62))
    for at, f, long in ((0.0, 392, 0.19), (0.21, 523, 0.34)):
        x = t(long); v = f * (1 + 0.006 * np.sin(2 * np.pi * 6 * x))
        y = tone(x, v) + 0.42 * tone(x, v * 2) + 0.20 * tone(x, v * 3) + 0.07 * tone(x, v * 4)
        put(out, at, y * np.minimum(1, x / 0.018) * np.minimum(1, (long - x) / 0.07))
    save("tractor_horn", band(out, 180, 2600), 0.42)

def turn():
    x = t(0.26)
    y = noise(x, 140, 900) * (0.6 + 0.4 * np.sin(2 * np.pi * 21 * x)) * np.sin(np.pi * x / 0.26) ** 0.8
    for i in range(5):
        k = t(0.03); put(y, 0.03 + 0.04 * i + 0.01 * rng.random(), noise(k, 300, 1600) * np.exp(-k * 130), 0.8)
    save("field_turn", y, 0.40)

def seed():
    out = np.zeros(int(SR * 0.16))
    for at, f in ((0.0, 880), (0.045, 1180), (0.085, 990)):
        x = t(0.05); put(out, at, tone(x, f * (1 - 1.4 * x)) * np.exp(-x * 95) + 0.25 * noise(x, 600, 2400) * np.exp(-x * 160), 0.8)
    save("field_seed", out, 0.34)

def pick():
    # A snap of a stalk, a rustle, a plop.
    out = np.zeros(int(SR * 0.28))
    x = t(0.03); put(out, 0.0, noise(x, 700, 3000) * np.exp(-x * 150), 0.9)
    x = t(0.14); put(out, 0.02, noise(x, 900, 3400) * np.sin(np.pi * x / 0.14), 0.28)
    x = t(0.13); put(out, 0.10, tone(x, 240 + 360 * np.exp(-x * 34)) * np.exp(-x * 26), 1.0)
    save("field_pick", out, 0.46)

def straw():
    out = np.zeros(int(SR * 0.30))
    x = t(0.20); put(out, 0.0, noise(x, 1100, 4200) * np.sin(np.pi * x / 0.20) ** 2 * (0.6 + 0.4 * np.sin(2 * np.pi * 33 * x)), 0.5)
    x = t(0.12); put(out, 0.07, tone(x, 150 + 90 * np.exp(-x * 40)) * np.exp(-x * 30) + 0.2 * noise(x, 150, 800) * np.exp(-x * 44), 1.0)
    save("box_put", out, 0.46)

def lid():
    out = np.zeros(int(SR * 0.62))
    x = t(0.14); put(out, 0.0, noise(x, 300, 1500) * np.sin(np.pi * x / 0.14), 0.25)
    for at, f, loud in ((0.38, 215, 1.0), (0.455, 262, 0.42)):
        x = t(0.16); y = tone(x, f) * np.exp(-x * 34) + 0.5 * tone(x, f * 2.7) * np.exp(-x * 60) + 0.3 * noise(x, 250, 1800) * np.exp(-x * 80)
        put(out, at, y, loud)
    save("box_lid", out, 0.55)

def tie():
    # String drawn tight, with a small tug at the end.
    out = np.zeros(int(SR * 0.5))
    x = t(0.30); put(out, 0.0, noise(x, 900, 2600) * (0.5 + 0.5 * np.sin(2 * np.pi * (30 + 70 * x) * x)) * (x / 0.30), 0.7)
    x = t(0.12); put(out, 0.31, tone(x, 330 + 260 * x / 0.12) * np.exp(-x * 30), 0.6)
    save("box_tie", out, 0.34)

def gull():
    # Two soft calls of somebody who has a job.
    out = np.zeros(int(SR * 0.95))
    for at, f, long in ((0.0, 780, 0.26), (0.36, 700, 0.42)):
        x = t(long); k = x / long
        v = f * (1 + 0.34 * np.sin(np.pi * np.minimum(1, k * 1.6)) - 0.20 * k)
        y = tone(x, v) + 0.45 * tone(x, 2 * v) + 0.18 * tone(x, 3 * v)
        put(out, at, y * np.sin(np.pi * k) ** 0.7)
    save("post_gull", band(out, 400, 3200), 0.38)

putt(); horn(); turn(); seed(); pick(); straw(); lid(); tie(); gull()
