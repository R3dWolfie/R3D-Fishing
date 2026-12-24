#!/usr/bin/env python3
"""Makes the sounds of snow: picking some up, rolling a ball, patting it, a snowball that bursts, a
tray that slides and one that comes down again. Needs numpy. Writes only assets/sounds/snow_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(61)

def t(s): return np.arange(int(SR * s)) / SR
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def noise(n, lo, hi): return band(rng.normal(size=n), lo, hi)
def save(name, x, peak, ends=True):
    x = x - np.mean(x)
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    if ends:
        n = min(len(x) // 4, 500); x[-n:] *= np.linspace(1, 0, n); x[:60] *= np.linspace(0, 1, 60)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
def put(whole, at, y, loud=1.0):
    i = int(SR * at); y = y[:max(0, len(whole) - i)]; whole[i:i + len(y)] += y * loud

def grain(lo, hi, long):
    # One little crystal that gives way.
    x = t(long)
    return noise(len(x), lo, hi) * np.exp(-x * 5.5 / long) * np.minimum(1, x / 0.0012)

def crunch(out, at, long, grains, lo, hi, loud=1.0, swell=1.3):
    # Snow doesn't hiss, it squeaks and gives in a hundred small steps.
    for _ in range(grains):
        p = rng.beta(1.6, swell)
        put(out, at + p * long, grain(lo * rng.uniform(0.8, 1.3), hi * rng.uniform(0.7, 1.2), rng.uniform(0.010, 0.030)), loud * rng.uniform(0.25, 1.0))

def pick():
    out = np.zeros(int(SR * 0.42))
    crunch(out, 0.0, 0.17, 46, 500, 3200, 0.9)
    crunch(out, 0.19, 0.12, 34, 380, 2300, 0.8)          # pressed together
    x = t(0.12); put(out, 0.20, np.sin(2 * np.pi * (330 + 420 * x) * x) * np.exp(-((x - 0.05) / 0.03) ** 2), 0.10)
    save("snow_pick", out, 0.42)

def roll():
    out = np.zeros(int(SR * 0.46))
    crunch(out, 0.0, 0.38, 90, 240, 1700, 1.0, 1.6)
    x = t(0.40); put(out, 0.0, noise(len(x), 70, 260) * np.sin(np.pi * x / 0.40) ** 1.5, 0.45)
    save("snow_roll", out, 0.44)

def pat():
    out = np.zeros(int(SR * 0.40))
    for at, loud in ((0.0, 1.0), (0.15, 0.7)):
        x = t(0.13)
        put(out, at, np.sin(2 * np.pi * 118 * x * (1 - 1.1 * x)) * np.exp(-x * 34), loud)
        crunch(out, at, 0.05, 18, 350, 2100, 0.5 * loud)
    save("snow_pat", out, 0.46)

def puff():
    # A soft pock and a sigh of powder.
    out = np.zeros(int(SR * 0.55))
    x = t(0.10); put(out, 0.0, np.sin(2 * np.pi * 165 * x * (1 - 2 * x)) * np.exp(-x * 42), 0.9)
    crunch(out, 0.0, 0.05, 26, 420, 2600, 0.7)
    x = t(0.50); put(out, 0.02, noise(len(x), 700, 4200) * np.exp(-x * 9.5) * np.minimum(1, x / 0.02), 0.34)
    save("snow_puff", out, 0.44)

def bump():
    # Wood and two behinds come down on snow.
    out = np.zeros(int(SR * 0.50))
    x = t(0.22); put(out, 0.0, np.sin(2 * np.pi * 92 * x * (1 - 0.7 * x)) * np.exp(-x * 20), 1.0)
    x = t(0.09); put(out, 0.004, (np.sin(2 * np.pi * 410 * x) + 0.5 * np.sin(2 * np.pi * 655 * x)) * np.exp(-x * 60), 0.22)
    crunch(out, 0.01, 0.22, 60, 260, 2000, 0.6, 2.4)
    save("snow_bump", out, 0.50)

def slide():
    # Goes round: a tray on snow at a good pace. Its end is mixed into its beginning.
    long, over = 2.4, 0.4
    n = int(SR * (long + over)); x = np.arange(n) / SR
    y = noise(n, 260, 1500) * (0.75 + 0.25 * np.sin(2 * np.pi * 3.1 * x) * np.sin(2 * np.pi * 0.83 * x + 1)) + 0.35 * noise(n, 1500, 5200) * (0.6 + 0.4 * np.sin(2 * np.pi * 5.3 * x + 0.4))
    y += 0.6 * noise(n, 60, 170)
    for _ in range(170): put(y, rng.uniform(0, long + over - 0.05), grain(700, 3000, rng.uniform(0.008, 0.02)), rng.uniform(0.2, 0.9) * np.std(y) * 3)
    a, b = int(SR * long), int(SR * over)
    k = np.linspace(0, 1, b)
    y[:b] = y[:b] * np.sqrt(k) + y[a:a + b] * np.sqrt(1 - k)
    save("snow_slide", y[:a], 0.40, ends=False)

pick(); roll(); pat(); puff(); bump(); slide()
bad = []
for f in sorted(OUT.glob("snow_*.wav")):
    with wave.open(str(f)) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32767
    print(f"{f.name}  {len(x) / SR:.2f} s  peak {np.max(np.abs(x)):.2f}  mean {np.mean(x):.4f}")
    if np.max(np.abs(x)) > 0.7 or abs(np.mean(x)) > 0.01: bad.append(f.name)
print("RESULT ok" if not bad else "RESULT bad %s" % bad)
