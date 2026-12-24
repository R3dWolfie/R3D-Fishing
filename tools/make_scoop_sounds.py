#!/usr/bin/env python3
"""Makes the sounds of the ice cream counter and of the dinner show: a press that squeezes fruit,
a scoop, a tub that's stirred, a curtain on rings and a room that claps. Needs numpy.
Writes only its own files, assets/sounds/scoop_*.wav and show_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(27)

def t(s): return np.arange(int(SR * s)) / SR
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def noise(x, lo, hi): return band(rng.normal(size=len(x)), lo, hi)
def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 500); x[-n:] *= np.linspace(1, 0, n); x[:60] *= np.linspace(0, 1, 60)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
def put(whole, at, y, loud=1.0):
    i = int(SR * at); y = y[:max(0, len(whole) - i)]; whole[i:i + len(y)] += y * loud

def bubble(f, long, up=1.6):
    x = t(long)
    p = 2 * np.pi * np.cumsum(f * (1 + (up - 1) * x / long)) / SR
    return np.sin(p) * np.exp(-x * 4.5 / long) * np.minimum(1, x / 0.004)

def press():
    # The screw creaks a little, the fruit gives way, and it runs into the jar.
    out = np.zeros(int(SR * 0.95))
    x = t(0.20)
    creak = np.sign(np.sin(2 * np.pi * (46 + 40 * x / 0.2) * x)) * np.exp(-((x - 0.1) / 0.07) ** 2)
    put(out, 0.0, band(creak, 380, 1500), 0.22)
    x = t(0.30)
    put(out, 0.13, noise(x, 260, 1500) * np.exp(-((x - 0.10) / 0.075) ** 2) * (0.6 + 0.4 * np.sin(2 * np.pi * 31 * x)), 1.0)
    for i in range(6): put(out, 0.17 + 0.028 * i + rng.uniform(0, 0.012), bubble(rng.uniform(210, 520), 0.055, 0.7), 0.40)
    for i in range(9): put(out, 0.40 + 0.046 * i + rng.uniform(0, 0.02), bubble(520 + 42 * i + rng.uniform(-60, 60), 0.05), 0.30 * (1 - i / 12))
    save("scoop_press", out, 0.55)

def scoop():
    # Metal through something firm and cold, then a soft pat.
    out = np.zeros(int(SR * 0.52))
    x = t(0.26)
    put(out, 0.0, noise(x, 700, 3600) * np.sin(np.pi * x / 0.26) ** 1.5 * (0.7 + 0.3 * np.sin(2 * np.pi * 23 * x)), 0.75)
    x = t(0.16)
    put(out, 0.30, np.sin(2 * np.pi * 150 * x * (1 - x)) * np.exp(-x * 30) + 0.5 * noise(x, 200, 900) * np.exp(-x * 42), 1.0)
    x = t(0.25)
    put(out, 0.02, (np.sin(2 * np.pi * 2150 * x) + 0.6 * np.sin(2 * np.pi * 3390 * x)) * np.exp(-x * 24), 0.07)
    save("scoop_scoop", out, 0.46)

def churn():
    # Three turns of a wooden spoon in a pail of ice.
    out = np.zeros(int(SR * 1.0))
    for i in range(3):
        x = t(0.30)
        put(out, 0.27 * i, noise(x, 300, 1700) * np.sin(np.pi * x / 0.30) ** 2, 0.8)
        for j in range(4):
            x = t(0.05); f = rng.uniform(1700, 3100)
            put(out, 0.27 * i + 0.03 + 0.055 * j + rng.uniform(0, 0.02), np.sin(2 * np.pi * f * x) * np.exp(-x * 95), 0.30)
    save("scoop_churn", out, 0.44)

def curtain():
    # Wooden rings along a rail, and the weight of the cloth behind them.
    out = np.zeros(int(SR * 1.25))
    x = t(1.15)
    put(out, 0.0, noise(x, 180, 1300) * np.sin(np.pi * np.minimum(1, x / 1.15)) ** 1.2, 0.55)
    for i in range(15):
        at = 0.05 + 0.95 * (i / 15) ** 0.85 + rng.uniform(0, 0.02)
        y = t(0.07); f = rng.uniform(620, 980)
        put(out, at, (np.sin(2 * np.pi * f * y) + 0.5 * np.sin(2 * np.pi * f * 2.7 * y)) * np.exp(-y * 75), 0.30)
    save("show_curtain", out, 0.42)

def clap_one(soft):
    # Paws, not hands: rounder and lower, with a bit of fur on them.
    x = t(0.11); f = rng.uniform(240, 420)
    return (noise(x, 380, 1500 - 500 * soft) * np.exp(-x * rng.uniform(55, 80)) + 0.5 * np.sin(2 * np.pi * f * x * (1 - 0.8 * x)) * np.exp(-x * 50)) * rng.uniform(0.6, 1.0)

def claps(name, people, long, peak):
    out = np.zeros(int(SR * long))
    for who in range(people):
        beat = rng.uniform(0.17, 0.27); at = rng.uniform(0.0, 0.30); end = long - rng.uniform(0.35, 1.1); soft = rng.uniform(0, 1); loud = rng.uniform(0.5, 1.0)
        while at < end:
            fade = min(1.0, at / 0.35 + 0.35) * min(1.0, (end - at) / 0.7 + 0.15)
            put(out, at, clap_one(soft), loud * fade)
            at += beat * rng.uniform(0.93, 1.07)
    save(name, out, peak)

press(); scoop(); churn(); curtain()
claps("show_clap", 7, 3.0, 0.50)
claps("show_clap_few", 2, 2.2, 0.44)
bad = []
for f in sorted(list(OUT.glob("scoop_*.wav")) + list(OUT.glob("show_*.wav"))):
    with wave.open(str(f)) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32767
    print(f"{f.name}  {len(x) / SR:.2f} s  peak {np.max(np.abs(x)):.2f}  mean {np.mean(x):.4f}")
    if np.max(np.abs(x)) > 0.7 or abs(np.mean(x)) > 0.01: bad.append(f.name)
print("RESULT ok" if not bad else "RESULT bad %s" % bad)
