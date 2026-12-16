#!/usr/bin/env python3
"""Makes every sound in assets/sounds from scratch. Needs numpy."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(3)

def t(s): return np.arange(int(SR * s)) / SR
def env(x, attack, decay): return np.minimum(1, x / max(attack, 1e-4)) * np.exp(-x / decay)
def sweep(x, f0, f1): return np.sin(2 * np.pi * np.cumsum(np.geomspace(f0, f1, len(x))) / SR)
def noise(n): return rng.uniform(-1, 1, n)
def band(x, lo, hi, loop=False):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def norm(x, peak=0.8): return x / (np.max(np.abs(x)) + 1e-9) * peak
def save(name, x, peak=0.8, fade=True):
    x = norm(x, peak)
    if fade:
        n = min(len(x) // 4, 400); x[-n:] *= np.linspace(1, 0, n)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

OUT.mkdir(parents=True, exist_ok=True)
x = t(0.05); save("click", np.sign(np.sin(2 * np.pi * 900 * x)) * np.exp(-x / 0.01), 0.4)
x = t(0.04); save("tick", sweep(x, 1900, 1200) * np.exp(-x / 0.008), 0.5)
x = t(0.035); save("reel", band(noise(len(x)), 1500, 6000) * np.exp(-x / 0.006) + 0.5 * sweep(x, 2400, 1800) * np.exp(-x / 0.006), 0.6)
x = t(0.09); save("step", band(noise(len(x)), 120, 900) * env(x, 0.004, 0.02), 0.7)
x = t(0.35); save("cast", band(noise(len(x)), 700, 4500) * np.sin(np.pi * x / 0.35) ** 2, 0.5)
x = t(0.3); save("plop", sweep(x, 260, 900) * env(x, 0.004, 0.05) + 0.4 * band(noise(len(x)), 500, 4000) * env(x, 0.004, 0.06), 0.7)
x = t(0.9); save("splash", band(noise(len(x)), 350, 5500) * env(x, 0.01, 0.2) + 0.5 * sweep(x, 180, 60) * env(x, 0.005, 0.1), 0.8)
x = t(0.35); save("bite", sweep(x, 520, 190) * env(x, 0.002, 0.08) + 0.7 * band(noise(len(x)), 300, 3500) * env(x, 0.002, 0.07) + 0.5 * np.sign(np.sin(2 * np.pi * 1250 * x)) * np.exp(-x / 0.03), 0.85)
x = t(0.35); save("creak", np.sign(np.sin(2 * np.pi * np.cumsum(70 + 60 * x / 0.35) / SR)) * band(noise(len(x)), 300, 2600) * np.sin(np.pi * x / 0.35), 0.6)
x = t(0.4); save("snap", band(noise(len(x)), 900, 9000) * np.exp(-x / 0.02) + 0.6 * sweep(x, 2600, 300) * np.exp(-x / 0.06), 0.9)
x = t(0.7); save("gasp", band(noise(len(x)), 600, 3800) * np.sin(np.pi * np.minimum(x / 0.5, 1)) ** 1.5, 0.5)
def notes(seq, step, length):
    y = np.zeros(int(SR * (step * len(seq) + length)))
    for i, f in enumerate(seq):
        x = t(length); s = int(i * step * SR)
        y[s:s + len(x)] += (np.sin(2 * np.pi * f * x) + 0.35 * np.sign(np.sin(2 * np.pi * f * x)) + 0.2 * np.sin(4 * np.pi * f * x)) * env(x, 0.004, length / 4)
    return y
save("jingle", notes([523.3, 659.3, 784.0, 1046.5], 0.09, 0.5), 0.6)
save("coin", notes([987.8, 1318.5], 0.07, 0.35), 0.5)
x = t(0.45); save("chomp", band(noise(len(x)), 60, 1400) * env(x, 0.002, 0.06) + sweep(x, 130, 38) * env(x, 0.002, 0.12) + np.roll(band(noise(len(x)), 900, 5000) * env(x, 0.001, 0.02), int(0.09 * SR)), 0.95)
x = t(3.4)
f = 46 + 22 * np.sin(np.pi * x / 3.4) + 5 * np.sin(2 * np.pi * 5.5 * x)
p = 2 * np.pi * np.cumsum(f) / SR
r = np.tanh(3 * (np.sin(p) + 0.6 * np.sin(2.02 * p) + 0.4 * np.sin(3.01 * p))) + 0.9 * band(noise(len(x)), 70, 700) * (0.5 + 0.5 * np.sin(2 * np.pi * 23 * x))
save("roar", r * np.sin(np.pi * np.minimum(1, x / 3.4) ** 0.6) ** 1.3, 0.95)

x = t(0.22); save("chop", band(noise(len(x)), 250, 2200) * env(x, 0.001, 0.035) + 0.9 * sweep(x, 330, 140) * env(x, 0.001, 0.05), 0.85)
x = t(0.3); save("clink", (np.sin(2 * np.pi * 2350 * x) + 0.6 * np.sin(2 * np.pi * 3720 * x)) * np.exp(-x / 0.05) + band(noise(len(x)), 600, 5000) * np.exp(-x / 0.02), 0.6)
x = t(0.7); g = band(noise(len(x)), 150, 2600) * np.exp(-x / 0.16)
for s0 in (0.07, 0.14, 0.2, 0.29, 0.38):
    n0 = int(s0 * SR); b = t(0.06); g[n0:n0 + len(b)] += band(noise(len(b)), 200, 1800) * np.exp(-b / 0.018) * rng.uniform(0.5, 1.0)
save("crumble", g, 0.8)
x = t(1.7); g = band(noise(len(x)), 180, 1500) * np.clip((x - 0.15) / 1.0, 0, 1) ** 2 * (x < 1.2) * 0.35 + np.sign(np.sin(2 * np.pi * np.cumsum(38 + 20 * x) / SR)) * band(noise(len(x)), 200, 1800) * (x < 1.0) * 0.5
n0 = int(1.15 * SR); b = t(0.5); g[n0:n0 + len(b)] += 1.3 * sweep(b, 120, 40) * env(b, 0.002, 0.12) + band(noise(len(b)), 200, 3000) * env(b, 0.002, 0.14)
save("treefall", g, 0.9)
g = np.zeros(int(SR * 0.36))
for s0 in (0.0, 0.13):
    b = t(0.18); n0 = int(s0 * SR); g[n0:n0 + len(b)] += (0.8 * sweep(b, 420, 210) + 0.5 * np.sin(2 * np.pi * 1500 * b) * np.exp(-b / 0.01)) * env(b, 0.001, 0.04) + band(noise(len(b)), 400, 3000) * env(b, 0.001, 0.02)
save("build", g, 0.85)
x = t(0.5); save("door", np.sign(np.sin(2 * np.pi * np.cumsum(95 + 70 * np.sin(2 * np.pi * 1.6 * x)) / SR)) * band(noise(len(x)), 300, 2400) * np.sin(np.pi * x / 0.5) * 0.5 + np.roll(sweep(x, 190, 80) * env(x, 0.001, 0.04), int(0.38 * SR)), 0.6)
x = t(0.5); save("drip", sweep(x, 700, 1500) * env(x, 0.002, 0.03) + 0.35 * np.roll(sweep(x, 700, 1500) * env(x, 0.002, 0.03), int(0.13 * SR)) + 0.15 * np.roll(sweep(x, 700, 1500) * env(x, 0.002, 0.03), int(0.27 * SR)), 0.35)
x = t(0.5); save("eat", band(noise(len(x)), 500, 3600) * (np.exp(-(x % 0.16) / 0.03)), 0.6)
save("pickup", notes([659.3, 880.0], 0.05, 0.18), 0.4)
x = t(0.9); save("pour", band(noise(len(x)), 700, 5200) * np.sin(np.pi * x / 0.9) * (0.6 + 0.4 * np.sin(2 * np.pi * 17 * x)), 0.5)
x = t(1.5); save("saw", (np.tanh(2 * np.sin(2 * np.pi * np.cumsum(330 + 60 * np.sin(np.pi * x / 1.5)) / SR)) * 0.35 + band(noise(len(x)), 1200, 7000) * 0.8) * np.sin(np.pi * x / 1.5) ** 0.6, 0.6)

# Loops: band() works on the whole circle, so the ends already meet.
n = SR * 8; x = np.arange(n) / SR
swell = 0.45 + 0.35 * np.sin(2 * np.pi * x / 4) + 0.2 * np.sin(2 * np.pi * x * 3 / 8 + 1)
save("waves", band(noise(n), 250, 2600) * swell, 0.6, fade=False)
drone = sum(a * np.sin(2 * np.pi * f * x + 1.5 * np.sin(2 * np.pi * x * m / 8)) for f, a, m in [(41.25, 1, 1), (55, 0.6, 2), (61.875, 0.45, 1), (110, 0.15, 3)])
bubbles = np.zeros(n)
for _ in range(14):
    b = t(rng.uniform(0.04, 0.1)); s = rng.integers(0, n - len(b)); f0 = rng.uniform(300, 700)
    bubbles[s:s + len(b)] += sweep(b, f0, f0 * 2) * np.sin(np.pi * np.linspace(0, 1, len(b))) * rng.uniform(0.1, 0.35)
save("deep", norm(drone) + 0.5 * norm(band(noise(n), 40, 260)) + bubbles, 0.7, fade=False)
n = SR; x = np.arange(n) / SR
beat = sweep(x, 75, 38) * env(x, 0.004, 0.07)
save("heart", beat + 0.7 * np.roll(beat, int(0.28 * SR)), 0.9, fade=False)
