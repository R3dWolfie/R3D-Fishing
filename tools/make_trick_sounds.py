#!/usr/bin/env python3
"""Makes the sounds of what the fish get up to on the line: a ball that's blown up and let go, a cross
snort, a grumble, a knot that springs open, a lamp that comes on in your face. Needs numpy.
Writes only its own files, assets/sounds/trick_*.wav and old_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(41)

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
def sweep(f): return 2 * np.pi * np.cumsum(f) / SR
def bubble(f, long, up=1.6):
    x = t(long)
    return np.sin(sweep(f * (1 + (up - 1) * x / long))) * np.exp(-x * 4.5 / long) * np.minimum(1, x / 0.004)
def lips(f, x, flap=0.35):
    # Rubber lips: they clap shut once every turn, which is what makes it rude.
    p = np.mod(sweep(f) / (2 * np.pi), 1.0)
    return np.where(p < flap, np.sin(np.pi * p / flap) ** 2, 0.0) - 0.18

def puff():
    # One breath into something stretchy: it creaks a little higher at the end.
    x = t(0.24)
    out = noise(x, 320, 1500) * np.sin(np.pi * x / 0.24) ** 1.4 * 0.55
    out += band(np.sin(sweep(170 + 260 * (x / 0.24) ** 2)) ** 3, 150, 1400) * np.sin(np.pi * x / 0.24) ** 2 * 0.8
    save("trick_puff", out, 0.40)

def hiss():
    x = t(0.20)
    f = 720 + 160 * np.sin(2 * np.pi * 27 * x)
    out = noise(x, 1400, 5200) * np.exp(-x * 9) * 0.5 + band(lips(f, x, 0.5), 400, 3000) * np.exp(-x * 12) * 0.35
    save("trick_hiss", out, 0.28)

def whizz():
    # Let go of a balloon: round and round, up and down, slower, and a last flap.
    x = t(1.95)
    s = x / 1.95
    f = (235 - 120 * s) * (1 + 0.30 * np.sin(2 * np.pi * (3.4 - 1.2 * s) * x)) * (1 + 0.05 * np.sin(2 * np.pi * 19 * x))
    y = band(lips(f, x, 0.30), 130, 2300)
    y *= (0.75 + 0.25 * np.sin(2 * np.pi * 3.1 * x + 0.6)) * np.minimum(1, x / 0.03) * (1 - s) ** 0.45
    y += noise(x, 900, 3800) * 0.10 * (1 - s)
    for i in range(4):
        z = t(0.09); g = lips(np.full(len(z), 88 - 9 * i), z, 0.3)
        put(y, 1.52 + 0.105 * i, band(g, 90, 1500) * np.exp(-z * 16), 0.7 - 0.13 * i)
    save("trick_whizz", y, 0.46)

def thump():
    # Something round sits down on sand.
    x = t(0.45)
    out = np.sin(sweep(92 - 80 * x)) * np.exp(-x * 13) + 0.5 * noise(x, 130, 700) * np.exp(-x * 20)
    save("trick_thump", out, 0.55)

def huff():
    # Through the nose, twice as long as needed.
    x = t(0.42)
    out = noise(x, 240, 1250) * (np.exp(-((x - 0.09) / 0.055) ** 2) + 0.9 * np.exp(-((x - 0.24) / 0.09) ** 2))
    out += 0.45 * band(lips(np.full(len(x), 96.0), x, 0.4), 90, 700) * np.exp(-((x - 0.22) / 0.10) ** 2)
    save("trick_huff", out, 0.42)

def grumble():
    # A long sentence in a short mouth, all of it complaints.
    out = np.zeros(int(SR * 1.15))
    at = 0.0
    for f, long, open_ in [(150, 0.13, 620), (172, 0.10, 900), (138, 0.16, 520), (190, 0.09, 1000), (160, 0.12, 700), (118, 0.30, 480)]:
        x = t(long)
        v = lips(f * (1 - 0.25 * x / long) * (1 + 0.03 * np.sin(2 * np.pi * 31 * x)), x, 0.42)
        v = band(v, open_ * 0.55, open_ * 1.5) + 0.5 * band(v, 90, 330)
        put(out, at, v * np.sin(np.pi * np.minimum(1, x / long)) ** 0.6, 1.0)
        at += long + 0.035
    save("trick_grumble", out, 0.44)

def pling():
    # A tight cord lets go of itself.
    x = t(0.62)
    f = 392 * (1 + 0.55 * np.exp(-x * 16))
    out = sum(np.sin(sweep(f * k)) * np.exp(-x * (5 + 3.4 * k)) / k for k in (1, 2, 3, 4.02))
    y = t(0.10); put(out, 0.0, noise(y, 600, 2600) * np.exp(-y * 60), 0.5)
    for i, g in enumerate((523, 659)): z = t(0.4); put(out, 0.09 + 0.07 * i, np.sin(2 * np.pi * g * z) * np.exp(-z * 9), 0.55)
    save("trick_pling", out, 0.40)

def peek():
    # Lamp on, face there. It is as surprised as you are.
    out = np.zeros(int(SR * 0.85))
    x = t(0.05); put(out, 0.0, noise(x, 1200, 4000) * np.exp(-x * 110), 0.6)
    x = t(0.34); f = 250 + 330 * np.sin(np.pi * np.minimum(1, x / 0.30)) ** 1.3
    v = band(lips(f, x, 0.45), 250, 1700) * np.sin(np.pi * x / 0.34) ** 0.8
    put(out, 0.06, v, 1.0)
    for i, g in enumerate((880, 1109)): z = t(0.42); put(out, 0.02 + 0.06 * i, np.sin(2 * np.pi * g * z) * np.exp(-z * 8), 0.22)
    save("trick_peek", out, 0.42)

def burst():
    # A copy that was never there: glass dust, no weight.
    out = np.zeros(int(SR * 0.6))
    for i in range(16):
        x = t(0.22); f = rng.uniform(1500, 4200)
        put(out, 0.012 * i + rng.uniform(0, 0.02), np.sin(2 * np.pi * f * x) * np.exp(-x * rng.uniform(18, 34)), rng.uniform(0.25, 0.6))
    x = t(0.09); put(out, 0.0, noise(x, 900, 5000) * np.exp(-x * 50), 0.5)
    save("trick_burst", out, 0.30)

def pop():
    # Out of a hole that was a little too small.
    x = t(0.16)
    out = np.zeros(int(SR * 0.34))
    put(out, 0.0, np.sin(sweep(210 + 900 * (x / 0.16) ** 2)) * np.exp(-((x - 0.09) / 0.045) ** 2), 1.0)
    for i in range(3): put(out, 0.13 + 0.045 * i, bubble(420 + 130 * i, 0.06), 0.35)
    save("trick_pop", out, 0.46)

def roll():
    # Beads down a hill, one turn of it.
    out = np.zeros(int(SR * 0.42))
    for i in range(9):
        x = t(0.05); f = 560 + 70 * ((i * 5) % 4)
        put(out, 0.043 * i, (np.sin(2 * np.pi * f * x) + 0.4 * np.sin(2 * np.pi * f * 2.3 * x)) * np.exp(-x * 90), 0.6 + 0.3 * (i % 2))
    x = t(0.42); out += noise(x, 160, 700) * 0.25
    save("trick_roll", out, 0.32)

def flap():
    # A small wet fish on dry wood.
    x = t(0.13)
    out = noise(x, 500, 2600) * np.exp(-x * 60) + 0.8 * np.sin(sweep(240 - 700 * x)) * np.exp(-x * 42)
    y = t(0.05); z = np.zeros(int(SR * 0.17)); put(z, 0, out); put(z, 0.05, noise(y, 1200, 4200) * np.exp(-y * 90), 0.25)
    save("trick_flap", z, 0.42)

def whistle():
    # One second that joins up with itself: a kettle that has something to say.
    n = SR; k = np.arange(n) / SR
    out = np.zeros(n)
    for f, loud in ((1180, 1.0), (1184, 0.7), (2362, 0.30), (3541, 0.10)):
        out += loud * np.sin(2 * np.pi * f * k + 0.5 * np.sin(2 * np.pi * 7 * k))
    air = rng.normal(size=n)
    spec = np.fft.rfft(air); fr = np.fft.rfftfreq(n, 1 / SR)
    spec *= np.exp(-((fr - 1900) / 900) ** 2)
    out += 0.45 * np.fft.irfft(spec, n) / (np.std(np.fft.irfft(spec, n)) + 1e-9) * 0.5
    out = out / np.max(np.abs(out)) * 0.34
    with wave.open(str(OUT / "old_whistle.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((out * 32767).astype("<i2").tobytes())

def heave():
    # A lot of very small voices, nearly at the same time.
    out = np.zeros(int(SR * 0.62))
    for i in range(14):
        x = t(0.30); f = rng.uniform(420, 760) * (1 + 0.35 * np.sin(np.pi * x / 0.30))
        v = band(lips(f, x, 0.45), 380, 3200) * np.sin(np.pi * x / 0.30) ** 1.3
        put(out, rng.uniform(0, 0.09), v, rng.uniform(0.4, 1.0))
    x = t(0.45); put(out, 0.12, noise(x, 260, 1100) * np.sin(np.pi * x / 0.45) ** 2, 0.5)
    save("old_heave", out, 0.44)

for make in (whistle, heave, flap, puff, hiss, whizz, thump, huff, grumble, pling, peek, burst, pop, roll): make()
