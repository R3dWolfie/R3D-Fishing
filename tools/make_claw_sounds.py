#!/usr/bin/env python3
"""Makes the sounds of the claw machine: its little motor, the claw closing, four notes when something comes out and
two that go down when it doesn't. Needs numpy. Writes only its own files, assets/sounds/claw_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(881)

def t(s): return np.arange(int(SR * s)) / SR
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def tone(x, f): return np.sin(2 * np.pi * np.cumsum(f * np.ones(len(x))) / SR)
def put(whole, at, y, loud=1.0):
    i = int(SR * at); y = y[:max(0, len(whole) - i)]; whole[i:i + len(y)] += y * loud
def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 900); x[-n:] *= np.linspace(1, 0, n); x[:80] *= np.linspace(0, 1, 80)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def motor():
    x = t(0.40)
    y = np.sign(tone(x, 96)) * 0.4 + tone(x, 192 + 5 * np.sin(2 * np.pi * 11 * x)) + 0.35 * tone(x, 388)
    save("claw_motor", band(y, 110, 760) * np.sin(np.pi * x / 0.40) ** 0.5, 0.26)

def clack():
    out = np.zeros(int(SR * 0.20))
    for at, f in ((0.0, 620), (0.055, 480)):
        x = t(0.10); put(out, at, tone(x, f) * np.exp(-x * 60) + 0.35 * band(rng.normal(size=len(x)), 700, 3200) * np.exp(-x * 120))
    save("claw_clack", out, 0.38)

def note(f, long):
    x = t(long)
    return (tone(x, f) + 0.35 * tone(x, 2 * f) + 0.12 * tone(x, 3.01 * f)) * np.exp(-x * 5.0) * np.minimum(1, x / 0.006)

def win():
    out = np.zeros(int(SR * 1.35))
    for i, f in enumerate((523.3, 659.3, 784.0, 1046.5)):
        put(out, 0.11 * i, note(f, 0.9), 0.8 + 0.2 * (i == 3))
    save("claw_win", out, 0.36)

def aww():
    out = np.zeros(int(SR * 0.85))
    for i, (f, g) in enumerate(((392, 384), (330, 294))):
        x = t(0.42)
        y = tone(x, f + (g - f) * (x / 0.42) ** 2 + 4 * np.sin(2 * np.pi * 6 * x)) * np.sin(np.pi * x / 0.42) ** 0.6
        put(out, 0.25 * i, y + 0.3 * y ** 3, 0.9)
    save("claw_aww", band(out, 120, 1500), 0.30)

motor(); clack(); win(); aww()
