#!/usr/bin/env python3
"""Makes the sound of the coffee bar: beans in a small grinder. Needs numpy.
Writes only its own file, assets/sounds/coffee_grind.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(2110)

def t(s): return np.arange(int(SR * s)) / SR
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def tone(x, f): return np.sin(2 * np.pi * np.cumsum(f * np.ones(len(x))) / SR)
def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 1400); x[-n:] *= np.linspace(1, 0, n); x[:200] *= np.linspace(0, 1, 200)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def grind():
    # A soft motor that starts low, beans that crackle in it, fewer towards the end.
    x = t(1.3); k = x / 1.3
    pace = 92 * (1 - 0.45 * np.exp(-x * 9)) + 9 * k
    motor = tone(x, pace) + 0.45 * tone(x, pace * 2.01) + 0.2 * tone(x, pace * 3.02)
    grit = band(rng.normal(size=len(x)), 380, 1900) * (0.55 + 0.45 * np.sin(2 * np.pi * 23 * x))
    out = 0.42 * motor + 0.55 * grit * (1 - 0.5 * k)
    for i in range(34):
        at = rng.uniform(0.05, 1.3) ** 1.25 % 1.2
        y = t(0.022); y = band(rng.normal(size=len(y)), 700, 2600) * np.exp(-y * 210)
        j = int(SR * at); out[j:j + len(y)] += y * rng.uniform(0.5, 1.3)
    out = band(out, 70, 2600) * np.minimum(1, x / 0.09) * np.minimum(1, (1.3 - x) / 0.22)
    save("coffee_grind", out, 0.44)

grind()
