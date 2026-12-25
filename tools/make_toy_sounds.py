#!/usr/bin/env python3
"""Makes the sounds of the wind-up toys: a scissor arm, a snip, soft earth, a little shower, and
three small voices as of tin and wood. Needs numpy. Writes only its own files, assets/sounds/toy_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(1604)

def t(s): return np.arange(int(SR * s)) / SR
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 1200); x[-n:] *= np.linspace(1, 0, n); x[:60] *= np.linspace(0, 1, 60)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
def put(out, at, y):
    i = int(SR * at); m = min(len(y), len(out) - i)
    if m > 0: out[i:i + m] += y[:m]

def click(f, loud, dies=160):
    x = t(0.06)
    return loud * (np.sin(2 * np.pi * f * x) * np.exp(-x * dies) + 0.35 * band(rng.normal(size=len(x)), f * 0.7, f * 2.2) * np.exp(-x * dies * 1.6))

def reach():
    # Small brass joints, one after the other, quicker and higher as the arm shoots out.
    out = np.zeros(int(SR * 0.5)); at = 0.0
    for i in range(12):
        put(out, at, click(620 + 70 * i, 0.5 + 0.03 * i)); at += 0.05 * 0.87 ** i
    save("toy_reach", band(out, 200, 4200), 0.3)

def snip():
    out = np.zeros(int(SR * 0.25))
    put(out, 0.0, click(1500, 0.6, 210)); put(out, 0.035, click(950, 1.0, 130))
    x = t(0.12); put(out, 0.03, 0.5 * band(rng.normal(size=len(x)), 900, 2600) * np.exp(-x * 55))
    save("toy_snip", out, 0.42)

def dig():
    # Earth that gives, and a few crumbs after it.
    x = t(0.55)
    y = band(rng.normal(size=len(x)), 90, 480) * np.minimum(1, x / 0.03) * np.exp(-x * 11)
    y += 0.55 * np.sin(2 * np.pi * (92 + 70 * np.exp(-x * 16)) * x) * np.exp(-x * 15)
    for i in range(9):
        put(y, 0.13 + rng.uniform(0, 0.33), 0.10 * rng.uniform(0.4, 1.0) * band(rng.normal(size=900), 500, 1700) * np.exp(-np.arange(900) / SR * 190))
    save("toy_dig", y, 0.5)

def shower():
    # A small can over leaves, not a hiss: many single drops.
    out = np.zeros(int(SR * 1.7))
    for i in range(420):
        at = rng.uniform(0.0, 1.5); f = rng.uniform(900, 2900); x = t(0.03)
        put(out, at, rng.uniform(0.15, 1.0) * np.sin(2 * np.pi * (f + 900 * x / 0.03) * x) * np.exp(-x * 210) * min(1.0, at / 0.2) * min(1.0, (1.65 - at) / 0.35))
    x = t(1.7)
    out += 0.5 * band(rng.normal(size=len(x)), 700, 2400) * np.minimum(1, x / 0.2) * np.clip((1.6 - x) / 0.4, 0, 1)
    save("toy_shower", band(out, 300, 5000), 0.3)

def voice(name, curve, seconds, peak, breath=0.05, wobble=0.0):
    # A reed in a small tin box: a round tone with a soft second one, following a line of pitches.
    x = t(seconds)
    f = np.interp(x / seconds, [c[0] for c in curve], [c[1] for c in curve])
    f = f * (1 + wobble * np.sin(2 * np.pi * 17 * x))
    p = 2 * np.pi * np.cumsum(f) / SR
    y = np.sin(p) + 0.28 * np.sin(2 * p) + 0.10 * np.sin(3 * p)
    loud = np.interp(x / seconds, [c[0] for c in curve], [c[2] for c in curve])
    y = y * loud + breath * band(rng.normal(size=len(x)), 600, 2400) * loud
    save(name, band(y, 160, 3400), peak)

reach(); snip(); dig(); shower()
voice("toy_peep", [(0, 560, 0), (0.12, 620, 1), (0.42, 700, 0.9), (0.55, 690, 0.25), (0.62, 760, 0.9), (0.88, 930, 0.8), (1, 960, 0)], 0.34, 0.36, 0.04, 0.012)
voice("toy_oh", [(0, 520, 0), (0.10, 540, 1), (0.45, 455, 0.8), (0.8, 395, 0.55), (1, 380, 0)], 0.42, 0.36, 0.05)
voice("toy_yawn", [(0, 330, 0), (0.18, 420, 0.7), (0.42, 520, 1), (0.7, 380, 0.7), (0.92, 270, 0.25), (1, 255, 0)], 1.05, 0.34, 0.16, 0.006)
