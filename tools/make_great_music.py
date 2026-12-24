#!/usr/bin/env python3
"""The music of one night, all from numbers: python3 tools/make_great_music.py
Writes assets/sounds/great_*.ogg and nothing else. One piece in five parts that follow each other
without a gap: call, leap, face, ride, goodbye. One tune (TUNE): small on a music box, huge when it
matters. The times in src/great/great_times.gd follow this music, never the other way round."""
import json
import os
import subprocess
import sys
import wave
from multiprocessing import Pool

import numpy as np

SR = 44100
R = np.random.default_rng(7)
TAU = 2 * np.pi


def hz(m): return 440.0 * 2 ** ((m - 69) / 12)
def span(s): return np.arange(int(SR * s)) / SR


# ---------------------------------------------------------------- filters and room

def shape(x, curve):
    """Filter by a curve over frequency."""
    n = len(x); f = np.fft.rfftfreq(n, 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * curve(f), n)


def band(x, lo, hi, steep=4):
    return shape(x, lambda f: 1 / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * steep)) / np.sqrt(1 + (f / hi) ** (2 * steep)))


def room(seconds=3.6, seed=3):
    r = np.random.default_rng(seed); t = span(seconds + 0.6); out = []
    for _ in range(2):
        ir = np.zeros(len(t))
        for lo, hi, dec, g in [(60, 250, 1.05, 0.9), (250, 1000, 1.0, 1.0), (1000, 3500, 0.72, 0.8), (3500, 9000, 0.36, 0.45)]:
            ir += g * band(r.standard_normal(len(t)), lo, hi) * np.exp(-6.9 * t / (seconds * dec))
        ir *= np.minimum(1, t / 0.03)
        for d in r.uniform(0.012, 0.075, 9): ir[int(d * SR)] += r.choice([-1, 1]) * 2.2 * np.exp(-d * 14)
        out.append(np.concatenate([np.zeros(int(0.022 * SR)), ir]))
    ir = np.stack(out)
    return ir / np.sqrt((ir ** 2).sum(1, keepdims=True))


def convolve(x, ir):
    n = x.shape[1] + ir.shape[1]; m = 1 << (n - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)[:, :x.shape[1]]


# ---------------------------------------------------------------- voices from one wave each

N = 4096
_tables = {}


