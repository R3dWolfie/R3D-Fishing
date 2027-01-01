#!/usr/bin/env python3
"""Makes the sounds of the ferris wheel and of the two arcade cabinets: wood that settles when the wheel
stops, a small bell, a coin in a slot, and the short soft notes of the games. Needs numpy.
Writes only its own files, assets/sounds/fair_*.wav and arcade_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(2107)

def t(s): return np.arange(int(SR * s)) / SR
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def noise(x, lo, hi): return band(rng.normal(size=len(x)), lo, hi)
def turn(x, f): return np.cumsum(f * np.ones(len(x))) / SR
def sine(x, f): return np.sin(2 * np.pi * turn(x, f))
def reed(x, f):
    # A square that has lost its edges: soft enough to hear it a hundred times.
    return band(np.tanh(2.2 * sine(x, f)), 60, 2600)
def put(whole, at, y, loud=1.0):
    i = int(SR * at); y = y[:max(0, len(whole) - i)]; whole[i:i + len(y)] += y * loud
def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 700); x[-n:] *= np.linspace(1, 0, n); x[:60] *= np.linspace(0, 1, 60)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def notes(name, row, long, peak, step):
    out = np.zeros(int(SR * (step * len(row) + long)))
    for i, f in enumerate(row):
        x = t(long); put(out, i * step, reed(x, f) * np.exp(-x * 4.2 / long) * np.minimum(1, x / 0.005))
    save(name, out, peak)

# The wheel.
out = np.zeros(int(SR * 0.9))
for at, f, loud in ((0.0, 92, 1.0), (0.16, 118, 0.5)):
    x = t(0.4); put(out, at, sine(x, f * (1 - 0.15 * x)) * np.exp(-x * 15) + 0.35 * noise(x, 120, 700) * np.exp(-x * 26), loud)
x = t(0.5); put(out, 0.30, band(reed(x, 210 + 46 * np.sin(2 * np.pi * 3.1 * x)), 150, 900) * np.sin(np.pi * x / 0.5) ** 2, 0.16)
save("fair_stop", out, 0.5)
x = t(1.3)
save("fair_bell", sum(a * sine(x, 1180 * k) * np.exp(-x * d) for k, a, d in ((1, 1, 3.6), (2.01, 0.42, 6), (2.76, 0.28, 8), (4.1, 0.10, 13))) * np.minimum(1, x / 0.002), 0.36)
out = np.zeros(int(SR * 0.55))
for at, f in ((0.0, 2350), (0.07, 3050), (0.19, 2600), (0.27, 2250)):
    x = t(0.16); put(out, at, (sine(x, f) + 0.5 * sine(x, f * 1.48)) * np.exp(-x * 32), 1.0 if at < 0.1 else 0.45)
x = t(0.12); put(out, 0.33, sine(x, 190) * np.exp(-x * 40), 0.9)
save("fair_coin", out, 0.36)

# The games.
notes("arcade_blip", [523], 0.10, 0.34, 0.05)
notes("arcade_catch", [659, 880], 0.09, 0.34, 0.055)
notes("arcade_score", [523, 659, 784, 1047], 0.13, 0.36, 0.065)
notes("arcade_over", [784, 659, 523, 659, 1047], 0.20, 0.36, 0.12)
x = t(0.34); save("arcade_ouch", reed(x, 330 - 420 * x + 34 * np.sin(2 * np.pi * 27 * x)) * np.exp(-x * 7), 0.36)
x = t(0.13); save("arcade_shove", (reed(x, 180 + 1100 * x) * 0.5 + noise(x, 300, 1500) * 0.6) * np.sin(np.pi * x / 0.13), 0.30)
x = t(0.17); save("arcade_bump", sine(x, 210 - 560 * x) * np.exp(-x * 19) + 0.3 * noise(x, 200, 1200) * np.exp(-x * 45), 0.48)
x = t(0.12); save("arcade_hop", reed(x, 300 + 2300 * x) * np.exp(-x * 14), 0.26)
x = t(0.42); save("arcade_splash", noise(x, 350, 2300) * np.exp(-x * 9) * np.minimum(1, x / 0.01) + 0.4 * reed(x, 420 - 640 * x) * np.exp(-x * 9), 0.36)
x = t(0.9); save("arcade_wave", noise(x, 160, 1100) * np.sin(np.pi * x / 0.9) ** 2, 0.28)
