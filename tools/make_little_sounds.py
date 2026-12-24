#!/usr/bin/env python3
"""Voices of the three small fish: a chirp, a purr, a bite of something nice, and splashing in a
tin bucket. Writes only assets/sounds/little_*.wav. Needs numpy."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(23)


def t(s): return np.arange(int(SR * s)) / SR
def noise(n): return rng.uniform(-1, 1, n)


def band(x, lo, hi):
    f = np.fft.rfft(x)
    k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))


def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 700)
    x[:96] *= np.linspace(0, 1, 96)
    x[-n:] *= np.linspace(1, 0, n)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def put(into, x, at):
    i = int(SR * at)
    n = min(len(x), len(into) - i)
    into[i:i + n] += x[:n]


def peep(f0, f1, long, bubble=0.0):
    """A small round note with water in it."""
    x = t(long)
    k = x / long
    f = f0 + (f1 - f0) * k ** 0.7 + bubble * np.sin(2 * np.pi * 27 * x)
    p = 2 * np.pi * np.cumsum(f) / SR
    y = np.sin(p) + 0.28 * np.sin(2 * p + 0.4) + 0.10 * np.sin(3 * p)
    return y * np.sin(np.pi * np.clip(k, 0, 1) ** 0.6) ** 1.5


# A question and its answer.
x = np.zeros(int(SR * 0.62))
put(x, peep(560, 900, 0.17, 22), 0.02)
put(x, 0.85 * peep(760, 1180, 0.22, 30), 0.23)
put(x, 0.18 * band(noise(int(SR * 0.4)), 900, 2600) * np.exp(-t(0.4) * 9), 0.02)
save("little_chirp", band(x, 200, 4200), 0.55)

# In and out, in and out: pulses a good ear can count, with overtones small speakers carry.
long = 2.7
x = t(long)
breath = 0.5 + 0.5 * np.sin(2 * np.pi * x / 1.35 - np.pi / 2)
rate = 24 + 5 * (np.sin(2 * np.pi * x / 1.35) > 0)
beat = 2 * np.pi * np.cumsum(rate) / SR
pulse = np.clip(np.sin(beat), 0, 1) ** 2.6
tone = np.sin(2 * np.pi * 96 * x) + 0.7 * np.sin(2 * np.pi * 192 * x + 0.5) + 0.45 * np.sin(2 * np.pi * 311 * x) + 0.25 * np.sin(2 * np.pi * 467 * x)
y = pulse * (tone + 0.8 * band(noise(len(x)), 160, 900)) * (0.45 + 0.55 * breath)
y *= np.clip(x / 0.25, 0, 1) * np.clip((long - x) / 0.6, 0, 1)
save("little_purr", band(y, 70, 1500), 0.60)

# Three soft bites and a gulp.
x = np.zeros(int(SR * 0.95))
for i, at in enumerate((0.02, 0.21, 0.40)):
    n = int(SR * 0.12)
    crunch = band(noise(n), 500, 2300) * np.exp(-np.arange(n) / SR * 34)
    put(x, crunch * (0.8 - 0.12 * i), at)
    put(x, 0.5 * peep(300 - 20 * i, 210, 0.10), at + 0.01)
put(x, 0.9 * peep(330, 150, 0.17, 10), 0.63)
put(x, 0.35 * peep(620, 860, 0.13, 18), 0.80)
save("little_yum", band(x, 120, 3600), 0.55)

# Splashing against tin.
x = np.zeros(int(SR * 1.3))
for at, loud in ((0.02, 1.0), (0.20, 0.6), (0.34, 0.85), (0.66, 0.5)):
    n = int(SR * 0.45)
    s = np.arange(n) / SR
    put(x, loud * 0.75 * band(noise(n), 700, 3400) * np.exp(-s * 13), at)
    ring = sum(a * np.sin(2 * np.pi * f * s) * np.exp(-s * d) for f, a, d in ((618, 0.5, 11), (1023, 0.35, 15), (1688, 0.2, 21)))
    put(x, loud * 0.55 * ring, at)
put(x, 0.35 * peep(540, 820, 0.16, 20), 0.86)
save("little_bucket", band(x, 200, 4200), 0.5)
print("little: 4 sounds")
