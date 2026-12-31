#!/usr/bin/env python3
"""Makes the sounds of the print shop's printer: the little squirt every print begins with, a nozzle that
scrapes over the bed, and a print that has come loose and squeaks. Needs numpy.
Writes only its own files, assets/sounds/print_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(3110)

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

def squirt():
    # It clears its throat, lets out something soft in small bubbles, and stops with a pip.
    out = np.zeros(int(SR * 1.25))
    for i in range(4):
        x = t(0.05); put(out, 0.08 + 0.075 * i, tone(x, 230 + 34 * i) * np.sin(np.pi * x / 0.05) ** 2, 0.22)
    x = t(0.46)
    flutter = 0.55 + 0.45 * np.sign(np.sin(2 * np.pi * (24 + 16 * x) * x))
    y = (0.7 * tone(x, 180 + 150 * x + 22 * np.sin(2 * np.pi * 7 * x)) + noise(x, 180, 900)) * flutter
    put(out, 0.52, band(y, 90, 1500) * np.sin(np.pi * np.minimum(1, x / 0.46)) ** 0.7, 0.9)
    x = t(0.09); put(out, 1.02, tone(x, 420 + 2600 * x) * np.exp(-x * 34) * np.minimum(1, x / 0.004), 0.7)
    save("print_squirt", out, 0.46)

def scrape():
    # Something thin dragged over a plate, a small dry stutter.
    x = t(0.30)
    grit = 0.5 + 0.5 * np.sin(2 * np.pi * 38 * x + 3 * np.sin(2 * np.pi * 5 * x))
    y = noise(x, 1100, 3400) * grit + 0.20 * tone(x, 1350 + 160 * np.sin(2 * np.pi * 9 * x))
    save("print_scrape", y * np.sin(np.pi * x / 0.30) ** 0.8, 0.34)

def loose():
    # Two rubbery squeaks and a rattle of its foot on the bed.
    out = np.zeros(int(SR * 0.62))
    for at, f, up in ((0.0, 720, 1.42), (0.24, 860, 0.74)):
        x = t(0.17); k = x / 0.17
        y = tone(x, f * (1 + (up - 1) * k) * (1 + 0.03 * np.sin(2 * np.pi * 31 * x)))
        put(out, at, (y + 0.35 * y ** 3) * np.sin(np.pi * k) ** 0.8, 0.8)
    for i in range(6):
        x = t(0.035); put(out, 0.06 + 0.085 * i, tone(x, 310 - 18 * i) * np.exp(-x * 120) + 0.4 * noise(x, 500, 2200) * np.exp(-x * 150), 0.55)
    save("print_loose", out, 0.52)

squirt(); scrape(); loose()
