#!/usr/bin/env python3
"""Make the voices from scratch. Needs numpy.

People babble: one little syllable per letter. Animals say what that animal says, one call
per word: a short, a middle and a long one, three of each. Then eight scraps of it for the
keys, and one for taking a letter back. src/talk.gd knows the same layout.
"""
from pathlib import Path
import sys
import wave

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "assets" / "sounds" / "talk"
# Seconds each clip gets in the file. What's left over is silence, and the game cuts it off.
SHORT, MIDDLE, LONG, KEY = 0.30, 0.56, 0.92, 0.16
TAKES = 3
KEYS = 8
TURNS = (1.0, 1.09, 0.93)                       # how high each take is
STEPS = (1.0, 1.12, 0.94, 1.06, 1.19, 0.89, 1.03, 0.97)


# The mouth and the throat

def line(points, n, log=False):
    """Smooth path through [(0..1, value), ...]."""
    at, value = zip(*points) if isinstance(points, (list, tuple)) else ((0, 1), (points, points))
    value = np.log(value) if log else np.asarray(value, float)
    x = np.linspace(0, 1, n)
    path = np.interp(x, at, value)
    soft = max(3, int(0.012 * RATE)) | 1
    path = np.convolve(np.pad(path, soft // 2, mode="edge"), np.hanning(soft + 2)[1:-1] / np.hanning(soft + 2).sum(), "valid")
    return np.exp(path) if log else path


def throat(hz, formants, widths, mouth):
    """How loud each frequency comes out: a few resonances in a row, and lips that close."""
    gain = np.ones(np.broadcast_shapes(hz.shape, formants[0].shape))
    for center, width in zip(formants, widths):
        gain = gain * center**2 / np.sqrt((center**2 - hz**2)**2 + (hz * width)**2)
    closed = 250 + 9000 * mouth**1.6
    return gain * (0.25 + 0.75 * mouth) / (1 + (hz / closed)**2)


def wander(rng, n, hz):
    """Slow random drift, about -1 to 1."""
    knots = max(4, int(n / RATE * hz) + 3)
    return np.interp(np.linspace(0, knots - 1, n), np.arange(knots), rng.normal(size=knots)) * 0.6


def breath(rng, n, formants, widths, mouth):
    """Noise through the same mouth."""
    size, hop = 256, 64
    window = np.hanning(size)
    noise = np.concatenate([rng.normal(size=n), np.zeros(size * 2)])
    out, weight = np.zeros(n + size * 2), np.zeros(n + size * 2) + 1e-6
    hz = np.fft.rfftfreq(size, 1 / RATE)
    for start in range(0, n, hop):
        shape = throat(hz, [np.asarray(f[start]) for f in formants], widths, mouth[start])
        bit = np.fft.irfft(np.fft.rfft(noise[start:start + size] * window) * shape, size) * window
        out[start:start + size] += bit
        weight[start:start + size] += window**2
    return (out / weight)[:n]


def call(rng, seconds, pitch, vowel, mouth=1.0, loud=1.0, tilt=1.0, air=0.05, rough=0.0, shake=(0, 0, 0), size=1.0, ends=(0.012, 0.03)):
    """One sound. `pitch` in Hz over time, `vowel` [(when, F1, F2, F3), ...], `mouth` 0 closed
    to 1 open, `tilt` dull or bright, `rough` a growl, `shake` (times a second, loudness, pitch)."""
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    if not isinstance(vowel, list):
        vowel = [(0, *vowel), (1, *vowel)]
    formants = [line([(v[0], v[i] * size) for v in vowel], n) for i in (1, 2, 3)]
    formants.append(formants[2] + 1100 * size)
    widths = [90 * size + 40, 130 * size + 40, 200 * size, 300 * size]
    wide = np.clip(line(mouth, n), 0.02, 1)
    speed, depth, bend = shake
    flutter = np.tanh(2.2 * np.sin(2 * np.pi * speed * t + 0.6)) if speed else np.zeros(n)
    f0 = line(pitch, n, True) * (1 + bend * flutter + 0.006 * wander(rng, n, 12) + 0.05 * rough * wander(rng, n, 90))
    phase = np.cumsum(f0) * (2 * np.pi / RATE)
    sound = np.zeros(n)
    for k in range(1, int(min(90, 9500 / f0.min())) + 1):
        hz = k * f0
        level = k**-tilt * throat(hz, formants, widths, wide) * np.clip((9800 - hz) / 800, 0, 1)
        sound += np.sin(k * phase + (k * k * 0.7 if rough else 0)) * level
    level = np.sqrt(np.mean(sound**2)) + 1e-9
    sound /= level
    if rough:
        # Every other beat of the throat is weaker, and none is quite like the last.
        sound *= 1 - rough * (0.36 + 0.36 * np.cos(phase / 2)) + 0.35 * rough * wander(rng, n, 70)
    hiss = breath(rng, n, formants, widths, wide)
    hiss /= np.sqrt(np.mean(hiss**2)) + 1e-9
    sound += line(air, n) * hiss * (0.7 + 0.3 * np.cos(phase))
    sound *= 1 - depth * (0.5 + 0.5 * flutter)
    attack, release = ends
    edge = np.minimum(1, t / attack) * np.minimum(1, t[::-1] / release)
    return sound * line(loud, n) * np.sin(np.pi / 2 * edge)**2


def puff(rng, seconds, vowel, loud, shake=(0, 0), size=1.0, mouth=1.0):
    """Only air: a snort, a hiss, the end of a woof."""
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    formants = [np.full(n, f * size) for f in (*vowel, vowel[-1] + 1200)]
    out = breath(rng, n, formants, [300, 400, 600, 900], np.full(n, mouth))
    out /= np.sqrt(np.mean(out**2)) + 1e-9
    if shake[0]:
        out *= 1 - shake[1] * (0.5 + 0.5 * np.sin(2 * np.pi * shake[0] * t))
    return out * line(loud, n) * np.minimum(1, np.minimum(t / 0.006, t[::-1] / 0.02))


def chain(*parts):
    """(when, sound, how loud) laid over each other."""
    out = np.zeros(max(int(at * RATE) + len(s) for at, s, _ in parts))
    for at, sound, level in parts:
        start = int(at * RATE)
        out[start:start + len(sound)] += sound * level
    return out


def up(points, by):
    return [(t, v * by) for t, v in points]


# What they say. `kind` is s, m, l for a word or a number for a key; `p` is how high.

def cat(rng, kind, p):
    """mew, meow, mrr-eow"""
    lips = [(0, .04), (.10, .10), (.28, .75), (.55, 1), (.82, .45), (1, .07)]
    eow = [(0, 420, 1500, 3900), (.22, 620, 3000, 4100), (.5, 1330, 2450, 4000), (.78, 1000, 1650, 3800), (1, 560, 1050, 3700)]
    if isinstance(kind, int):
        vowels = [(620, 2900), (1250, 2400), (560, 1300), (900, 2650)]
        a, b = vowels[kind % 4], vowels[(kind + 2) % 4]
        return call(rng, .135, up([(0, 560), (.45, 700), (1, 600)], p), [(0, 420, 1600, 3900), (.4, *a, 4000), (1, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 3900)],
            [(0, .06), (.3, .8), (.7, .8), (1, .12)], tilt=.95, air=.05)
    if kind == "s":
        return call(rng, .25, up([(0, 560), (.35, 740), (.7, 700), (1, 540)], p), [(0, 420, 1600, 3900), (.35, 700, 2950, 4100), (.65, 900, 2100, 3900), (1, 520, 1100, 3700)],
            [(0, .05), (.3, .7), (.6, .8), (1, .07)], tilt=.95, air=.05)
    if kind == "m":
        return call(rng, .50, up([(0, 470), (.22, 590), (.45, 660), (.75, 590), (1, 430)], p), eow, lips, tilt=.78, air=.06)
    trill = call(rng, .24, up([(0, 330), (1, 470)], p), (420, 1500, 3800), .16, .5, tilt=1.0, air=.12, shake=(26, .8, .02))
    meow = call(rng, .62, up([(0, 480), (.2, 600), (.5, 690), (.8, 590), (1, 400)], p), eow, lips, tilt=.78, air=.06)
    return chain((0, trill, .8), (.20, meow, 1))


def bark(rng, p, seconds=.17, size=1.0, rough=.45):
    body = call(rng, seconds, up([(0, 210), (.18, 400), (.45, 390), (1, 190)], p), [(0, 420, 800, 2500), (.3, 900, 1450, 2700), (1, 520, 1000, 2500)],
        [(0, .12), (.2, 1), (.6, .8), (1, .2)], [(0, .6), (.12, 1.2), (.5, .8), (1, .1)], tilt=.85, air=[(0, .5), (.3, .25), (1, .5)], rough=rough, size=size, ends=(.005, .04))
    return chain((0, body, 1), (seconds * .72, puff(rng, .08, (900, 1700, 3200), [(0, .5), (1, .1)]), .35))


def dog(rng, kind, p):
    """wuf, wuf-wuf, grr-wuf-wuf"""
    if isinstance(kind, int):
        return bark(rng, p * 1.15, .11, 1.1, .3)
    if kind == "s":
        return bark(rng, p)
    if kind == "m":
        return chain((0, bark(rng, p * .96), .85), (.235, bark(rng, p * 1.06, .19), 1))
    grr = call(rng, .30, up([(0, 95), (1, 125)], p), (430, 1050, 2400), .3, [(0, .4), (1, 1)], tilt=.7, air=.25, rough=.9, shake=(27, .5, 0))
    return chain((0, grr, .45), (.29, bark(rng, p), .9), (.54, bark(rng, p * 1.07, .2), 1))


def wolf(rng, kind, p):
    """ruh, aroo, awoooo"""
    if isinstance(kind, int):
        return call(rng, .13, up([(0, 200), (.4, 300), (1, 230)], p), [(0, 400, 800, 2300), (.4, 700, 1100, 2400), (1, 420, 800, 2300)], [(0, .2), (.3, .9), (1, .25)], tilt=1.2, air=.16, rough=.15)
    if kind == "s":
        return call(rng, .24, up([(0, 190), (.3, 310), (1, 230)], p), [(0, 420, 800, 2300), (.35, 760, 1200, 2400), (1, 400, 750, 2300)], [(0, .2), (.3, 1), (1, .15)], [(0, .8), (.3, 1), (1, .3)], tilt=1.05, air=.2, rough=.3)
    if kind == "m":
        return call(rng, .52, up([(0, 240), (.2, 290), (.42, 440), (.75, 460), (1, 370)], p), [(0, 720, 1200, 2400), (.22, 640, 1050, 2400), (.45, 400, 760, 2300), (1, 360, 690, 2300)],
            [(0, .5), (.15, .9), (.45, .4), (1, .2)], [(0, .6), (.4, 1), (.8, .9), (1, .3)], tilt=1.5, air=.06, shake=(5.5, .05, .010), ends=(.03, .10))
    return call(rng, .90, up([(0, 235), (.13, 280), (.30, 455), (.72, 490), (.88, 450), (1, 350)], p), [(0, 740, 1250, 2400), (.13, 660, 1050, 2400), (.3, 410, 780, 2300), (1, 350, 670, 2300)],
        [(0, .5), (.1, .95), (.32, .38), (1, .18)], [(0, .5), (.3, 1), (.75, .95), (1, .2)], tilt=1.5, air=.05, shake=(5.2, .06, .012), ends=(.03, .16))


def yip(rng, p, seconds=.12, top=1250, rough=0.0):
    return call(rng, seconds, up([(0, top * .55), (.35, top), (.7, top * .86), (1, top * .55)], p), [(0, 700, 2300, 3600), (.4, 1150, 2300, 3700), (1, 800, 1700, 3500)],
        [(0, .3), (.3, 1), (1, .25)], [(0, .7), (.3, 1), (1, .3)], tilt=1.15, air=.07, rough=rough, ends=(.006, .03))


def coyote(rng, kind, p):
    """yip, yip-yip, yip-yip-yowww"""
    if isinstance(kind, int):
        return yip(rng, p * .95, .105)
    if kind == "s":
        return yip(rng, p, .16)
    if kind == "m":
        return chain((0, yip(rng, p * .93), .8), (.14, yip(rng, p * 1.05), 1), (.28, yip(rng, p * 1.12, .16), .9))
    howl = call(rng, .60, up([(0, 620), (.18, 1080), (.5, 1000), (1, 560)], p), [(0, 800, 2200, 3600), (.3, 1150, 1900, 3600), (1, 600, 1200, 3400)],
        [(0, .3), (.25, 1), (.7, .7), (1, .2)], [(0, .6), (.3, 1), (1, .25)], tilt=1.25, air=.05, shake=(8.5, .12, .05), ends=(.01, .12))
    return chain((0, yip(rng, p), .8), (.145, yip(rng, p * 1.08), .9), (.29, howl, 1))


def fox(rng, kind, p):
    """yap, ge-ke-ke, yap-waaah: hoarse and cheeky"""
    def rasp(high, seconds, q=1.0):
        return call(rng, seconds, up([(0, high * .72), (.3, high), (.7, high * .92), (1, high * .62)], p * q), [(0, 800, 2000, 3500), (.35, 1250, 2500, 3900), (1, 900, 1900, 3500)],
            [(0, .35), (.25, 1), (.8, .8), (1, .3)], [(0, .8), (.25, 1), (1, .35)], tilt=.65, air=.55, rough=.65, ends=(.005, .03))
    if isinstance(kind, int):
        return rasp(760, .085)
    if kind == "s":
        return rasp(820, .16)
    if kind == "m":
        return chain(*[(i * .105, rasp(640 + 45 * i, .07), .75 + .06 * i) for i in range(4)])
    scream = call(rng, .52, up([(0, 640), (.25, 940), (.65, 1010), (1, 620)], p), [(0, 800, 1500, 3300), (.3, 1350, 2400, 3900), (.7, 1400, 2500, 3900), (1, 900, 1700, 3500)],
        [(0, .2), (.25, 1), (.75, 1), (1, .25)], [(0, .5), (.3, 1), (1, .3)], tilt=.6, air=.5, rough=.7, ends=(.02, .07))
    return chain((0, rasp(780, .10), .8), (.15, rasp(860, .10), .85), (.31, scream, 1))


def sheep(rng, kind, p):
    """beh, baa, baa-a-a-a"""
    def baa(seconds, beats, high=290):
        return call(rng, seconds, up([(0, high * .9), (.12, high * 1.04), (.6, high), (1, high * .86)], p), [(0, 420, 1300, 2600), (.14, 760, 1850, 2750), (.8, 720, 1750, 2700), (1, 600, 1550, 2600)],
            [(0, .03), (.10, .25), (.17, 1), (.85, .85), (1, .3)], [(0, .6), (.2, 1), (.7, .85), (1, .3)], tilt=.38, air=.14, shake=(beats, .86, .03), size=1.12, ends=(.01, .05))
    if isinstance(kind, int):
        return baa(.14, 15, 310)
    return baa(.27, 12.5, 300) if kind == "s" else (baa(.50, 11.5) if kind == "m" else baa(.86, 11, 280))


def rabbit(rng, kind, p):
    """mip, mi-mip, mi-mi-mip and a happy tooth purr"""
    def mip(q, seconds=.085):
        return call(rng, seconds, up([(0, 820), (.4, 1180), (1, 1420)], p * q), [(0, 500, 1800, 3900), (.4, 900, 2900, 4300), (1, 800, 3100, 4300)],
            [(0, .05), (.35, .7), (.75, .6), (1, .1)], tilt=1.25, air=.10, ends=(.008, .02))
    if isinstance(kind, int):
        return mip(.96, .08)
    if kind == "s":
        return mip(1, .11)
    if kind == "m":
        return chain((0, mip(.92), .75), (.12, mip(1.1, .10), 1))
    teeth = [(.36 + i * .062, puff(rng, .018, (1500, 3000, 4600), .9), .34 - .03 * i) for i in range(7)]
    return chain((0, mip(.9), .75), (.11, mip(1), .85), (.22, mip(1.14, .11), 1), *teeth)


def lion(rng, kind, p):
    """hrr, rawr, mrrr-RAAWR: a small lion with a big idea of itself"""
    def rawr(seconds):
        return call(rng, seconds, up([(0, 120), (.3, 205), (.6, 190), (1, 105)], p), [(0, 380, 950, 2300), (.25, 820, 1300, 2500), (.6, 880, 1250, 2500), (1, 420, 850, 2300)],
            [(0, .15), (.25, 1), (.65, .95), (1, .12)], [(0, .5), (.3, 1.1), (.7, .9), (1, .25)], tilt=.6, air=.35, rough=.95, ends=(.02, .07))
    if isinstance(kind, int):
        return call(rng, .13, up([(0, 130), (.4, 180), (1, 130)], p), [(0, 420, 950, 2300), (.5, 760, 1250, 2400), (1, 480, 900, 2300)], [(0, .2), (.4, .8), (1, .2)], tilt=.65, air=.3, rough=.9)
    if kind == "s":
        return call(rng, .25, up([(0, 110), (.5, 150), (1, 105)], p), [(0, 380, 900, 2300), (.5, 640, 1150, 2400), (1, 400, 850, 2300)], [(0, .2), (.5, .7), (1, .15)], tilt=.6, air=.35, rough=.95, shake=(24, .35, 0))
    if kind == "m":
        return rawr(.50)
    purr = call(rng, .34, up([(0, 85), (1, 120)], p), (360, 900, 2200), .22, [(0, .5), (1, 1)], tilt=.6, air=.25, rough=.9, shake=(25, .6, 0))
    return chain((0, purr, .55), (.31, rawr(.60), 1))


def purr(rng, seconds, p, loud):
    """Thirty little thumps a second."""
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    thump = np.clip(np.sin(2 * np.pi * 27 * p**.3 * t), 0, 1)**3
    body = puff(rng, seconds, (300, 850, 2100), loud, mouth=.35)
    return body * (.15 + thump)


def cheetah(rng, kind, p):
    """chirp like a bird, chirp-eow, chirp-chirp and a purr"""
    def chirp(q, seconds=.11):
        return call(rng, seconds, up([(0, 1050), (.3, 1750), (1, 880)], p * q), [(0, 900, 2600, 4200), (.4, 1500, 3000, 4300), (1, 900, 2200, 4000)],
            [(0, .2), (.3, 1), (1, .2)], [(0, .7), (.3, 1), (1, .25)], tilt=1.5, air=.05, ends=(.005, .03))
    if isinstance(kind, int):
        return chirp(.92, .09)
    if kind == "s":
        return chirp(1, .15)
    if kind == "m":
        eow = call(rng, .30, up([(0, 760), (.3, 980), (1, 620)], p), [(0, 700, 2900, 4100), (.4, 1400, 2500, 4100), (1, 700, 1300, 3800)], [(0, .2), (.35, 1), (1, .1)], tilt=1.1, air=.08)
        return chain((0, chirp(1.05), .85), (.14, eow, 1))
    return chain((0, chirp(1), .9), (.15, chirp(1.12), 1), (.30, purr(rng, .58, p, [(0, .4), (.3, 1), (1, .3)]), .8))


def rhino(rng, kind, p):
    """hnf, mwonk, hnnf-mwoonk"""
    def snort(seconds):
        return puff(rng, seconds, (420, 950, 2300), [(0, .5), (.2, 1), (1, .15)], (31, .75), mouth=.55)
    def honk(seconds):
        return call(rng, seconds, up([(0, 120), (.35, 205), (.7, 190), (1, 110)], p), [(0, 280, 650, 2100), (.35, 560, 900, 2200), (.75, 480, 820, 2200), (1, 270, 650, 2100)],
            [(0, .05), (.3, .75), (.75, .6), (.93, .08), (1, .04)], [(0, .6), (.35, 1), (1, .5)], tilt=.5, air=.08, rough=.25, ends=(.015, .03))
    if isinstance(kind, int):
        return honk(.14) if kind % 4 else snort(.13)
    if kind == "s":
        return snort(.26) + np.pad(honk(.20), (int(.02 * RATE), int(.26 * RATE) - int(.20 * RATE) - int(.02 * RATE))) * .5
    if kind == "m":
        return honk(.46)
    return chain((0, snort(.30), .75), (.28, honk(.60), 1))


def dragon(rng, kind, p):
    """rrk, grraow, grraow and a puff of fire"""
    def croak(seconds, low=44):
        return call(rng, seconds, up([(0, low), (1, low * 1.35)], p), [(0, 420, 1150, 2400), (1, 620, 1400, 2500)], [(0, .3), (1, .7)], [(0, .6), (1, 1)], tilt=.35, air=.12, rough=.35)
    def graow(seconds):
        return call(rng, seconds, up([(0, 130), (.35, 265), (.6, 240), (1, 120)], p), [(0, 450, 1150, 2500), (.35, 900, 1650, 2800), (1, 450, 900, 2400)],
            [(0, .2), (.3, 1), (.7, .8), (1, .12)], [(0, .6), (.3, 1), (1, .3)], tilt=.55, air=.2, rough=.7, ends=(.01, .05))
    if isinstance(kind, int):
        return croak(.12, 58) if kind % 2 else graow(.13)
    if kind == "s":
        return croak(.24, 52)
    if kind == "m":
        return chain((0, croak(.18), .6), (.15, graow(.36), 1))
    fire = puff(rng, .42, (700, 1900, 3900), [(0, .3), (.2, 1), (1, .1)])
    sparks = [(.50 + rng.random() * .36, puff(rng, .012, (2200, 3600, 5200), 1.0), .5) for _ in range(9)]
    return chain((0, croak(.16), .55), (.13, graow(.40), 1), (.47, fire, .55), *sparks)


def otter(rng, kind, p):
    """eek, wee-eek, ik-ik-weee"""
    def squeak(low, high, seconds, q=1.0):
        return call(rng, seconds, up([(0, low), (.55, high), (1, high * .9)], p * q), [(0, 700, 2300, 4200), (.5, 900, 3200, 4600), (1, 800, 3000, 4400)],
            [(0, .2), (.35, .9), (1, .25)], [(0, .6), (.5, 1), (1, .4)], tilt=1.6, air=.04, ends=(.008, .025))
    if isinstance(kind, int):
        return squeak(1350, 1900, .085)
    if kind == "s":
        return squeak(1350, 2150, .15)
    if kind == "m":
        return chain((0, squeak(1200, 1750, .20), .85), (.20, squeak(1500, 2400, .16), 1))
    whee = call(rng, .46, up([(0, 1300), (.3, 2050), (.6, 1850), (1, 2500)], p), [(0, 700, 2300, 4200), (1, 900, 3200, 4600)], [(0, .2), (.2, .9), (1, .3)], [(0, .6), (.3, 1), (1, .4)], tilt=1.6, air=.04, shake=(11, .15, .03))
    return chain((0, squeak(1400, 2000, .09), .8), (.12, squeak(1450, 2100, .09), .85), (.24, whee, 1))


ANIMALS = {"otter": otter, "cat": cat, "dog": dog, "fox": fox, "wolf": wolf, "coyote": coyote, "sheep": sheep,
    "rabbit": rabbit, "lion": lion, "cheetah": cheetah, "rhino": rhino, "dragon": dragon}


# People

SYLLABLES = "abcdefghijklmnopqrstuvwxyz0123456789.+<"
VOWELS = {"a": (730, 1230, 2520), "e": (490, 1860, 2630), "i": (320, 2250, 2970), "o": (510, 880, 2390), "u": (350, 740, 2190), "y": (420, 1580, 2540)}
# The vowel a letter is said with, and what the mouth does first.
LETTERS = {"b": "ul", "c": "eh", "d": "et", "f": "ih", "g": "at", "h": "ah", "j": "oh", "k": "it", "l": "ow", "m": "um", "n": "em", "p": "ol", "q": "ut", "r": "aw", "s": "ih",
    "t": "at", "v": "eh", "w": "aw", "x": "eh", "z": "uh", "0": "oh", "1": "uw", "2": "ut", "3": "eh", "4": "oh", "5": "ah", "6": "ih", "7": "ah", "8": "e ", "9": "am"}
BABBLE = 0.082


def human(rng, index):
    letter = SYLLABLES[index]
    high = 212 * (1 + .04 * np.sin(index * 2.4))
    if letter == ".":
        return call(rng, .05, [(0, high * 1.6), (1, high)], VOWELS["u"], .5, tilt=1.6)
    if letter == "+":
        return puff(rng, BABBLE, (700, 1500, 2600), [(0, .2), (.5, 1), (1, .2)], mouth=.6) * .5
    if letter == "<":
        return call(rng, .07, [(0, high * .9), (1, high * .5)], VOWELS["o"], [(0, .6), (1, .1)], tilt=1.2)
    vowel, first = LETTERS.get(letter, letter + " ")
    lips = {"l": [(0, .05), (.25, .9), (1, .7)], "m": [(0, .04), (.3, .5), (.45, .9), (1, .7)], "w": [(0, .2), (.4, .9), (1, .7)]}.get(first, .85)
    sound = call(rng, BABBLE, [(0, high * 1.05), (1, high * .94)], VOWELS[vowel], lips, tilt=.95, air=.10)
    if first in "ht":
        burst = puff(rng, .035 if first == "h" else .016, (1800, 2900, 4600), 1.0)
        sound[:int(.02 * RATE)] *= .4
        sound = chain((0, sound, 1), (0, burst, .55))
    return sound


# Into files

def ear(sound):
    """How loud it seems: we hear the low and the very high less."""
    f = np.fft.rfftfreq(len(sound), 1 / RATE)**2
    weight = 12194**2 * f**2 / ((f + 20.6**2) * np.sqrt((f + 107.7**2) * (f + 737.9**2)) * (f + 12194**2)) * 1.26
    heard = np.fft.irfft(np.fft.rfft(sound) * weight, len(sound))
    power = np.convolve(heard**2, np.ones(512) / 512, "same")
    return np.sqrt(np.mean(power[power > power.max() * .05]))


def pack(sound, seconds, loud=.13):
    size = int(seconds * RATE)
    sound = np.asarray(sound)[:size]
    fade = min(len(sound), int(.012 * RATE))
    sound[-fade:] = sound[-fade:] * np.linspace(1, 0, fade)
    sound = sound - np.mean(sound) * np.hanning(len(sound)) * 2
    sound = sound * min(loud / ear(sound), 3.0 / np.abs(sound).max())
    sound = .80 * np.tanh(sound / .80)
    out = np.zeros(size, "<i2")
    out[:len(sound)] = np.round(sound * 32767)
    return out


def voice(name):
    rng = np.random.default_rng(sum(map(ord, name)) * 77)
    if name == "human":
        return np.concatenate([pack(human(rng, i), BABBLE) for i in range(len(SYLLABLES))])
    say = ANIMALS[name]
    parts = [pack(say(rng, kind, TURNS[take]), room) for kind, room in (("s", SHORT), ("m", MIDDLE), ("l", LONG)) for take in range(TAKES)]
    parts += [pack(say(rng, i, STEPS[i]), KEY, .12) for i in range(KEYS)]
    back = say(rng, 1, .72)
    parts.append(pack(back * np.linspace(1, .2, len(back)), KEY, .08))
    return np.concatenate(parts)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or [*ANIMALS, "human"]:
        with wave.open(str(OUT / f"{name}.wav"), "wb") as bank:
            bank.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            bank.writeframesraw(voice(name).tobytes())
    print(f"{sum(p.stat().st_size for p in OUT.glob('*.wav')):,} bytes")


if __name__ == "__main__":
    main()
