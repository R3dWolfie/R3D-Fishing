#!/usr/bin/env python3
"""Makes the sounds of the days that are different (src/surprises): a dull thud and a long rush of
water, both from very far out, a small whale and a big one. Needs numpy. Writes only assets/sounds/odd_*.wav."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(83)

def t(s): return np.arange(int(SR * s)) / SR
def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def noise(n, lo, hi): return band(rng.normal(size=n), lo, hi)
def save(name, x, peak):
    x = x - np.mean(x); x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = SR // 4; x[-n:] *= np.linspace(1, 0, n); x[:200] *= np.linspace(0, 1, 200)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def far(x, seconds):
    # Over all that water only the low part arrives, and it comes back from everywhere.
    n = int(SR * seconds); tail = noise(n, 40, 420) * np.exp(-np.arange(n) / SR * 3.0 / seconds)
    size = len(x) + n; wet = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(tail, size), size)
    out = np.zeros(size); out[:len(x)] = x
    return out / np.max(np.abs(out)) * 0.55 + wet / np.max(np.abs(wet)) * 0.6

def thud():
    # Something heavy has been set down, once.
    x = t(1.4)
    y = np.sin(2 * np.pi * (52 - 9 * x) * x) * np.exp(-x * 4.2) * np.minimum(1, x / 0.012)
    y += 0.35 * np.sin(2 * np.pi * 96 * x) * np.exp(-x * 9.0) * np.minimum(1, x / 0.006)
    y += 0.25 * noise(len(x), 60, 260) * np.exp(-x * 7.0)
    save("odd_thud", far(y, 3.0), 0.62)

def rush():
    # A long rush of water that swells and goes.
    x = t(7.0)
    swell = np.sin(np.pi * np.clip(x / 7.0, 0, 1)) ** 1.6
    y = noise(len(x), 70, 520) * swell * (0.8 + 0.2 * np.sin(2 * np.pi * 0.7 * x + 1.0))
    y += 0.35 * noise(len(x), 300, 1300) * swell ** 2
    save("odd_rush", far(y, 2.2), 0.50)

def call(name, seconds, low, high, wobble, breath, seed, peak):
    # A voice that slides up and down again, a little hoarse.
    r = np.random.default_rng(seed); x = t(seconds); k = x / seconds
    f = low + (high - low) * np.sin(np.pi * np.clip(k * 1.15, 0, 1)) ** 1.4 + wobble * np.sin(2 * np.pi * 5.2 * x) * k
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = np.sin(ph) + 0.38 * np.sin(2 * ph + 0.4) + 0.14 * np.sin(3 * ph) + 0.05 * np.sin(5 * ph)
    env = np.minimum(1, x / 0.07) * np.minimum(1, (seconds - x) / (seconds * 0.35)) ** 1.2
    y = y * env + breath * band(r.normal(size=len(x)), low * 0.8, high * 3) * env
    n = int(SR * 0.7); tail = band(r.normal(size=n), 120, 1800) * np.exp(-np.arange(n) / SR * 6)
    size = len(y) + n; wet = np.fft.irfft(np.fft.rfft(y, size) * np.fft.rfft(tail, size), size)
    out = np.zeros(size); out[:len(y)] = y
    save(name, out + wet / np.max(np.abs(wet)) * 0.35, peak)

if __name__ == "__main__":
    thud(); rush()
    call("odd_calf", 1.0, 260, 470, 14, 0.10, 5, 0.5)
    call("odd_mother", 3.4, 74, 132, 4, 0.16, 6, 0.6)
