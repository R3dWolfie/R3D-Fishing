#!/usr/bin/env python3
"""Makes the sounds of making goods: fat bubbles in jam, a label that lands on a jar, jam that's poured,
a jar set down, vegetables that won't stay in theirs, candles dipped in wax. Needs numpy. Writes only its own files, assets/sounds/goods_*.wav."""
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
def noise(x, lo, hi): return band(rng.normal(size=len(x)), lo, hi)
def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 500); x[-n:] *= np.linspace(1, 0, n); x[:60] *= np.linspace(0, 1, 60)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
def put(whole, at, y, loud=1.0):
    i = int(SR * at); y = y[:max(0, len(whole) - i)]; whole[i:i + len(y)] += y * loud
def tone(x, f): return np.sin(2 * np.pi * np.cumsum(f) / SR)
def bubble(f, long, up=1.6):
    x = t(long)
    return tone(x, f * (1 + (up - 1) * x / long)) * np.exp(-x * 4.5 / long) * np.minimum(1, x / 0.004)

def plop():
    # Thick: the skin stretches, gives, and something heavy falls back in.
    out = np.zeros(int(SR * 0.36))
    x = t(0.09); put(out, 0.0, tone(x, 210 - 700 * x) * np.sin(np.pi * x / 0.09) ** 2, 0.5)
    x = t(0.17); put(out, 0.07, tone(x, 120 + 430 * np.minimum(1, x / 0.075)) * np.exp(-x * 26) * np.minimum(1, x / 0.003), 1.0)
    x = t(0.05); put(out, 0.07, noise(x, 500, 2200) * np.exp(-x * 90), 0.35)
    put(out, 0.20, bubble(330, 0.09, 0.7), 0.30)
    save("goods_plop", out, 0.62)

def plomp():
    # A paw full of paper on a full jar: a soft thump, glass that answers, the paper pressed flat.
    out = np.zeros(int(SR * 0.42))
    x = t(0.20); put(out, 0.0, tone(x, 165 * np.exp(-x * 7) + 48) * np.exp(-x * 19), 1.0)
    x = t(0.045); put(out, 0.0, noise(x, 350, 1900) * np.exp(-x * 85), 0.70)
    x = t(0.30); put(out, 0.012, (tone(x, 0 * x + 1180) + 0.45 * tone(x, 0 * x + 2630)) * np.exp(-x * 21), 0.11)
    x = t(0.13); put(out, 0.10, noise(x, 1400, 5200) * np.sin(np.pi * x / 0.13) ** 2, 0.13)
    save("goods_plomp", out, 0.70)

def pour():
    # Six jars filled one after the other, each a little fuller than the last glug.
    out = np.zeros(int(SR * 1.35))
    for i in range(6):
        at = 0.19 * i
        x = t(0.16); put(out, at, noise(x, 240, 900) * np.sin(np.pi * x / 0.16) ** 1.3, 0.45)
        for j in range(3): put(out, at + 0.03 + 0.04 * j, bubble(190 + 34 * i + 40 * j + rng.uniform(-14, 14), 0.075, 1.5), 0.75)
    save("goods_pour", out, 0.50)

def pat():
    # Something soft goes in and is swallowed.
    out = np.zeros(int(SR * 0.30))
    x = t(0.10); put(out, 0.0, noise(x, 180, 1000) * np.exp(-x * 45), 0.6)
    put(out, 0.03, bubble(240, 0.12, 0.55), 1.0); put(out, 0.12, bubble(420, 0.07, 1.4), 0.35)
    save("goods_in", out, 0.50)

def boing():
    # Something slides up out of a jar that's too full, and sways: a wet squeak with a wobble in it.
    out = np.zeros(int(SR * 0.42))
    x = t(0.36); wob = 1 + 0.16 * np.sin(2 * np.pi * 13 * x) * np.exp(-x * 5)
    y = tone(x, (210 + 260 * np.minimum(1, x / 0.07)) * wob) + 0.35 * tone(x, 2 * (210 + 260 * np.minimum(1, x / 0.07)) * wob)
    put(out, 0.0, y * np.exp(-x * 9) * np.minimum(1, x / 0.006), 0.8)
    x = t(0.06); put(out, 0.0, noise(x, 700, 2600) * np.sin(np.pi * x / 0.06) ** 2, 0.30)
    put(out, 0.05, bubble(620, 0.05, 1.5), 0.25)
    save("goods_boing", out, 0.42)

def squish():
    # Pushed back under with a flat paw: a slap, a gulp, and brine that comes over the edge.
    out = np.zeros(int(SR * 0.40))
    x = t(0.03); put(out, 0.0, noise(x, 500, 2600) * np.exp(-x * 120), 0.65)
    x = t(0.15); put(out, 0.008, tone(x, 420 * np.exp(-x * 13) + 95) * np.exp(-x * 20) * np.minimum(1, x / 0.004), 1.0)
    for i in range(5): put(out, 0.07 + 0.035 * i, bubble(rng.uniform(380, 900), 0.05, rng.uniform(1.2, 1.9)), 0.22)
    x = t(0.22); put(out, 0.06, noise(x, 1500, 6000) * np.sin(np.pi * x / 0.22) ** 2 * np.exp(-x * 9), 0.22)
    save("goods_squish", out, 0.60)

def dip():
    # Strings into warm wax: thick, slow, nothing splashes.
    out = np.zeros(int(SR * 0.46))
    x = t(0.22); put(out, 0.0, tone(x, 150 - 260 * x) * np.sin(np.pi * x / 0.22) ** 1.5, 0.8)
    x = t(0.20); put(out, 0.02, noise(x, 160, 620) * np.sin(np.pi * x / 0.20) ** 2, 0.7)
    put(out, 0.17, bubble(170, 0.14, 1.45), 0.9); put(out, 0.28, bubble(240, 0.10, 1.35), 0.45)
    save("goods_dip", out, 0.48)

plop(); plomp(); pour(); pat(); boing(); squish(); dip()
