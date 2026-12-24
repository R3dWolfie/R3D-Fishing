#!/usr/bin/env python3
"""Makes the two sounds of the barrel sauna: water on hot stones, and a log that goes in the stove.
Needs numpy. Writes only assets/sounds/sauna_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(83)

def t(s): return np.arange(int(SR * s)) / SR
def noise(n, lo, hi):
    f = np.fft.rfft(rng.normal(size=n)); k = np.fft.rfftfreq(n, 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, n)
def save(name, x, peak):
    x = x - np.mean(x); x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 900); x[-n:] *= np.linspace(1, 0, n); x[:60] *= np.linspace(0, 1, 60)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
def put(whole, at, y, loud=1.0):
    i = int(SR * at); y = y[:max(0, len(whole) - i)]; whole[i:i + len(y)] += y * loud

def hiss():
    # It goes up at once, sings a little and sighs away. Drops dance on the stones.
    out = np.zeros(int(SR * 2.3)); x = t(2.25)
    body = noise(len(x), 1400, 6200) * np.minimum(1, x / 0.05) * np.exp(-x * 1.75)
    low = noise(len(x), 260, 900) * np.minimum(1, x / 0.10) * np.exp(-x * 2.3)
    put(out, 0.0, body * (0.85 + 0.15 * np.sin(2 * np.pi * 7 * x + 2 * np.sin(2 * np.pi * 1.7 * x))), 0.75)
    put(out, 0.0, low, 0.9)
    for i in range(34):
        at = rng.beta(1.1, 2.6) * 1.8; y = t(0.03); f = rng.uniform(900, 2600)
        put(out, at, np.sin(2 * np.pi * f * y) * np.exp(-y * 190), 0.12 * (1 - at / 2.2) * np.max(np.abs(low)))
    save("sauna_hiss", out, 0.42)

def wood():
    # A log slides in and knocks on another one, the little door claps shut, and it crackles.
    out = np.zeros(int(SR * 1.15))
    for at, f, loud in ((0.0, 190, 1.0), (0.13, 245, 0.7)):
        x = t(0.13); put(out, at, (np.sin(2 * np.pi * f * x) + 0.45 * np.sin(2 * np.pi * f * 2.6 * x)) * np.exp(-x * 42) + 0.25 * noise(len(x), 300, 1800) * np.exp(-x * 55), loud)
    x = t(0.24); put(out, 0.36, (np.sin(2 * np.pi * 620 * x) + 0.6 * np.sin(2 * np.pi * 1130 * x) + 0.35 * np.sin(2 * np.pi * 1740 * x)) * np.exp(-x * 26), 0.32)
    for i in range(16):
        at = 0.50 + rng.uniform(0, 0.55); y = t(0.02)
        put(out, at, noise(len(y), 900, 5200) * np.exp(-y * 260), rng.uniform(0.1, 0.45))
    save("sauna_wood", out, 0.42)

hiss(); wood()
bad = []
for f in sorted(OUT.glob("sauna_*.wav")):
    with wave.open(str(f)) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32767
    print(f"{f.name}  {len(x) / SR:.2f} s  peak {np.max(np.abs(x)):.2f}  mean {np.mean(x):.4f}")
    if np.max(np.abs(x)) > 0.7 or abs(np.mean(x)) > 0.01: bad.append(f.name)
print("RESULT ok" if not bad else "RESULT bad %s" % bad)
