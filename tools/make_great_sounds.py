#!/usr/bin/env python3
"""Five sounds that belong together: two purrs, a fan that opens, a breath, water. Needs numpy.
Writes only these five files. The purrs run round without a seam."""
from pathlib import Path
import wave

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "assets" / "sounds"
rng = np.random.default_rng(1500)


def save(name, sound, loud, peak=0.89):
    """`loud` is how strong it is on average, and no peak goes over `peak`."""
    sound = sound / np.sqrt(np.mean(sound ** 2)) * loud
    top = np.max(np.abs(sound))
    if top > peak:                                  # softly, not cut off
        sound = np.tanh(sound / peak * 1.1) * peak / np.tanh(max(top / peak, 1.0) * 1.1)
    data = np.clip(sound, -peak, peak)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((data * 32767).astype("<i2").tobytes())
    print("%-14s %5.1f s  average %.3f  top %.3f" % (name, len(data) / RATE, np.sqrt(np.mean(data ** 2)), np.max(np.abs(data))))


def hiss(n, low, high, tilt=0.0, around=True):
    """Noise between two pitches. Made in the spectrum, so it has no seam."""
    f = np.fft.rfftfreq(n, 1 / RATE)
    shape = np.exp(-(np.maximum(low - f, 0) / (low * 0.25 + 4)) ** 2) * np.exp(-(np.maximum(f - high, 0) / (high * 0.3)) ** 2) * np.maximum(f, 20.0) ** tilt
    spectrum = shape * np.exp(2j * np.pi * rng.random(len(f)))
    out = np.fft.irfft(spectrum, n)
    return out / np.std(out)


def slow(n, waves):
    """A slow up and down that ends where it began: [times round, how much, where it starts]."""
    x = np.arange(n) / n
    return sum(a * np.sin(2 * np.pi * (k * x + p)) for k, a, p in waves)


def purr(seconds, beats, body, breath_every, seed):
    """`beats` small pushes a second, each one a low thump with overtones. In is lighter than out."""
    n = int(seconds * RATE)
    x = np.arange(n) / RATE
    rounds = round(seconds / breath_every)
    turn = (x * rounds / seconds) % 1.0
    out_breath = 0.5 - 0.5 * np.tanh(np.sin(2 * np.pi * turn) * 3.0)
    rate = beats * (1.0 + 0.10 * (out_breath - 0.5))
    phase = np.cumsum(rate) / RATE
    phase *= round(phase[-1]) / phase[-1]            # a whole number of beats
    beat = phase % 1.0
    push = np.exp(-beat * 5.0) * (1 - np.exp(-beat * 60.0))
    sound = np.zeros(n)
    for k, (hz, level) in enumerate(body):
        whole = round(hz * seconds) / seconds
        wobble = 1.0 + 0.25 * slow(n, [(rounds * (k % 3 + 1), 1.0, k * 0.37)])
        sound += level * np.sin(2 * np.pi * whole * x + 1.3 * push + k * 1.7) * wobble
    grain = hiss(n, 90, 900, -0.7) * 0.20 + hiss(n, 700, 2600, -0.5) * 0.035
    level = (0.35 + 0.65 * push) * (0.62 + 0.38 * out_breath)
    dip = 1.0 - 0.75 * np.exp(-((np.minimum(turn, 1 - turn)) / 0.030) ** 2) - 0.55 * np.exp(-((turn - 0.5) / 0.026) ** 2)
    return (sound * (0.55 + 0.45 * push) + grain * push * 2.2) * level * dip


def main():
    # So low that it's felt, with overtones up to 400 Hz for small speakers.
    save("great_purr", purr(16.0, 15.5, [(31, 0.75), (46.5, 1.0), (62, 0.85), (93, 0.62), (124, 0.48), (186, 0.48), (248, 0.38), (341, 0.27), (465, 0.13)], 8.0, 1), 0.23)
    three = sum(np.roll(purr(12.0, b, [(h, 1.0), (h * 2, 0.7), (h * 3.02, 0.45), (h * 4.98, 0.22), (h * 7.1, 0.1)], every, 2) * g, int(s * RATE)) for b, h, every, g, s in ((24.0, 92, 2.4, 1.0, 0.0), (26.5, 107, 3.0, 0.85, 0.9), (23.0, 81, 2.0, 0.8, 1.7)))
    save("great_small", three, 0.17)

    # The fan: one ray after the other clicks out softly, over the rush of a very big cloth.
    n = int(9.0 * RATE)
    x = np.arange(n) / RATE
    open_ = np.clip(x / 7.6, 0, 1)
    rush = np.sin(np.pi * np.clip(x / 8.6, 0, 1) ** 0.72) ** 1.4
    cloth = hiss(n, 120, 1500, -0.75) * rush + hiss(n, 900, 4200, -0.6) * rush * 0.22 * (1 + 0.6 * np.sin(2 * np.pi * (3.0 * x + 1.4 * open_)))
    ticks = np.zeros(n)
    for i in range(46):
        at = 0.35 + 6.9 * (i / 45) ** 0.86 + rng.normal(0, 0.03)
        since = x - at
        on = since > 0
        hz = 190 + 220 * rng.random() + 90 * np.sin(i)
        ticks[on] += np.exp(-since[on] * 24) * (np.sin(2 * np.pi * hz * since[on]) + 0.5 * hiss(int(on.sum()), 300, 2400, -0.4)) * (0.5 + 0.5 * rng.random())
    save("great_rustle", (cloth * 0.55 + ticks * 0.75) * np.minimum(1, (9.0 - x) / 0.6), 0.12)

    # A breath: out, for a long time. Low and round, no hissing.
    n = int(7.5 * RATE)
    x = np.arange(n) / RATE
    out = np.clip(x / 0.9, 0, 1) ** 1.5 * np.exp(-np.maximum(x - 1.6, 0) * 0.62)
    air = hiss(n, 70, 520, -0.8) + 0.30 * hiss(n, 400, 1700, -0.9) * np.exp(-np.maximum(x - 1.0, 0) * 0.5)
    hum = np.sin(2 * np.pi * (52 * x - 1.5 * x * x)) * 0.42 + np.sin(2 * np.pi * (104 * x - 3.0 * x * x)) * 0.22
    save("great_breath", (air + hum) * out * np.minimum(1, (7.5 - x) / 1.2), 0.15)

    # Water: runs over stones, comes nearer and goes.
    n = int(10.0 * RATE)
    x = np.arange(n) / RATE
    swell = np.exp(-((x - 3.4) / 2.0) ** 2) + 0.55 * np.exp(-((x - 6.6) / 1.9) ** 2)
    water = hiss(n, 140, 1300, -0.6) + 0.45 * hiss(n, 1100, 5200, -0.7) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.9 * x))
    drops = np.zeros(n)
    for _ in range(170):
        at = 1.0 + 8.0 * rng.random()
        since = x - at
        on = (since > 0) & (since < 0.09)
        hz = 420 + 900 * rng.random()
        drops[on] += np.sin(2 * np.pi * (hz * since[on] + 2600 * since[on] ** 2)) * np.exp(-since[on] * 60) * rng.random()
    save("great_water", (water * swell + drops * 0.5 * (0.3 + swell)) * np.minimum(1, x / 0.4) * np.minimum(1, (10.0 - x) / 1.2), 0.13)


if __name__ == "__main__":
    main()
