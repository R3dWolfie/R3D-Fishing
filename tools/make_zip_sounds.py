#!/usr/bin/env python3
"""Makes the sounds of the zip line: a wheel that runs along a rope with the wind in it, and the
click of the handle. Needs numpy. Writes only assets/sounds/zip_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(97)

def t(s): return np.arange(int(SR * s)) / SR
def noise(n, lo, hi):
    f = np.fft.rfft(rng.normal(size=n)); k = np.fft.rfftfreq(n, 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, n)
def save(name, x, peak, ends=True):
    x = x - np.mean(x); x = x / (np.max(np.abs(x)) + 1e-9) * peak
    if ends:
        n = min(len(x) // 4, 500); x[-n:] *= np.linspace(1, 0, n); x[:60] *= np.linspace(0, 1, 60)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def whirr():
    # Goes round. Whole turns of everything fit into it, so the seam can't be heard; the wind is
    # mixed over it.
    long = 2.0; n = int(SR * long); x = np.arange(n) / SR
    y = np.zeros(n)
    for f, a in ((148, 1.0), (296, 0.55), (444, 0.38), (592, 0.20), (888, 0.12)):
        y += a * np.sin(2 * np.pi * f * x + 0.5 * np.sin(2 * np.pi * 12 * x) + 0.25 * np.sin(2 * np.pi * 3 * x))
    # The strands of the rope under the wheel: a soft purr.
    y *= 0.72 + 0.28 * np.sin(2 * np.pi * 37 * x) * (0.7 + 0.3 * np.sin(2 * np.pi * 2 * x))
    over = int(SR * 0.4); w = noise(n + over, 280, 1500) * 2.4
    k = np.linspace(0, 1, over); w[:over] = w[:over] * np.sqrt(k) + w[n:n + over] * np.sqrt(1 - k)
    h = noise(n + over, 1500, 5200); h[:over] = h[:over] * np.sqrt(k) + h[n:n + over] * np.sqrt(1 - k)
    out = 0.34 * y / np.std(y) + 0.62 * w[:n] / np.std(w) * (0.8 + 0.2 * np.sin(2 * np.pi * x)) + 0.12 * h[:n] / np.std(h)
    save("zip_whirr", out, 0.42, ends=False)

def click():
    out = np.zeros(int(SR * 0.34))
    for at, f, a in ((0.0, 1240, 0.7), (0.055, 860, 1.0)):
        x = t(0.16); y = (np.sin(2 * np.pi * f * x) + 0.5 * np.sin(2 * np.pi * f * 2.41 * x)) * np.exp(-x * 48) + 0.6 * np.sin(2 * np.pi * 175 * x) * np.exp(-x * 34)
        i = int(SR * at); out[i:i + len(y)] += a * y
    save("zip_click", out, 0.42)

whirr(); click()
bad = []
for f in sorted(OUT.glob("zip_*.wav")):
    with wave.open(str(f)) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32767
    print(f"{f.name}  {len(x) / SR:.2f} s  peak {np.max(np.abs(x)):.2f}  mean {np.mean(x):.4f}")
    if np.max(np.abs(x)) > 0.7 or abs(np.mean(x)) > 0.01: bad.append(f.name)
print("RESULT ok" if not bad else "RESULT bad %s" % bad)
