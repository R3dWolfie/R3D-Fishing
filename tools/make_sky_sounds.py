#!/usr/bin/env python3
"""Makes the sounds of the hot air balloon: the flame, air let out of the cloth, wicker that
creaks and a sandbag that lands softly, and of a star picture that is found. Needs numpy.
Writes only its own files, assets/sounds/balloon_*.wav and star_join.wav."""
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

def burn():
    # A warm, low rush that swells and lets go. They overlap, so holding the handle is one long breath.
    x = t(1.25)
    swell = np.sin(np.pi * np.clip(x / 1.25, 0, 1)) ** 0.8
    flutter = 1 + 0.25 * band(rng.normal(size=len(x)), 2, 17) / 0.05 * 0.2
    y = (noise(x, 60, 420) * 1.0 + noise(x, 300, 1300) * 0.30) * swell * np.clip(flutter, 0.5, 1.6)
    y += 0.10 * np.sin(2 * np.pi * 74 * x + 1.5 * np.sin(2 * np.pi * 3 * x)) * swell * np.max(np.abs(y))
    save("balloon_burn", y, 0.50)

def vent():
    # Warm air goes out of the top: a long soft sigh.
    x = t(1.5)
    y = noise(x, 500, 2300) * np.sin(np.pi * x / 1.5) ** 1.4 * (0.85 + 0.15 * np.sin(2 * np.pi * 5 * x))
    save("balloon_vent", y, 0.32)

def creak():
    # Wicker: a handful of dry little ticks that run into each other, and a rope that takes the weight.
    out = np.zeros(int(SR * 0.75))
    at = 0.02
    for i in range(13):
        y = t(0.035); f = rng.uniform(520, 1250)
        put(out, at, np.sin(2 * np.pi * f * y) * np.exp(-y * 170) + 0.5 * noise(y, 700, 2600) * np.exp(-y * 210), rng.uniform(0.4, 1.0) * np.sin(np.pi * (i + 1) / 14))
        at += rng.uniform(0.018, 0.062)
    y = t(0.45)
    put(out, 0.08, band(np.sign(np.sin(2 * np.pi * (58 + 22 * np.sin(np.pi * y / 0.45)) * y)), 240, 760) * np.sin(np.pi * y / 0.45) ** 2, 0.30)
    save("balloon_creak", out, 0.42)

def poof():
    # A small sack of sand on something soft, and the grains after it.
    out = np.zeros(int(SR * 0.7))
    x = t(0.22)
    put(out, 0.0, np.sin(2 * np.pi * (96 - 130 * x) * x) * np.exp(-x * 24), 1.0)
    put(out, 0.0, noise(x, 120, 900) * np.exp(-x * 26), 0.65)
    x = t(0.62)
    put(out, 0.05, noise(x, 1300, 5200) * np.exp(-x * 7.5) * (0.6 + 0.4 * np.abs(noise(x, 20, 90)) / 0.1), 0.16)
    save("balloon_poof", out, 0.55)

def join():
    # Six small glasses, one after the other, that ring on together.
    out = np.zeros(int(SR * 2.4))
    for i, f in enumerate([523.25, 659.25, 783.99, 987.77, 1174.66, 1567.98]):
        x = t(1.7)
        ring = np.sin(2 * np.pi * f * x) + 0.28 * np.sin(2 * np.pi * f * 2.76 * x) * np.exp(-x * 5) + 0.12 * np.sin(2 * np.pi * f * 5.4 * x) * np.exp(-x * 12)
        put(out, 0.02 + 0.17 * i, ring * np.exp(-x * (2.6 + 0.2 * i)) * np.minimum(1, x / 0.006), 0.8 - 0.07 * i)
    save("star_join", out, 0.40)

if __name__ == "__main__":
    burn(); vent(); creak(); poof(); join()
    print("ok")
