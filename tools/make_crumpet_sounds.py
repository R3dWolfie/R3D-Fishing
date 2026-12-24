#!/usr/bin/env python3
"""Crumpet's voice: its tune at sunset, a yawn, chewing, a sneeze, snoring, and a small turtle.
Writes only assets/sounds/crumpet_*.wav. Needs numpy."""
import pathlib, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(61)


def t(s): return np.arange(int(SR * s)) / SR
def noise(n): return rng.uniform(-1, 1, n)


def band(x, lo, hi):
    f = np.fft.rfft(x)
    k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))


def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = min(len(x) // 4, 500)
    x[:80] *= np.linspace(0, 1, 80)
    x[-n:] *= np.linspace(1, 0, n)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def voice(f, open_):
    """A big soft throat: a few overtones that come and go with how open the mouth is."""
    phase = 2 * np.pi * np.cumsum(f) / SR
    out = np.sin(phase) + 0.42 * np.sin(2 * phase + 0.3)
    out += open_ * (0.30 * np.sin(3 * phase + 0.9) + 0.13 * np.sin(4 * phase) + 0.07 * np.sin(5 * phase + 0.5))
    return out


def glide(notes, total, soft=0.16):
    """[(start, pitch, length)] to a pitch and a loudness for every sample."""
    n = int(SR * total)
    pitch, loud = np.zeros(n), np.zeros(n)
    x = np.arange(n) / SR
    last = notes[0][1]
    pitch[:] = last
    for at, f, long in notes:
        k = np.clip((x - at) / soft, 0, 1)
        k = k * k * (3 - 2 * k)
        pitch = np.where(x >= at, last + (f - last) * k, pitch)
        last = f
        rise = np.clip((x - at) / 0.22, 0, 1) * np.clip((at + long - x) / 0.45, 0, 1)
        loud = np.maximum(loud, np.sin(rise * np.pi / 2) ** 2)
    return pitch, loud


def hum(name, notes, total):
    f, loud = glide(notes, total)
    x = t(total)
    f = f * (1 + 0.006 * np.sin(2 * np.pi * 4.1 * x) * np.clip(x - 0.6, 0, 1))
    body = voice(f, 0.45 + 0.2 * np.sin(x * 1.7)) * loud
    body += 0.35 * np.sin(np.pi * np.cumsum(f) / SR) * loud           # an octave below, in the chest
    air = band(noise(len(x)), 180, 620) * loud * 0.10
    dry = band(body + air, 60, 1500)
    # Over the water it comes back softly.
    wet = np.copy(dry)
    for wait, much in ((0.19, 0.30), (0.37, 0.20), (0.61, 0.12), (0.93, 0.07)):
        d = int(SR * wait)
        wet[d:] += dry[:-d] * much
    save(name, wet, 0.62)


# Two halves of one slow tune, in F, like somebody humming over the washing up.
F, G, A, C, D, LOW = 174.6, 196.0, 220.0, 261.6, 293.7, 130.8
hum("crumpet_hum1", [(0.05, F, 1.5), (1.55, A, 0.95), (2.45, C, 1.7), (4.25, A, 0.95), (5.15, G, 2.1)], 8.2)
hum("crumpet_hum2", [(0.05, A, 1.2), (1.25, C, 0.9), (2.15, D, 1.4), (3.60, C, 0.95), (4.50, A, 0.9), (5.35, F, 2.3)], 8.6)

x = t(3.7)
f = np.interp(x, [0, 0.5, 1.5, 2.3, 3.7], [150, 190, 232, 168, 104])
loud = np.interp(x, [0, 0.35, 1.4, 2.5, 3.7], [0, 0.55, 1.0, 0.6, 0]) ** 1.3
save("crumpet_yawn", band(voice(f, np.interp(x, [0, 1.3, 3], [0.2, 1.3, 0.2])) * loud + band(noise(len(x)), 300, 1500) * loud * 0.35, 80, 1900), 0.50)

# One slow munch: a wet crunch and the jaw closing.
x = t(0.62)
crunch = np.zeros(len(x))
for i in range(15):
    at = int(SR * rng.uniform(0.02, 0.24))
    y = t(rng.uniform(0.012, 0.045))
    crunch[at:at + len(y)] += band(noise(len(y)), 500, rng.uniform(1700, 3600)) * np.exp(-y / 0.012) * rng.uniform(0.4, 1)
jaw = np.sin(2 * np.pi * np.cumsum(np.geomspace(150, 88, len(x))) / SR) * np.exp(-((x - 0.20) / 0.09) ** 2) * 0.5
smack = band(noise(len(x)), 240, 1100) * np.exp(-((x - 0.40) / 0.045) ** 2) * 0.42
save("crumpet_chew", crunch + jaw + smack, 0.52)

# Ah, ah, tchoo: two breaths in and a big soft puff.
x = t(1.85)
breath = band(noise(len(x)), 420, 1900)
draw = 0.30 * np.exp(-((x - 0.22) / 0.12) ** 2) + 0.50 * np.exp(-((x - 0.66) / 0.16) ** 2)
puff = np.where(x > 0.95, np.exp(-(x - 0.95) / 0.17) * np.minimum(1, (x - 0.95) / 0.012), 0)
f = np.interp(x, [0, 0.8, 0.95, 1.1, 1.85], [210, 300, 340, 165, 110])
save("crumpet_sneeze", breath * draw * 0.8 + band(noise(len(x)), 260, 3000) * puff + voice(f, 1.0) * (draw * 0.35 + puff * 0.55), 0.62)

x = t(3.3)
f = np.interp(x, [0, 1.3, 1.7, 3.3], [68, 82, 78, 60])
shape = np.exp(-((x - 0.95) / 0.5) ** 2) + 0.55 * np.exp(-((x - 2.35) / 0.42) ** 2)
purr = 0.62 + 0.38 * np.sin(2 * np.pi * 17 * x)
save("crumpet_snore", band((voice(f, 0.7) * purr + band(noise(len(x)), 150, 700) * 0.7) * shape, 50, 900), 0.42)

# A small one, glad: two round peeps.
x = t(0.55)
peep = np.zeros(len(x))
for at, a, b in ((0.0, 620, 880), (0.20, 740, 1040)):
    y = t(0.17)
    k = int(at * SR)
    tone = np.sin(2 * np.pi * np.cumsum(np.geomspace(a, b, len(y))) / SR)
    peep[k:k + len(y)] += (tone + 0.25 * np.sin(4 * np.pi * np.cumsum(np.geomspace(a, b, len(y))) / SR)) * np.sin(np.pi * y / 0.17) ** 1.4
save("crumpet_small", peep, 0.40)