def table(kind, f0, bright):
    key = (kind, round(f0, 2), bright)
    if key in _tables: return _tables[key]
    k = np.arange(1, max(2, int(min(15000, SR * 0.42) / f0)) + 1); f = k * f0
    if kind == "strings":
        a = 1 / k ** (0.86 if bright else 1.0) * (1 / np.sqrt(1 + (f / (7000 if bright else 1700)) ** 3))
        a *= 1 + 0.5 * np.exp(-((f - 480) / 160) ** 2) + 0.5 * np.exp(-((f - 1150) / 300) ** 2) + 0.35 * np.exp(-((f - 2600) / 600) ** 2)
    elif kind in ("ah", "oh"):
        peaks = {"ah": [(720, 110, 1.0), (1180, 140, 0.62), (2700, 260, 0.36), (3500, 350, 0.24)], "oh": [(420, 80, 1.0), (800, 100, 0.42), (2550, 220, 0.05), (3300, 300, 0.03)]}[kind]
        form = 0.035 + sum(g / (1 + ((f - c) / w) ** 2) for c, w, g in peaks)
        a = k ** -0.75 * form * (1 / np.sqrt(1 + (f / (7500 if bright else 2800)) ** 5))
        a[0] += 0.22
    elif kind == "horn":
        a = np.exp(-f / (2500 if bright else 560)) * (1 + 0.8 * np.exp(-((f - 420) / 260) ** 2)) * k ** -0.25
    elif kind == "low":
        a = np.exp(-f / (900 if bright else 210)) / k ** 0.5
    ph = np.random.default_rng(int(f0 * 10)).uniform(0, TAU, len(k))
    if kind == "horn": ph = np.zeros(len(k))
    spec = np.zeros(N // 2 + 1, complex); m = k[k < N // 2]; spec[m] = a[:len(m)] * np.exp(1j * ph[:len(m)])
    w = np.fft.irfft(spec, N); w /= np.sqrt((w ** 2).mean()) + 1e-9
    _tables[key] = np.append(w, w[0]); return _tables[key]


def read(tab, phase):
    x = (phase % 1.0) * N; i = x.astype(int); fr = x - i
    return tab[i] * (1 - fr) + tab[i + 1] * fr


def swell(t, held, attack, release, shape_=None):
    e = np.minimum(1, t / attack); e = e * e * (3 - 2 * e)
    e = e * np.where(t < held, 1, np.exp(-(np.maximum(t, held) - held) / (release / 3)))
    return e if shape_ is None else e * np.interp(t / held, *shape_)


def section(kind, m, held, loud=1.0, players=6, attack=0.18, release=0.7, vib=0.055, bright=0.5, wide=0.8, slide=None, form=None):
    """Several players on one note, none of them quite together."""
    f0 = hz(m); t = span(held + release * 1.6); out = np.zeros((2, len(t)))
    soft, hard = table(kind, f0, False), table(kind, f0, True)
    for p in range(players):
        late = R.uniform(0, 0.045) if players > 1 else 0
        rate = R.uniform(4.6, 5.9); deep = vib * R.uniform(0.6, 1.3) * np.clip((t - 0.25) / 0.7, 0, 1)
        cents = R.normal(0, 5.5) / 100 + deep * np.sin(TAU * rate * t + R.uniform(0, TAU)) + 0.03 * np.sin(TAU * R.uniform(0.2, 0.6) * t + R.uniform(0, TAU))
        if slide is not None: cents = cents + slide * np.exp(-t / 0.09)
        ph = np.cumsum(f0 * 2 ** (cents / 12)) / SR + R.uniform()
        e = swell(np.maximum(t - late, 0), held, attack * R.uniform(0.85, 1.2), release, form)
        b = np.clip(bright * e ** 1.3, 0, 1)
        s = (read(soft, ph) * (1 - b) + read(hard, ph) * b) * e
        pan = (p + 0.5) / players * 2 - 1 if players > 1 else 0.0
        pan = np.clip(pan * wide + R.uniform(-0.08, 0.08), -1, 1); a = (pan + 1) * np.pi / 4
        out[0] += s * np.cos(a); out[1] += s * np.sin(a)
    out *= loud / np.sqrt(players)
    if kind in ("ah", "oh"):                                   # breath between the voices
        n = band(R.standard_normal(len(t)), 1800, 6500, 2) * swell(t, held, attack, release) * 0.035 * loud
        out += np.stack([n, np.roll(n, 311)])
    return out


def pan2(x, pan=0.0):
    a = (pan + 1) * np.pi / 4; return np.stack([x * np.cos(a), x * np.sin(a)]) * 1.2


def box(m, loud=1.0, ring=1.7, pan=0.0):
    """A small metal comb."""
    t = span(ring * 2.2); f = hz(m); y = np.zeros(len(t))
    for k, g, d in [(1, 1.0, 1.0), (2.0, 0.16, 0.6), (3.01, 0.10, 0.35), (5.42, 0.20, 0.16), (8.9, 0.06, 0.07)]:
        if f * k < 16000: y += g * np.sin(TAU * f * k * t * (1 + 0.0004 * k) + 0.3 * k) * np.exp(-t / (ring * d * 0.55 * (72 / max(m, 40)) ** 1.2))
    y += 0.5 * band(R.standard_normal(len(t)), 2500, 9000, 2) * np.exp(-t / 0.004)
    return pan2(y * np.minimum(1, t / 0.0015) * loud, pan)


def harp(m, loud=1.0, ring=1.6, pan=0.0):
    f = hz(m); t = span(ring * 2.0); y = np.zeros(len(t)); k = np.arange(1, int(min(9000 / f, 26)) + 1)
    for h in k: y += np.sin(np.pi * h * 0.23) / h ** 1.15 * np.sin(TAU * f * h * np.sqrt(1 + 0.00012 * h * h) * t) * np.exp(-t / (ring * 0.62 / (1 + 0.20 * (h - 1))))
    return pan2(y * np.minimum(1, t / 0.003) * loud, pan)


def drum(loud=1.0, f=62.0, ring=0.55, hard=0.5, pan=0.0):
    """A big skin."""
    t = span(ring * 5); y = np.zeros(len(t))
    bend = 1 + 0.75 * np.exp(-t / 0.028)
    ph = TAU * np.cumsum(f * bend) / SR
    for k, g, d in [(1, 1, 1), (1.59, 0.42, 0.5), (2.14, 0.26, 0.34), (2.65, 0.16, 0.25), (3.5, 0.10, 0.16)]: y += g * np.sin(ph * k) * np.exp(-t / (ring * d))
    n = R.standard_normal(len(t))
    y += hard * (0.9 * band(n, 180, 1100, 2) * np.exp(-t / 0.05) + 0.5 * band(n, 1500, 6000, 2) * np.exp(-t / 0.013))
    return pan2(np.tanh(y * 1.3) * np.minimum(1, t / 0.0012) * loud, pan)


def boom(loud=1.0, f=36.0, ring=2.2):
    t = span(ring * 3); ph = TAU * np.cumsum(f * (1 + 1.6 * np.exp(-t / 0.05))) / SR
    y = (np.sin(ph) + 0.45 * np.sin(2 * ph + 0.4) + 0.28 * np.sin(3 * ph)) * np.exp(-t / ring)          # overtones, so that small speakers have something too
    y += 0.55 * band(R.standard_normal(len(t)), 60, 420, 2) * np.exp(-t / 0.35)
    return pan2(np.tanh(1.4 * y) * loud)


def air(seconds, loud, lo0, hi0, lo1, hi1, power=2.0, back=0.0):
    """Wind that rises (or falls) through the bands."""
    t = span(seconds + back); x = np.minimum(t / seconds, 1); out = []
    steps = 9
    for _ in range(2):
        n = R.standard_normal(len(t)); y = np.zeros(len(t))
        for i in range(steps):
            u = i / (steps - 1); lo = lo0 * (lo1 / lo0) ** u; hi = hi0 * (hi1 / hi0) ** u
            y += band(n, lo, hi, 2) * np.maximum(0, 1 - np.abs(x - u) * (steps - 1))
        out.append(y)
    g = x ** power
    if back: g = g * np.where(t < seconds, 1, np.maximum(0, 1 - (t - seconds) / back) ** 2)
    y = np.stack(out); return y / (np.abs(y).max() + 1e-9) * g * loud


def shimmer(ring, loud, rise=0.004):
    """A cymbal: many partials that don't agree, and hiss."""
    t = span(ring * 3.5); out = []
    fs = R.uniform(900, 9500, 60)
    for _ in range(2):
        y = sum(np.sin(TAU * f * t + R.uniform(0, TAU)) * np.exp(-t / (ring * (3000 / (f + 2200)))) for f in fs) / 9
        y += band(R.standard_normal(len(t)), 3200, 13000, 2) * np.exp(-t / (ring * 0.55)) * 0.9
        out.append(y * np.minimum(1, t / rise))
    return np.stack(out) * loud * 0.35


def purr(seconds, loud, f=52.0, rate=25.0, form=None):
    """Hers: low, in pulses, in and out like breathing."""
    t = span(seconds); ph = TAU * f * t; breath = 0.62 + 0.38 * np.sin(TAU * t / 3.1 - 1.2)
    pulse = np.maximum(0, np.sin(TAU * np.cumsum(rate * (1 + 0.05 * np.sin(TAU * t / 3.1))) / SR)) ** 1.6
    y = (np.sin(ph) + 0.6 * np.sin(2 * ph) + 0.42 * np.sin(3 * ph) + 0.25 * np.sin(5 * ph)) * (0.25 + 0.75 * pulse)
    y += 0.5 * band(R.standard_normal(len(t)), 90, 600, 2) * pulse
    e = np.minimum(1, t / 1.5) * np.minimum(1, (seconds - t) / 1.2)
    if form is not None: e = e * np.interp(t / seconds, *form)
    return pan2(y * breath * e * loud)


# ---------------------------------------------------------------- the desk

class Desk:
    def __init__(s, seconds):
        s.n = int(SR * seconds); s.dry = np.zeros((2, s.n)); s.wet = np.zeros((2, s.n))

    def put(s, at, y, room=0.3, dry=1.0):
        i = int(at * SR)
        if i < 0: y = y[:, -i:]; i = 0
        m = min(y.shape[1], s.n - i)
        if m > 0:
            s.dry[:, i:i + m] += y[:, :m] * dry; s.wet[:, i:i + m] += y[:, :m] * room

    def mix(s, gate=()):
        wet = convolve(s.wet, room())
        y = s.dry + wet * 0.95
        for a, b, low in gate:                                  # a breath: what was played stops, the room goes on and sinks a little
            t = np.arange(s.n) / SR; u = np.clip((t - a) / (b - a), 0, 1); y = y * np.where(t < b, 1 - (1 - low) * u * u * (3 - 2 * u), 1)
        return y


def level(y): return 20 * np.log10(np.sqrt((y ** 2).mean()) + 1e-9)


def ride_the_fader(y, plan, soft=0.9):
    """plan: (from, to, how loud in dB). Each stretch as a whole; what happens inside it stays. From one to the next in the gap, or over `soft` seconds."""
    t = np.arange(y.shape[1]) / SR; at, g = [], []
    for i, (a, b, want) in enumerate(plan):
        gain = want - level(y[:, int(a * SR):int(b * SR)]); touch = i + 1 < len(plan) and plan[i + 1][0] - b < 0.05; before = i > 0 and a - plan[i - 1][1] < 0.05
        at += [a + (soft / 2 if before else 0), b - (soft / 2 if touch else 0)]; g += [gain, gain]
    return y * 10 ** (np.interp(t, at, g) / 20)


def limit(y, top=0.89, ahead=0.006, release=0.16):
    """Peaks are led down in time instead of cut off."""
    b = 44; n = y.shape[1] // b; pk = np.abs(y[:, :n * b]).max(0).reshape(n, b).max(1); need = np.minimum(1, top / np.maximum(pk, 1e-9))
    w = max(1, int(ahead * SR / b)); need = np.min([np.concatenate([need[i:], np.ones(i)]) for i in range(w + 1)] + [np.concatenate([np.ones(i), need[:n - i]]) for i in range(2)], axis=0)
    g = np.empty(n); now = 1.0; up = 1 - np.exp(-b / SR / release); down = 1 - np.exp(-b / SR / (ahead / 4))
    for i in range(n): now += (need[i] - now) * (down if need[i] < now else up); g[i] = now
    y = y * np.interp(np.arange(y.shape[1]), np.arange(n) * b + b / 2, g)
    print("limiter: most %.1f dB, over 3 dB %.1f %% of the time" % (-20 * np.log10(g.min()), 100 * (g < 0.708).mean()))
    return np.clip(y, -0.97, 0.97)


def tone(y):
    """Less mud, more air, nothing below what a speaker can do."""
    return shape_rows(y, lambda f: (f / 28) ** 2 / (1 + (f / 28) ** 2) * (1 - 0.24 * np.exp(-((np.log2(np.maximum(f, 1) / 290)) / 0.6) ** 2)) * (1 + 0.75 * (f / 2600) ** 2 / (1 + (f / 2600) ** 2)))


def shape_rows(y, curve): return np.stack([shape(r, curve) for r in y])


def save(path, y):
    with wave.open(path, "wb") as f:
        f.setnchannels(2); f.setsampwidth(2); f.setframerate(SR)
        f.writeframes((np.clip(y.T, -1, 1) * 32767).astype("<i2").tobytes())


# ---------------------------------------------------------------- the tune

D = 62
# Beats and steps from the key note; three beats to a bar. Major here, small() turns it dark.
TUNE = [(1, 0), (1, 2), (1, 7), (1.5, 5), (0.5, 4), (1, 0), (3, 2), (3, None),
        (1, 0), (1, 2), (1, 7), (1.5, 9), (0.5, 7), (1, 4), (3, 2), (3, None),
        (1, 0), (1, 2), (1, 12), (1.5, 11), (0.5, 7), (1, 9), (2, 4), (1, 5), (3, 7),
        (1, 9), (1, 7), (1, 5), (1.5, 4), (0.5, 0), (1, 2), (3, 0), (3, None)]


def small(n): return None if n is None else {4: 3, 11: 10, 9: 8}.get(n % 12, n % 12) + 12 * (n // 12)


def tune(minor=False, first=0, count=99):
    at = 0.0; out = []
    for beats, n in TUNE:
        bar = at / 3
        if first <= bar < first + count and n is not None: out.append((at - first * 3, beats, small(n) if minor else n))
        at += beats
    return out


CH = {"D": (0, 4, 7), "G": (5, 9, 0), "A": (7, 11, 2), "Bm": (9, 0, 4), "Em": (2, 5, 9), "F#m": (4, 7, 11), "Asus": (7, 0, 2),
      "Dm": (0, 3, 7), "Bb": (8, 0, 3), "Gm": (5, 8, 0), "C": (10, 2, 5), "F": (3, 7, 10), "Am": (7, 10, 2), "Bb2": (8, 0, 2, 3), "C2": (10, 2, 0, 5), "Eb": (1, 5, 8)}
MAJOR = ["D", "G", "A", ("Asus", "A"), "D", "Bm", "Em", "A", "D", "F#m", "Bm", "A", "G", ("D", "A"), "D", "D"]
MINOR = ["Dm", "Bb", "C", "Am", "Dm", "Bb2", "C", "Am", "Bb", "F", "Dm", "Am", "Gm", ("Dm", "Am"), "Dm", "Dm"]
COUNTER = [(0, 2, 12), (2, 1, 11), (3, 3, 9), (6, 2, 7), (8, 1, 9), (9, 2, 12), (11, 1, 11), (12, 2, 12), (14, 1, 14), (15, 3, 12), (18, 2, 5), (20, 1, 9), (21, 3, 11),
           (24, 3, 7), (27, 3, 4), (30, 2, 9), (32, 1, 12), (33, 2, 14), (35, 1, 11), (36, 3, 12), (39, 2, 12), (41, 1, 11), (42, 5, 12)]


def bars_of(chords):
    """bar, beats into it, how long, name"""
    for b, c in enumerate(chords):
        if isinstance(c, tuple): yield b, 0, 2, c[0]; yield b, 2, 1, c[1]
        else: yield b, 0, 3, c


def near(pc, middle): return min((D + pc + 12 * o for o in range(-5, 6)), key=lambda m: abs(m - middle))
def voices(name, middle): return sorted(near(p, middle + (i - 1) * 2) for i, p in enumerate(CH[name]))


class Piece(Desk):
    key = 0

    def melody(s, at, beat, notes, make, up=0, **more):
        for b, n, p in notes: s.put(at + b * beat, make(D + s.key + p + up, n * beat), **more)

    def pad(s, at, beat, chords, kind, loud, middle=62, grow=(1, 1), only=None, **more):
        n = len(chords)
        for b, off, long, name in bars_of(chords):
            g = grow[0] + (grow[1] - grow[0]) * (b + 0.5) / n
            for m in voices(name, middle): s.put(at + (b * 3 + off) * beat, section(kind, m + s.key, long * beat * 1.02, loud * g, **more), room=0.5)

    def bass(s, at, beat, chords, loud, grow=(1, 1), kind="strings", octave=38, **more):
        n = len(chords)
        for b, off, long, name in bars_of(chords):
            g = grow[0] + (grow[1] - grow[0]) * (b + 0.5) / n; m = near(CH[name][0], octave) + s.key
            s.put(at + (b * 3 + off) * beat, section(kind, m, long * beat * 1.0, loud * g, players=4, attack=0.09, release=0.4, wide=0.35, **more), room=0.22)
            s.put(at + (b * 3 + off) * beat, section("low", m if m < 40 else m - 12, long * beat, loud * g * 0.8, players=1, attack=0.05, release=0.3, vib=0), room=0.05)

    def run(s, at, beat, chords, loud, middle=62, grow=(1, 1), kind="strings", bright=0.8, form=(0, 2, 3, 4, 3, 2), step=0.5):
        n = len(chords)
        for b, off, long, name in bars_of(chords):
            tones = voices(name, middle); tones = tones[:3] + [t + 12 for t in tones[:3]]
            for i in range(int(long / step)):
                g = grow[0] + (grow[1] - grow[0]) * (b + (off + i * step) / 3) / n
                m = tones[form[(int(off / step) + i) % len(form)]] + s.key; hard = 1.25 if i % 3 == 0 else 0.85
                y = section(kind, m, beat * step * 0.62, loud * g * hard, players=4, attack=0.018, release=0.16, vib=0, bright=bright, wide=0.7) if kind != "harp" else harp(m, loud * g * hard, 1.2, R.uniform(-0.5, 0.5))
                s.put(at + (b * 3 + off + i * step) * beat + R.uniform(0, 0.008), y, room=0.35)

    def drums(s, at, beat, bars, loud, pattern, grow=(1, 1)):
        for b in range(bars):
            for when, hard, f in pattern:
                g = (grow[0] + (grow[1] - grow[0]) * b / max(1, bars - 1)) * loud * hard
                for k in range(3): s.put(at + (b * 3 + when) * beat + R.uniform(0, 0.012), drum(g * 0.62, f * R.uniform(0.96, 1.05), 0.42 + 0.3 * hard, 0.35 + 0.3 * hard, (k - 1) * 0.55), room=0.42)


GALLOP = [(0, 1.0, 58), (0.5, 0.30, 84), (1, 0.42, 84), (1.5, 0.75, 66), (2, 0.34, 84), (2.25, 0.24, 92), (2.5, 0.5, 78), (2.75, 0.3, 92)]
WALK = [(0, 0.75, 58), (1.5, 0.32, 78), (2, 0.42, 70)]


# ------------------------------------------------------------------ 1: calling her

def call():
    """Twelve bars, one more joins every four. Then they leave again, and the box runs down."""
    beat = 0.75; bar = 3 * beat; end = 12 * bar; p = Piece(end + 13)
    p.put(0, purr(end + 5, 0.05, form=([0, .3, .84, 1], [0.2, 0.7, 1.6, 0.3])), room=0.12)
    for part in range(3):
        at = part * 4 * bar; notes = tune(True, part * 4, 4)
        p.melody(at, beat, notes, lambda m, s: box(m, 0.17 + 0.012 * part, 2.0, 0.12), up=12, room=0.55)
        last = max(a for a, _, _ in notes)
        long = lambda kind, loud, away, **m2: lambda m, s: section(kind, m, s * 1.02, loud, release=away if s > 2 * beat and part == 2 else 0.55, **m2)
        if part >= 1: p.melody(at, beat, notes, long("oh", 0.045 + 0.018 * part, 3.2, players=5, attack=0.16, bright=0.1), room=0.6)
        if part >= 2: p.melody(at, beat, notes, long("strings", 0.055, 2.4, players=6, attack=0.14, bright=0.35), room=0.45)
    ch = MINOR[:12]
    p.run(4 * bar, beat, ch[4:11], 0.075, 57, (0.7, 1.25), kind="harp")
    for i, m in enumerate((45, 52, 57, 60, 64, 69)): p.put(11 * bar + i * beat * (0.5 + 0.05 * i), harp(m, 0.10 - 0.009 * i, 3.0, 0.4 - 0.15 * i), room=0.7)
    p.pad(8 * bar, beat, ch[8:11], "strings", 0.026, 57, (0.6, 1.5), bright=0.3, attack=0.5, players=5)
    for m in voices("Am", 57): p.put(11 * bar, section("strings", m, 1.4, 0.038, players=5, attack=0.4, release=4.5, bright=0.25), room=0.7)
    p.bass(6 * bar, beat, ch[6:11], 0.05, (0.4, 1.5), bright=0.25)
    p.put(11 * bar, section("strings", 45, 1.4, 0.07, players=4, attack=0.1, release=3.5, bright=0.2, wide=0.35), room=0.4)
    for b in range(8, 12):
        for w, g in [(0, 1), (0.5, 0.55)]: p.put((b * 3 + w) * beat, drum(0.10 + 0.035 * min(b - 8, 2), 52, 0.5, 0.2) * g, room=0.4)
    x = end + 0.35                                           # one, two, five. Each a bit later than you'd think
    for i, (n, wait) in enumerate([(0, 1.0), (2, 1.45), (7, 0)]): p.put(x, box(D + 12 + n, 0.15 - 0.025 * i, 2.4 + i, 0.12), room=0.75 + 0.15 * i); x += wait
    return p, end + 4.2


# ------------------------------------------------------------------ 2: the leap. Seconds from the lamps going out

MARKS = {"stripes": 4.0, "hill": 6.0, "under": 9.0, "hush": 12.45, "burst": 13.0, "slap": 25.0, "wave": 28.0, "calm": 35.0}


def leap(k=MARKS):
    p = Piece(k["calm"] + 4.0); burst = k["burst"]; slap = k["slap"]
    p.put(1.6, section("low", 26, k["hush"] - 1.6, 0.13, players=2, attack=3.5, release=0.2, vib=0, form=([0, .5, 1], [0.35, 0.7, 1.5])), room=0.2)
    p.put(k["stripes"], purr(k["hush"] - k["stripes"], 0.10, 49, form=([0, .5, 1], [0.3, 0.8, 1.8])), room=0.1)
    # Her three notes, once, from very far.
    for i, n in enumerate((0, 2, 7)): p.put(k["stripes"] + i * 0.55, section("horn", D - 12 + n, 0.55 if i < 2 else 1.9, 0.055, players=2, attack=0.10, release=1.2, bright=0.1), room=1.2, dry=0.35)
    # A heart that gets faster.
    x, step = k["stripes"] + 0.2, 1.5
    while x < k["hush"] - 0.12:
        u = (x - k["stripes"]) / (k["hush"] - k["stripes"]); g = 0.10 + 0.42 * u ** 1.6
        p.put(x, drum(g, 50 + 8 * u, 0.55, 0.15 + 0.4 * u), room=0.4)
        if step > 0.4: p.put(x + 0.24, drum(g * 0.5, 54, 0.4, 0.15), room=0.4)
        x += step; step = max(0.125, step * 0.86)
    # The same three notes, small and quick, going round and climbing.
    x = k["hill"]; i = 0
    while x < k["hush"] - 0.05:
        u = (x - k["hill"]) / (k["hush"] - k["hill"]); lift = (0, 0, 3, 3, 5, 5, 7, 8, 10, 12, 12)[min(10, int(u * 11))]
        n = (0, 2, 7, 2)[i % 4]
        for oct_, g in [(-24, 1.0), (-12, 0.8 * u + 0.25), (0, max(0, u - 0.45) * 1.5)]:
            if g > 0: p.put(x, section("strings", D + oct_ + n + (lift if oct_ else lift), 0.10, (0.035 + 0.085 * u) * g * (1.3 if i % 4 == 0 else 0.9), players=4, attack=0.012, release=0.12, vib=0, bright=0.5 + 0.5 * u), room=0.3)
        x += 0.15; i += 1
    dur = k["hush"] - k["under"] + 1.5
    for j, (a, b) in enumerate([(50, 58), (57, 65), (62, 70), (65, 74)]):         # voices that slide up into each other
        t0 = k["under"] - 1.5
        for q in range(5): p.put(t0 + q * dur / 5, section("ah" if q > 1 else "oh", a + (b - a) * q / 4, dur / 5 * 1.12, 0.020 + 0.030 * q, players=5, attack=0.25, release=0.25, bright=0.15 + 0.17 * q), room=0.6)
    p.put(k["under"] - 2, air(k["hush"] - k["under"] + 2, 0.20, 90, 400, 2500, 9000, 2.4), room=0.3)

    # Up and over. Eight bars from the burst to the tail.
    beat = (slap - burst) / 24.0
    ch = ["Bb", "Gm", "C", "Am", "Bb", "F", "Dm", ("Asus", "A")]
    notes = tune(True, 0, 4) + [(a + 12, n, m) for a, n, m in tune(True, 8, 4)]
    p.put(burst, boom(0.62, 37, 2.6), room=0.5); p.put(burst, shimmer(2.6, 0.55), room=0.5)
    p.put(burst, air(0.05, 0.25, 200, 5000, 200, 9000, 1, 2.2), room=0.6)
    long = lambda kind, loud, pl, br: lambda m, s: section(kind, m, s * 1.0, loud, players=pl, attack=0.055, release=0.45, bright=br, vib=0.07)
    p.melody(burst, beat, notes, long("horn", 0.150, 6, 1.0), up=-12, room=0.5)
    p.melody(burst, beat, notes, long("horn", 0.085, 4, 0.9), up=0, room=0.5)
    p.melody(burst, beat, notes, long("ah", 0.120, 10, 0.9), up=0, room=0.6)
    p.melody(burst, beat, notes, long("ah", 0.060, 6, 0.8), up=12, room=0.7)
    p.melody(burst, beat, notes, long("strings", 0.075, 8, 0.9), up=12, room=0.45)
    p.pad(burst, beat, ch, "ah", 0.040, 60, (1, 1.2), players=6, attack=0.07, bright=0.7)
    p.pad(burst, beat, ch, "horn", 0.036, 53, (1, 1.2), players=4, attack=0.05, bright=0.8)
    p.run(burst, beat, ch, 0.052, 57, (1, 1.2), step=0.25, form=(0, 1, 2, 1, 3, 1, 2, 1, 4, 2, 3, 1))
    p.bass(burst, beat, ch, 0.13, (1, 1.15), bright=0.7)
    p.drums(burst, beat, 8, 0.46, GALLOP, (1, 1.15))
    for b in (2, 4, 6): p.put(burst + b * 3 * beat, shimmer(1.4, 0.20), room=0.4)
    p.put(burst + 4 * 3 * beat, boom(0.34, 40, 1.6), room=0.4)
    p.put(slap - 1.5, air(1.5, 0.16, 300, 1500, 2000, 9000, 2.5), room=0.3)
    # The tail. Then the light comes back into it.
    p.put(slap, boom(0.72, 34, 3.0), room=0.6); p.put(slap, shimmer(3.2, 0.6), room=0.6)
    for q in range(4): p.put(slap + q * 0.011, drum(0.42, 50 + 5 * q, 0.9, 0.7, (q - 1.5) * 0.4), room=0.6)
    fall = ([0, .25, 1], [1, .55, .10])
    for m in (38, 50, 57, 62, 66, 69, 74):
        p.put(slap, section("ah" if m > 55 else "horn", m, 5.0, 0.085 if m > 45 else 0.12, players=7, attack=0.04, release=2.5, bright=0.85, form=fall), room=0.8)
    p.put(k["wave"] - 1.2, air(1.6, 0.13, 200, 900, 1200, 6500, 1.6, 3.6), room=0.5)
    slow = 0.80; at = k["calm"] - 9.2
    for b, off, n, name in bars_of(["G", ("D", "A"), "D"]):
        for m in voices(name, 60): p.put(at + (b * 3 + off) * slow, section("oh", m, n * slow * (2 if b == 2 else 1.05), 0.050, players=6, attack=0.5, release=1.6, bright=0.1), room=0.8)
        p.put(at + (b * 3 + off) * slow, section("low", near(CH[name][0], 38), n * slow * (2 if b == 2 else 1), 0.05, players=1, attack=0.3, release=1.2, vib=0), room=0.2)
    p.melody(at, slow, tune(False, 12, 3), lambda m, s: harp(m, 0.24, 2.4, -0.1), room=0.7)
    p.melody(at, slow, tune(False, 12, 3), lambda m, s: section("strings", m, s * 1.05, 0.040, players=6, attack=0.2, release=1.0, bright=0.15), room=0.7)
    x = slap + 0.7                                       # drops, fewer and fewer
    while x < k["calm"] + 1.0:
        u = (x - slap) / (k["calm"] - slap + 1)
        p.put(x, box(D + int(R.choice([12, 14, 16, 19, 21, 24, 26, 28, 31])), 0.075 * (1 - 0.7 * u) * R.uniform(0.4, 1.2), 1.0, R.uniform(-0.85, 0.85)), room=0.7)
        x += R.exponential(0.10 + 0.55 * u ** 1.5)
    return p, k["calm"]


# ------------------------------------------------------------------ 3: face to face

def face(bars=8):
    beat = 0.80; p = Piece(bars * 3 * beat + 4); ch = MAJOR[:bars]; notes = tune(False, 0, bars)
    p.put(0, purr(bars * 3 * beat + 1.5, 0.10, 49), room=0.12)
    p.pad(0, beat, ch, "oh", 0.030, 60, (0.8, 1.1), players=6, attack=0.6, release=1.2, bright=0.1)
    p.pad(0, beat, ch, "strings", 0.018, 55, (0.8, 1.2), players=6, attack=0.7, release=1.0, bright=0.15)
    p.bass(0, beat, ch, 0.045, (0.8, 1.1), bright=0.15)
    p.melody(0, beat, notes, lambda m, s: section("strings", m, s * 1.03, 0.115, players=2, attack=0.13, release=0.55, vib=0.13, bright=0.45, wide=0.2, slide=-0.35), up=-12, room=0.45)
    p.melody(0, beat, notes, lambda m, s: section("horn", m, s * 1.03, 0.040, players=2, attack=0.16, release=0.6, bright=0.1, wide=0.2), up=-12, room=0.5)
    for bar, up in [(3, 0), (7, 0)][:bars // 4]:                       # three small ones answer, one after the other
        for i, n in enumerate((0, 2, 7)): p.put((bar * 3 + 0.5 + i * 0.5) * beat, box(D + 24 + n, 0.13, 1.6, (-0.6, 0.0, 0.6)[i]), room=0.6)
    for b, off, n, name in bars_of(ch):
        for i, m in enumerate(voices(name, 66)): p.put((b * 3 + off + i * 0.5 * n / 3) * beat, harp(m, 0.075, 2.0, 0.3 - 0.3 * i), room=0.6)
    return p, bars * 3 * beat


# ------------------------------------------------------------------ 4: the ride

def ride():
    beat = 0.5; bar = 3 * beat; p = Piece(44 * bar + 5); at = 0.0
    long = lambda kind, loud, pl, br: lambda m, s: section(kind, m, s * 1.01, loud, players=pl, attack=0.075, release=0.4, bright=br, vib=0.07)
    # Off we go.
    up = ["D", "D", "G", "Asus"]
    p.run(at, beat, up, 0.10, 57, (0.5, 1.1), kind="harp"); p.pad(at, beat, up, "strings", 0.026, 60, (0.4, 1.4), players=6, attack=0.4, bright=0.35)
    p.bass(at, beat, up, 0.07, (0.5, 1.2), bright=0.3); p.drums(at + 2 * bar, beat, 2, 0.22, WALK, (0.6, 1.2)); p.put(at + 3 * bar - 0.5, air(bar + 0.5, 0.09, 200, 900, 2500, 9000, 2.2), room=0.3)
    # First time round.
    at = 4 * bar; ch = MAJOR; notes = tune(False)
    p.put(at, shimmer(1.6, 0.22), room=0.5)
    p.melody(at, beat, notes, long("horn", 0.125, 5, 0.75), up=-12, room=0.45); p.melody(at, beat, notes, long("strings", 0.075, 8, 0.6), up=0, room=0.45)
    p.pad(at, beat, ch, "oh", 0.034, 62, (0.8, 1.2), players=6, attack=0.2, bright=0.3); p.run(at, beat, ch, 0.060, 60, (0.8, 1.15), bright=0.6)
    p.run(at, beat, ch, 0.055, 69, (0.8, 1.1), kind="harp"); p.bass(at, beat, ch, 0.095, (0.9, 1.1), bright=0.45); p.drums(at, beat, 16, 0.30, WALK, (0.8, 1.15))
    p.melody(at + 8 * bar, beat, tune(False, 8, 8), long("ah", 0.065, 8, 0.6), up=0, room=0.6)
    # High up: everything lies below.
    at = 20 * bar; still = ["Bb2", "C2", "Bb2", "C2"]
    p.pad(at, beat, still, "ah", 0.038, 66, (0.8, 1.3), players=8, attack=0.5, release=0.9, bright=0.35); p.pad(at, beat, still, "strings", 0.026, 74, (0.7, 1.3), players=8, attack=0.6, release=0.9, bright=0.3)
    p.bass(at, beat, still, 0.06, bright=0.2); p.put(at, shimmer(2.4, 0.16), room=0.7)
    for i in range(24): p.put(at + i * beat / 2, box(D + (24, 26, 31, 33, 31, 26)[i % 6] + (0 if i // 6 % 2 == 0 else 2) - (12 if i % 6 == 0 else 0), 0.07, 1.4, np.sin(i * 0.9) * 0.7), room=0.7)
    p.put(at + 2.2 * bar, air(1.8 * bar, 0.17, 120, 500, 2500, 9500, 2.4), room=0.3)
    for i in range(12): p.put(at + 3 * bar + i * bar / 12, drum(0.08 + 0.022 * i, 62 + i, 0.35, 0.5), room=0.4)
    # Down again, three steps higher, over the water with everybody.
    at = 24 * bar; p.key = 3
    p.put(at, boom(0.50, 43.6, 2.2), room=0.5); p.put(at, shimmer(2.6, 0.5), room=0.5)
    p.melody(at, beat, notes, long("ah", 0.105, 10, 0.9), up=0, room=0.6); p.melody(at, beat, notes, long("ah", 0.045, 6, 0.7), up=12, room=0.7)
    p.melody(at, beat, notes, long("strings", 0.085, 8, 0.9), up=12, room=0.45); p.melody(at, beat, notes, long("horn", 0.075, 5, 0.9), up=0, room=0.45)
    p.melody(at, beat, COUNTER, long("horn", 0.110, 5, 0.9), up=-24, room=0.45)
    p.pad(at, beat, ch, "ah", 0.030, 61, players=6, attack=0.1, bright=0.6); p.pad(at, beat, ch, "horn", 0.028, 54, players=4, attack=0.08, bright=0.6)
    p.run(at, beat, ch, 0.050, 60, step=0.25, bright=0.9, form=(0, 1, 2, 1, 3, 1, 2, 1, 4, 2, 3, 1)); p.bass(at, beat, ch, 0.12, bright=0.65); p.drums(at, beat, 15, 0.40, GALLOP, (0.9, 1.15))
    for b in (4, 8, 12): p.put(at + b * bar, shimmer(1.6, 0.26), room=0.5); p.put(at + b * bar, boom(0.24, 43.6, 1.3), room=0.4)
    # And softly down at the pier.
    at = 40 * bar
    p.put(at - bar, shimmer(2.0, 0.2), room=0.6)
    for b, name in enumerate(["Bb", "C", "D", "D"]):
        for m in voices(name, 62): p.put(at + b * bar * 1.12, section("oh", m + 3, bar * (1.15 if b < 3 else 1.6), 0.055 * (1 - 0.17 * b), players=8, attack=0.3, release=1.3, bright=0.25), room=0.8)
        p.put(at + b * bar * 1.12, section("strings", near(CH[name][0], 50) + 3, bar * 1.15, 0.06 * (1 - 0.17 * b), players=6, attack=0.25, release=1.2, bright=0.25), room=0.6)
        for i, m in enumerate(voices(name, 62) + [voices(name, 62)[0] + 12]): p.put(at + b * bar * 1.12 + i * 0.25, harp(m + 3, 0.15 * (1 - 0.12 * b), 2.2, 0.4 - 0.25 * i), room=0.7)
    return p, 44 * bar + 0.6


# ------------------------------------------------------------------ 5: goodbye

def goodbye():
    beat = 0.86; p = Piece(26); p.key = 3; notes = tune(False, 8, 7)[:0] + tune(False, 12, 3)
    p.put(0, purr(17, 0.09, 49, form=([0, .5, 1], [1, 0.8, 0.0])), room=0.15)
    p.melody(0.4, beat, notes, lambda m, s: box(m, 0.19, 2.6, 0.0), up=12, room=0.7)
    for b, off, n, name in bars_of(["G", ("D", "A"), "D"]):
        for m in voices(name, 60): p.put(0.4 + (b * 3 + off) * beat, section("oh", m + 3, n * beat * (2.2 if b == 2 else 1.05), 0.038, players=6, attack=0.6, release=2.2, bright=0.05), room=0.9)
    for i, n in enumerate((0, 2, 7)): p.put(0.4 + (11.0 + i * 1.0 + 0.12 * i * i) * beat, box(D + 3 + 12 + n, 0.12 - 0.02 * i, 3.0, (-0.5, 0, 0.5)[i]), room=0.9)
    return p, 20.0


# ------------------------------------------------------------------ into files

# How long each part is until the next one begins, whether it can go round, and how loud each stretch of it is, in dB.
PARTS = {"call": (31.2, False, [(0, 9, -31), (9, 18, -26.5), (18, 27, -22.5)]), "leap": (35.0, False, [(0, 6, -33), (6, 12.4, -19.5), (13.0, 28.0, -11.5), (29.5, 35.0, -22.5)]), "face": (19.2, True, [(0, 19.2, -23.5)]),
         "ride": (66.6, False, [(0, 6, -21), (6, 30, -16.5), (30, 36, -20), (36, 60, -12), (61, 66, -21.5)]), "goodbye": (20.0, False, [(0, 17, -28)])}


def finish(name, y):
    long, _, plan = PARTS[name]; y = ride_the_fader(tone(y), plan, 0.9)
    return y * np.clip((y.shape[1] - np.arange(y.shape[1])) / SR / 1.5, 0, 1)


def play(name):
    p, _ = globals()[name](); return name, finish(name, p.mix([(MARKS["hush"], MARKS["burst"], 0.30)] if name == "leap" else ()))


def write(folder, name, y):
    here = os.path.join(folder, "great_" + name); save(here + ".wav", y)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", here + ".wav", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "6", here + ".ogg"], check=True); os.remove(here + ".wav")


def write_all(folder, made):
    for name, y in made.items():
        y = limit(y); write(folder, name, y)
        if PARTS[name][1]:                                     # to go round: what rings over the end belongs to the beginning
            n = int(PARTS[name][0] * SR); over = y[:, n:2 * n]; r = y[:, :n].copy(); r[:, :over.shape[1]] += over; write(folder, name + "_round", r)


if __name__ == "__main__":
    with Pool(4) as pool: made = dict(pool.map(play, list(PARTS), 1))
    write_all(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sounds"), made)
