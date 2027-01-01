#!/usr/bin/env python3
"""Makes the sounds of the island cable: the drum's wooden click while the cable runs out, the plug going
in with a warm hum after it, and the small note of a lamp that comes on. Needs numpy.
Writes only its own files, assets/sounds/cable_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(4021)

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
    n = min(len(x) // 4, 700); x[-n:] *= np.linspace(1, 0, n); x[:40] *= np.linspace(0, 1, 40)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def click():
    # A wooden peg over a wooden tooth, round and dry.
    x = t(0.085)
    y = tone(x, 410 * np.exp(-x * 9)) * np.exp(-x * 62) + 0.45 * tone(x, 905) * np.exp(-x * 120)
    save("cable_click", y + 0.25 * noise(x, 300, 1900) * np.exp(-x * 170), 0.42)

def plug():
    # In it goes: a fat thunk, a small snap, and then it hums and a soft chord comes up.
    out = np.zeros(int(SR * 1.9))
    x = t(0.20); put(out, 0.0, tone(x, 150 * np.exp(-x * 7) + 58) * np.exp(-x * 20) + 0.25 * noise(x, 150, 1100) * np.exp(-x * 55), 1.0)
    x = t(0.06); put(out, 0.11, tone(x, 1150) * np.exp(-x * 95) + 0.4 * noise(x, 700, 3000) * np.exp(-x * 140), 0.45)
    x = t(1.7)
    up = np.clip(x / 0.25, 0, 1) * np.exp(-x * 2.0)
    put(out, 0.17, (tone(x, 110) + 0.5 * tone(x, 220.6) + 0.2 * tone(x, 331)) * up, 0.30)
    for i, f in enumerate((392.0, 493.9, 587.3, 784.0)):
        x = t(1.25 - 0.08 * i)
        put(out, 0.26 + 0.085 * i, (tone(x, f) + 0.22 * tone(x, 2 * f)) * np.minimum(1, x / 0.012) * np.exp(-x * 3.4), 0.26)
    save("cable_plug", out, 0.58)

def lamp():
    # One small glassy note.
    x = t(0.34)
    y = tone(x, 1046.5) * np.exp(-x * 13) + 0.35 * tone(x, 2093 * 1.003) * np.exp(-x * 24) + 0.12 * tone(x, 523) * np.exp(-x * 10)
    save("cable_lamp", y * np.minimum(1, x / 0.003), 0.36)

click(); plug(); lamp()
