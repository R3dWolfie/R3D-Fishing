#!/usr/bin/env python3
"""Makes the sounds of the lathe and router when something is made by hand, and of what's made there: a chisel on
turning wood, one that catches, a clamp, a brush, a bell, a top, a rocking duck, a candle blown out. Needs numpy.
Writes only its own files, assets/sounds/brass_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(2117)

def t(s): return np.arange(int(SR * s)) / SR
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def noise(x, lo, hi): return band(rng.normal(size=len(x)), lo, hi)
def tone(x, f): return np.sin(2 * np.pi * np.cumsum(f * np.ones(len(x))) / SR)
def put(whole, at, y, loud=1.0):
    i = int(SR * at); y = y[:max(0, len(whole) - i)]; whole[i:i + len(y)] += y * loud
def save(name, x, peak, half=False):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 900); x[-n:] *= np.linspace(1, 0, n); x[:80] *= np.linspace(0, 1, 80)
    if half: x = x[::2]                       # long and low: half as many samples do
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR // 2 if half else SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def chisel():
    # A long soft shhh with the wood going round in it.
    x = t(0.42)
    turns = 0.72 + 0.28 * np.sin(2 * np.pi * 15 * x)
    y = noise(x, 900, 3600) * turns + 0.5 * noise(x, 240, 620) * (1 - 0.4 * turns)
    save("brass_chisel", y * np.sin(np.pi * x / 0.42) ** 0.55, 0.30)

def chatter():
    # It catches: small dull knocks close together.
    out = np.zeros(int(SR * 0.34))
    for i in range(9):
        x = t(0.045); put(out, 0.012 + 0.034 * i, tone(x, 210 + 22 * (i % 3)) * np.exp(-x * 95) + 0.5 * noise(x, 400, 1900) * np.exp(-x * 120), 0.7 + 0.3 * (i % 2))
    save("brass_chatter", out, 0.34)

def ratchet():
    x = t(0.06)
    save("brass_ratchet", tone(x, 880 - 2400 * x) * np.exp(-x * 110) + 0.5 * noise(x, 1400, 4200) * np.exp(-x * 190), 0.34)

def sweep():
    x = t(0.30); k = x / 0.30
    save("brass_sweep", noise(x, 1100, 5200) * np.sin(np.pi * k) ** 1.3 * (0.8 + 0.2 * np.sin(2 * np.pi * 40 * x)), 0.28)

def bell():
    # Three small strikes of a hand bell, the last one rings on.
    out = np.zeros(int(SR * 2.3))
    for at, loud in ((0.0, 1.0), (0.19, 0.7), (0.38, 0.85)):
        x = t(1.9)
        y = sum(a * tone(x, 1046 * r * (1 + 0.0006 * np.sin(2 * np.pi * 5 * x))) * np.exp(-x * d) for r, a, d in ((1, 1, 2.6), (2.01, 0.5, 4.2), (2.99, 0.26, 6.5), (4.16, 0.12, 11)))
        put(out, at, y * np.minimum(1, x / 0.003), loud)
    save("brass_bell", out, 0.42)

def top():
    # A hum that gets slower and lower, and at the end it falls over and rolls.
    x = t(13.9); k = x / 13.9
    hum = (tone(x, 210 - 92 * k) + 0.4 * tone(x, 420 - 184 * k)) * (0.7 + 0.3 * np.sin(2 * np.pi * np.cumsum(6.5 - 3.6 * k) / SR))
    y = (0.5 * band(hum, 90, 900) + 0.22 * noise(x, 300, 1100)) * np.minimum(1, x / 0.25) * (1 - k) ** 0.7
    out = np.concatenate([y * 0.55, np.zeros(int(SR * 0.9))])
    for i, at in enumerate((12.9, 13.12, 13.27, 13.37, 13.44, 13.50)):
        z = t(0.08); put(out, at, tone(z, 340 - 20 * i) * np.exp(-z * 70) + 0.3 * noise(z, 500, 1800) * np.exp(-z * 110), 0.5 * 0.78 ** i)
    save("brass_top", band(out, 60, 2600), 0.30, True)

def rock():
    # Wood on wood, to and fro, softer each time.
    out = np.zeros(int(SR * 5.2))
    for i in range(8):
        x = t(0.16); put(out, 0.05 + 0.604 * i, band(tone(x, 190 + 46 * (i % 2)) * np.exp(-x * 42) + 0.25 * noise(x, 200, 900) * np.exp(-x * 60), 90, 1400), 0.8 ** i)
    save("brass_rock", band(out, 60, 2600), 0.40, True)

def puff():
    x = t(0.26)
    save("brass_puff", noise(x, 320, 1700) * np.sin(np.pi * x / 0.26) ** 1.5, 0.28)

chisel(); chatter(); ratchet(); sweep(); bell(); top(); rock(); puff()
