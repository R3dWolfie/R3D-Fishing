#!/usr/bin/env python3
"""Makes the sounds of the restaurant's regulars and parties: a small foghorn, the goat that
answers it, one piano key, and the tune guests hum when nobody has a record player. Needs numpy.
Writes only its own files, assets/sounds/table_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(15)

def t(s): return np.arange(int(SR * s)) / SR
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 500); x[-n:] *= np.linspace(1, 0, n); x[:60] *= np.linspace(0, 1, 60)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def horn():
    # A fat, soft "poot" that sags at the end, with a little air in front.
    x = t(1.15)
    f = 176 * (1 + 0.05 * np.exp(-x * 26)) * (1 - 0.10 * np.clip((x - 0.75) / 0.4, 0, 1) ** 2) * (1 + 0.004 * np.sin(2 * np.pi * 5.2 * x))
    p = 2 * np.pi * np.cumsum(f) / SR
    y = sum(np.sin(p * k) / k ** 1.25 * (1 if k % 2 else 0.6) for k in range(1, 10))
    y = band(y, 90, 1250) + 0.10 * band(rng.normal(size=len(x)), 300, 1500) * np.exp(-x * 9)
    save("table_horn", y * np.minimum(1, x / 0.035) * np.minimum(1, (1.15 - x) / 0.22), 0.62)

def goat():
    # Far off, over the water: "meh-eh-eh-eh", then a softer one.
    out = np.zeros(int(SR * 2.6))
    for start, long, pitch, loud in ((0.0, 0.95, 330, 1.0), (1.15, 0.7, 300, 0.55)):
        x = t(long)
        shake = 1 + 0.045 * np.sign(np.sin(2 * np.pi * 8.5 * x)) * np.minimum(1, x / 0.12)
        p = 2 * np.pi * np.cumsum(pitch * band(shake - 1, 1, 26) + pitch * (1.06 - 0.16 * x / long)) / SR
        y = sum(np.sin(p * k) / k ** 0.8 for k in range(1, 12))
        y = band(y, 420, 1500) * (0.62 + 0.38 * np.sin(2 * np.pi * 8.5 * x)) * np.minimum(1, x / 0.05) * np.minimum(1, (long - x) / 0.25)
        i = int(SR * start); out[i:i + len(y)] += y * loud
    for wait, much in ((0.11, 0.34), (0.23, 0.2), (0.37, 0.11)):
        n = int(SR * wait); out[n:] += band(out, 200, 900)[:-n] * much
    save("table_goat", band(out, 250, 1100), 0.36)

def key():
    # One felt-covered hammer on one string: C4. The other keys are the same one, higher.
    x = t(1.9)
    f = 261.63
    y = sum(np.sin(2 * np.pi * f * k * (1 + 0.0003 * k * k) * x) * np.exp(-x * (1.7 + 1.15 * k)) / k ** 1.35 for k in range(1, 9))
    y += 0.13 * band(rng.normal(size=len(x)), 160, 900) * np.exp(-x * 60)
    save("table_key", y * np.minimum(1, x / 0.004), 0.6)

NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
def pitch(n): return 130.81 * 2 ** ((NOTE[n[0]] + 12 * (int(n[1]) - 3)) / 12)

def voice(f, long, breath, seed):
    # Humming with the mouth shut: a round tone with a slow wobble.
    x = t(long)
    r = np.random.default_rng(seed)
    wob = 1 + 0.006 * np.sin(2 * np.pi * (4.6 + r.uniform(0, 0.7)) * x + r.uniform(0, 6)) * np.minimum(1, x / 0.25)
    scoop = 1 - 0.028 * np.exp(-x * 15)
    p = 2 * np.pi * np.cumsum(f * wob * scoop * (1 + r.uniform(-0.0035, 0.0035))) / SR
    y = np.sin(p) + 0.34 * np.sin(2 * p) + 0.13 * np.sin(3 * p) + 0.05 * np.sin(4 * p)
    y += breath * band(r.normal(size=len(x)), 200, 900)
    return y * np.minimum(1, x / 0.06) * np.minimum(1, (long - x) / 0.10)

def tune():
    # Eight bars in three, sung by a table full of people who know most of it.
    beat = 0.46
    high = "G4 2,E4 1,G4 2,E4 1,A4 1,G4 1,E4 1,D4 3,F4 2,D4 1,F4 2,D4 1,G4 1,F4 1,D4 1,E4 3".split(",")
    low = "C3 3,C3 3,F3 3,G3 3,D3 3,G3 3,G3 3,C3 3".split(",")
    whole = np.zeros(int(SR * beat * 24) + SR)
    def sing(part, up, loud, late, seed):
        at = late
        for i, row in enumerate(part):
            n, beats = row.split()
            y = voice(pitch(n) * up, float(beats) * beat * 0.97, 0.05, seed + i) * loud
            k = int(SR * at); whole[k:k + len(y)] += y; at += float(beats) * beat
    sing(high, 1.0, 0.50, 0.010, 10)
    sing(high, 0.5, 0.52, 0.035, 60)
    sing(high, 1.0, 0.24, 0.060, 110)
    sing(low, 1.0, 0.55, 0.0, 160)
    # Paws on the table, on the first beat of each bar and softer on the others.
    for b in range(24):
        x = t(0.16)
        hit = np.sin(2 * np.pi * 118 * x * (1 - 0.6 * x)) * np.exp(-x * 38) + 0.3 * band(rng.normal(size=len(x)), 200, 1100) * np.exp(-x * 70)
        k = int(SR * b * beat); whole[k:k + len(hit)] += hit * (0.55 if b % 3 == 0 else 0.20)
    n = int(SR * beat * 24)
    whole[:SR] += whole[n:n + SR]      # the end rings into the beginning, so it goes round
    whole = whole[:n]
    x = band(whole, 80, 2600)
    x = x / np.max(np.abs(x)) * 0.5
    with wave.open(str(OUT / "table_tune.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

for make in (horn, goat, key, tune): make()
