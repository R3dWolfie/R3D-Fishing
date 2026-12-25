#!/usr/bin/env python3
"""The sounds of plants people grew themselves: one that hums a little tune to itself, one that
purrs when it's watered. Needs numpy. Writes only assets/sounds/own_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(41)

def t(s): return np.arange(int(SR * s)) / SR
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def save(name, x, peak, loop=False):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    if not loop:
        n = min(len(x) // 4, 900); x[-n:] *= np.linspace(1, 0, n); x[:90] *= np.linspace(0, 1, 90)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def hum():
    # Six seconds of somebody small humming with a closed mouth, four notes and a rest, then again.
    out = np.zeros(int(SR * 6.0))
    for at, f, long in [(0.15, 392, 0.62), (0.85, 440, 0.42), (1.32, 494, 0.52), (1.95, 392, 0.95), (3.35, 440, 0.55), (3.98, 392, 0.45), (4.50, 330, 1.05)]:
        x = t(long)
        f0 = f * (1 + 0.006 * np.sin(2 * np.pi * 5.2 * x) * np.minimum(1, x / 0.25)) * (1 - 0.05 * np.exp(-x / 0.03))
        p = 2 * np.pi * np.cumsum(f0) / SR
        y = np.sin(p) + 0.34 * np.sin(2 * p) + 0.10 * np.sin(3 * p) + 0.05 * np.sin(4 * p)
        y *= np.minimum(1, x / 0.07) * np.minimum(1, (long - x) / 0.16)
        i = int(SR * at); out[i:i + len(y)] += y
    out += 0.012 * band(rng.normal(size=len(out)), 300, 900) * 8
    save("own_hum", band(out, 120, 1500), 0.42, True)

def purr():
    # In and out, twice, with a small pleased note at the end.
    x = t(3.1)
    breath = np.abs(np.sin(np.pi * x / 0.78)) ** 0.7
    rate = 25 + 3 * np.sign(np.sin(np.pi * x / 0.78))
    p = np.cumsum(rate) / SR
    beat = np.exp(-((p % 1.0) - 0.16) ** 2 / 0.010)
    body = np.sin(2 * np.pi * 118 * x) + 0.7 * np.sin(2 * np.pi * 171 * x + 0.6) + 0.5 * band(rng.normal(size=len(x)), 160, 620) * 3
    out = body * beat * breath * np.minimum(1, x / 0.2) * np.minimum(1, (3.1 - x) / 0.7)
    y = t(0.34)
    f0 = 520 + 210 * y / 0.34
    note = np.sin(2 * np.pi * np.cumsum(f0) / SR) * np.sin(np.pi * y / 0.34) ** 1.4
    i = int(SR * 2.55); out[i:i + len(note)] += note * 0.55
    save("own_purr", band(out, 70, 1600), 0.6)

hum()
purr()
