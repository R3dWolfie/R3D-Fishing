#!/usr/bin/env python3
"""The sounds of one night: two purrs, a fan that opens, a breath, and all the water: far rumbling,
the sea bursting open, water that thunders down, air rushing by overhead, something enormous that
hits the water flat, a wave over the planks, the last drops. Needs numpy. Writes only its own
files, assets/sounds/great_*.wav. Those that go on and on run round without a seam."""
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

    waters()


def fall(n, f0, f1, over, k=2.0):
    """A low tone that sinks: the thump of something very heavy."""
    x = np.arange(n) / RATE
    hz = f1 + (f0 - f1) * np.exp(-x * k / over)
    return np.sin(2 * np.pi * np.cumsum(hz) / RATE)


def drops(n, many, first, last, low, high, loud=1.0):
    """Single drops falling into water, each one a little chirp."""
    out = np.zeros(n)
    for _ in range(many):
        at = first + (last - first) * rng.random()
        hz = low * (high / low) ** rng.random()
        long = int(RATE * (0.03 + 0.05 * rng.random()))
        i = int(at * RATE)
        if i + long >= n:
            continue
        x = np.arange(long) / RATE
        out[i:i + long] += np.sin(2 * np.pi * (hz * x + hz * 5.0 * x * x)) * np.exp(-x * 60) * np.minimum(1, x * 900) * rng.random() ** 2
    return out * loud


def end(n, seconds):
    """Down to nothing at the end, never cut off."""
    x = np.arange(n) / RATE
    return np.clip((n / RATE - x) / seconds, 0, 1) ** 1.5


def waters():
    # Far off and coming nearer: more felt than heard, with stones rolling in it.
    n = int(8.0 * RATE)
    beat = 1 + 0.30 * slow(n, [(5, 1.0, 0.1), (13, 0.7, 0.6), (31, 0.4, 0.3)])
    save("great_rumble", (hiss(n, 24, 75, -0.3) + 0.55 * hiss(n, 70, 190, -0.6) + 0.22 * hiss(n, 190, 620, -0.8) * (1 + 0.5 * slow(n, [(23, 1.0, 0.0), (41, 0.6, 0.4)]))) * beat, 0.22)

    # The sea bursts open: a blow, then a wall of water going up, then it comes down again.
    n = int(8.0 * RATE)
    x = np.arange(n) / RATE
    hit = np.minimum(1, x / 0.004)
    blow = fall(n, 92, 27, 0.5) * np.exp(-x * 2.3) * 1.5 + hiss(n, 30, 130, -0.3, False) * np.exp(-x * 1.7) * 1.1
    up = hiss(n, 160, 5200, -0.42, False) * (np.exp(-x * 1.15) * 0.95 + 0.30 * np.exp(-((x - 0.9) / 0.7) ** 2))
    down = hiss(n, 110, 2400, -0.62, False) * np.exp(-((x - 3.3) / 1.35) ** 2) * 0.72
    save("great_burst", (blow + up + down + drops(n, 420, 1.6, 7.0, 380, 1900, 0.30)) * hit * end(n, 2.2), 0.20)

    # Water thundering down for as long as she goes through the surface.
    n = int(6.0 * RATE)
    roll = 1 + 0.22 * slow(n, [(3, 1.0, 0.2), (7, 0.8, 0.5), (17, 0.6, 0.1), (29, 0.5, 0.7)])
    save("great_thunder", (hiss(n, 45, 260, -0.35) + 0.62 * hiss(n, 260, 1500, -0.55) + 0.26 * hiss(n, 1500, 6000, -0.6)) * roll, 0.20)

    # Air: something the size of a street going by overhead, stripe after stripe.
    n = int(6.4 * RATE)
    beats = 16
    gust = 1 + 0.42 * slow(n, [(beats, 1.0, 0.0), (beats * 2, 0.35, 0.2)]) + 0.18 * slow(n, [(3, 1.0, 0.4), (5, 0.7, 0.1)])
    save("great_rush", (hiss(n, 60, 330, -0.4) + 0.50 * hiss(n, 330, 1100, -0.7) * gust + 0.12 * hiss(n, 1100, 3600, -0.8)) * gust, 0.17)

    # The tail, flat on the water: a crack like a big sail, the blow under it, and the sea falling back.
    n = int(8.0 * RATE)
    x = np.arange(n) / RATE
    crack = hiss(n, 500, 7000, -0.25, False) * np.exp(-x * 26) * 1.6 + hiss(n, 180, 1800, -0.4, False) * np.exp(-x * 8) * 1.4
    blow = fall(n, 120, 24, 0.42) * np.exp(-x * 1.9) * 1.9 + hiss(n, 28, 110, -0.2, False) * np.exp(-x * 1.4) * 1.0
    back = hiss(n, 130, 3800, -0.52, False) * (0.75 * np.exp(-((x - 0.55) / 0.55) ** 2) + 0.55 * np.exp(-((x - 2.9) / 1.5) ** 2))
    save("great_slap", (crack + blow + back + drops(n, 380, 1.4, 7.0, 420, 2100, 0.30)) * np.minimum(1, x / 0.002) * end(n, 2.4), 0.20)

    # A wave comes in over the planks, runs through between them and off again.
    n = int(8.0 * RATE)
    x = np.arange(n) / RATE
    come = np.exp(-((x - 2.1) / np.where(x < 2.1, 1.1, 1.5)) ** 2)
    away = np.exp(-((x - 4.9) / 1.5) ** 2)
    wash = hiss(n, 120, 1500, -0.55, False) * (come + 0.45 * away) + 0.50 * hiss(n, 1300, 6200, -0.6, False) * (come ** 1.6 + 0.60 * away)
    gurgle = hiss(n, 240, 760, -0.5, False) * away * (0.5 + 0.5 * np.sin(2 * np.pi * (5.0 * x + 1.2 * np.sin(2 * np.pi * 0.9 * x)))) * 0.5
    save("great_water", (wash + gurgle + drops(n, 300, 3.6, 7.6, 500, 2300, 0.42)) * np.minimum(1, x / 0.3) * end(n, 1.6), 0.15)

    # Everything drips for a while.
    n = int(9.0 * RATE)
    x = np.arange(n) / RATE
    sparse = drops(n, 150, 0.1, 5.0, 620, 2600) + drops(n, 60, 3.0, 8.6, 620, 2400)
    save("great_drips", sparse * end(n, 1.0) + 0.012 * hiss(n, 300, 2500, -0.6, False) * np.exp(-x * 0.5), 0.030)


if __name__ == "__main__":
    main()
