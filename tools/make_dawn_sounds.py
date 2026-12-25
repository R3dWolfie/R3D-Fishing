#!/usr/bin/env python3
"""The small boat, the still sea and the morning after: writes assets/sounds/dawn_*.wav and nothing
else. Needs numpy.

    tools/make_dawn_sounds.py            make everything, then check it
    tools/make_dawn_sounds.py --check    only measure what is there
"""
import pathlib, sys, wave
import numpy as np

SR = 24000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(1612)


def t_(seconds):
    return np.arange(int(SR * seconds)) / SR


def smooth(x, hz):
    """A soft low pass: what's above hz gets lost. Twice, so it's steep enough."""
    a = 1.0 - np.exp(-2 * np.pi * hz / SR)
    if np.isscalar(a):
        a = np.full(len(x), a)
    for _ in range(2):
        out = np.empty_like(x)
        y = 0.0
        for i in range(len(x)):
            y += a[i] * (x[i] - y)
            out[i] = y
        x = out
    return x


def band(x, low, high):
    """Everything between two pitches, done in one go on the whole sound."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    s = np.fft.rfft(x)
    keep = 1 / (1 + (f / high) ** 6) * (1 - 1 / (1 + (f / max(low, 1e-3)) ** 4))
    return np.fft.irfft(s * keep, len(x))


def noise(seconds):
    return rng.standard_normal(int(SR * seconds))


def bell(t, at, wide):
    return np.exp(-((t - at) / wide) ** 2)


def fade(x, head=0.01, tail=0.05):
    n = int(SR * head)
    m = int(SR * tail)
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n) ** 1.5
    x[-m:] *= np.linspace(1, 0, m) ** 1.5
    return x


def loop(x, over=1.0):
    """The end runs into the beginning, so one can't hear where it starts."""
    n = int(SR * over)
    k = np.linspace(0, 1, n)
    head = x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k)
    return np.concatenate([head, x[n:-n]])


def save(name, x, peak=0.7):
    x = x / max(np.abs(x).max(), 1e-9) * peak
    with wave.open(str(OUT / f"dawn_{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def knock(t, at, pitch, hard=1.0, long=0.05):
    """Wood on wood."""
    d = t - at
    on = d >= 0
    d = np.where(on, d, 0)
    tone = np.sin(2 * np.pi * pitch * d) + 0.5 * np.sin(2 * np.pi * pitch * 2.31 * d + 0.4) + 0.25 * np.sin(2 * np.pi * pitch * 3.9 * d)
    return on * tone * np.exp(-d / long) * hard


def creak(seconds, pitch, slow):
    """A stick that turns in a rope: lots of little slips, not quite regular."""
    t = t_(seconds)
    out = np.zeros(len(t))
    at = 0.05
    while at < seconds - 0.1:
        share = at / seconds
        out += knock(t, at, pitch * (1 + 0.12 * np.sin(share * 5)) * rng.uniform(0.96, 1.05), rng.uniform(0.5, 1.0) * np.sin(np.pi * share) ** 0.7, 0.011)
        at += slow * rng.uniform(0.75, 1.3) * (1.4 - share * 0.6)
    return out


def oar(turn):
    t = t_(1.25)
    # Pushed through the water: it swells, bubbles a little, and lets go.
    push = band(noise(1.25), 180, 1500) * (bell(t, 0.42, 0.20) + 0.35 * bell(t, 0.78, 0.16))
    push *= 1 + 0.5 * smooth(noise(1.25), 14) / 0.05 * 0.4
    drops = np.zeros(len(t))
    for _ in range(7):
        at = rng.uniform(0.62, 1.05)
        d = np.clip(t - at, 0, None)
        f = rng.uniform(700, 1500)
        drops += (t >= at) * np.sin(2 * np.pi * (f * d + 900 * d * d)) * np.exp(-d / 0.022) * rng.uniform(0.2, 0.7)
    wood = np.concatenate([creak(0.8, 330 * turn, 0.021), np.zeros(len(t) - int(SR * 0.8))])
    save(f"oar{1 if turn < 1 else 2}", fade(push / np.abs(push).max() + 0.16 * drops + 0.30 * wood, 0.02, 0.15), 0.6)


def planks():
    """Water under the boards, and the boards."""
    n = 13.0
    t = t_(n)
    x = np.zeros(len(t))
    at = 0.2
    while at < n:
        long = rng.uniform(0.10, 0.24)
        f = rng.uniform(210, 520)
        d = np.clip(t - at, 0, None)
        gulp = (t >= at) * np.sin(2 * np.pi * (f * d + rng.uniform(80, 420) * d * d)) * np.exp(-d / long * 2.2) * np.clip(d / 0.02, 0, 1)
        x += gulp * rng.uniform(0.15, 0.6)
        at += rng.uniform(0.22, 0.95)
    lap = band(noise(n), 160, 900)
    x += lap / np.abs(lap).max() * (0.30 + 0.25 * np.sin(2 * np.pi * t / 3.0)) * 0.7
    for at in (2.3, 5.9, 9.4):
        x += knock(t, at, rng.uniform(120, 160), 0.35, 0.06) + knock(t, at + 0.14, rng.uniform(150, 190), 0.18, 0.05)
    save("planks", loop(band(x, 60, 2600), 1.0), 0.5)


def wind():
    n = 14.0
    t = t_(n)
    low = band(noise(n), 90, 420) * (0.75 + 0.25 * np.sin(2 * np.pi * t / 7.0))
    high = band(noise(n), 500, 1300) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 6.5 + 1.0)) ** 2 * 0.35
    flap = band(noise(n), 60, 260)
    beat = np.clip(np.sin(2 * np.pi * 5.3 * t + 2.2 * np.sin(2 * np.pi * t / 2.3)), 0, 1) ** 3 * (0.4 + 0.6 * np.sin(2 * np.pi * t / 4.6) ** 2)
    save("wind", loop(low + high + flap * beat * 0.8, 1.0), 0.5)


def flap():
    """The sail falls slack: two folds and a sigh."""
    t = t_(1.8)
    x = band(noise(1.8), 70, 520) * (bell(t, 0.18, 0.07) + 0.6 * bell(t, 0.46, 0.09) + 0.3 * bell(t, 0.84, 0.13))
    x += 0.35 * band(noise(1.8), 400, 1700) * bell(t, 0.75, 0.42)
    save("flap", fade(x, 0.02, 0.4), 0.55)


def rush():
    """Very many small tails, all at once, and gone."""
    t = t_(3.6)
    env = np.clip(t / 0.5, 0, 1) ** 1.5 * np.exp(-np.clip(t - 1.1, 0, None) / 0.65)
    x = band(noise(3.6), 900, 4200) * env * 0.45
    for _ in range(260):
        at = rng.gamma(4.0, 0.27)
        if at > 3.3:
            continue
        d = np.clip(t - at, 0, None)
        x += (t >= at) * np.sin(2 * np.pi * rng.uniform(500, 1900) * d * (1 + 2.0 * d)) * np.exp(-d / rng.uniform(0.008, 0.02)) * rng.uniform(0.3, 1.0)
    save("rush", fade(x, 0.05, 0.5), 0.5)


def out():
    """A small flame goes out."""
    t = t_(1.2)
    x = band(noise(1.2), 500, 2600) * np.clip(t / 0.02, 0, 1) * np.exp(-t / 0.13)
    x += 0.35 * band(noise(1.2), 1800, 5200) * np.clip(t / 0.05, 0, 1) * np.exp(-t / 0.38)
    x += 0.8 * np.sin(2 * np.pi * (190 * t - 60 * t * t)) * np.exp(-t / 0.05)
    save("out", fade(x, 0.004, 0.3), 0.45)


def low():
    """Low and warm, for when the sea lies still: slow and even like something asleep. In, a
    little rest, out, a longer rest. No tone stands in it: each beat is a soft little thump that
    dies away by itself, never two quite alike, and air goes along with it. It comes from nothing."""
    n = 14.0
    t = t_(n)
    x = np.zeros(len(t))
    air = np.zeros(len(t))
    # begins, how long, beats a second, how high, how loud
    turns = []
    at = 0.0
    k = 0
    while at < n - 1.5:
        inward = k % 2 == 0
        long = 1.55 if inward else 2.05
        turns.append((at, long, 25.5 if inward else 22.5, 1.12 if inward else 0.92, 0.72 if inward else 1.0))
        at += long + (0.14 if inward else 0.42)
        k += 1
    hiss = band(noise(n), 110, 420)
    hiss /= np.abs(hiss).max()
    for begin, long, rate, high, loud in turns:
        # It swells and sinks again, with no edge on either side.
        d = np.clip((t - begin) / long, 0, 1)
        env = np.sin(np.pi * d ** 0.85) ** 1.25 * loud
        air += hiss * env * (1.0 if high > 1 else 0.8)
        beat = begin
        while beat < begin + long:
            i = int(beat * SR)
            m = min(int(0.16 * SR), len(t) - i)
            if m <= 0:
                break
            q = np.arange(m) / SR
            soft = np.clip(q / 0.009, 0, 1) ** 1.5
            thump = np.zeros(m)
            for f, g, fall in ((58, 0.75, 0.034), (92, 1.0, 0.030), (141, 0.80, 0.024), (205, 0.50, 0.017), (296, 0.24, 0.012), (410, 0.10, 0.008)):
                f = f * high * rng.uniform(0.96, 1.04)
                thump += g * np.sin(2 * np.pi * f * q + rng.uniform(-0.5, 0.5)) * np.exp(-q / fall)
            x[i:i + m] += thump * soft * env[i] * rng.uniform(0.74, 1.10)
            beat += 1.0 / rate * rng.uniform(0.93, 1.07)
    x = x / np.abs(x).max() + air * 0.16
    # From nothing, over the first turns, and it goes the same way.
    whole = np.clip(t / 4.2, 0, 1) ** 1.6 * np.clip((n - t) / 3.0, 0, 1) ** 1.3
    save("low", fade(band(x, 38, 900) * whole, 0.05, 0.3), 0.7)


def rattle():
    """The cup on the thermos, and the pail."""
    n = 5.0
    t = t_(n)
    x = np.zeros(len(t))
    at = 0.03
    while at < n - 0.05:
        f = rng.choice([1850, 2140, 2630])
        d = np.clip(t - at, 0, None)
        x += (t >= at) * (np.sin(2 * np.pi * f * d) + 0.6 * np.sin(2 * np.pi * f * 1.52 * d)) * np.exp(-d / 0.016) * rng.uniform(0.25, 1.0)
        at += rng.uniform(0.034, 0.058)
    x *= 0.55 + 0.45 * np.sin(2 * np.pi * t / 1.0) ** 2
    save("rattle", loop(band(x, 700, 5200), 0.5), 0.35)


def gulls():
    n = 9.0
    t = t_(n)
    x = np.zeros(len(t))
    for start, high, many, loud in ((0.5, 1.0, 4, 0.9), (3.4, 1.18, 3, 0.45), (5.6, 0.93, 5, 0.65)):
        at = start
        for k in range(many):
            long = 0.34 - 0.03 * k
            d = np.clip((t - at) / long, 0, 1)
            on = (t >= at) & (t < at + long)
            # Up quickly and slowly down again.
            f = high * (900 + 620 * np.sin(np.pi * np.clip(d * 1.1, 0, 1)) ** 0.6 - 230 * d)
            ph = 2 * np.pi * np.cumsum(f * on) / SR
            tone = np.sin(ph) + 0.45 * np.sin(2 * ph + 0.3) + 0.22 * np.sin(3 * ph)
            x += on * tone * np.sin(np.pi * d) ** 0.8 * loud * (1 - 0.10 * k)
            at += long + rng.uniform(0.07, 0.13)
    # From some way off, over water.
    wet = x.copy()
    for ms, g in ((83, 0.30), (141, 0.22), (227, 0.15), (331, 0.10)):
        k = int(SR * ms / 1000)
        wet[k:] += g * x[:-k]
    save("gulls", fade(smooth(wet, 2300), 0.02, 0.5), 0.4)


def tune():
    """One small plucked thing, for the first minute, and it takes its time. Our own tune."""
    beat = 0.92
    notes = """
        d4:2 a4 f#4 | b4:3 a4 | g4:2 d4 e4 | f#4:4 |
        d4:2 a4 d5 | c#5:2 b4 a4 | g4 a4 b4:2 | a4:4 |
        b4:2 a4 f#4 | e4:3 d4 | g4 f#4 e4:2 | d4:4 |
        a3:2 d4 e4 | f#4:2 a4:2 | e4 d4 b3:2 | d4:4"""
    names = {"c": 0, "c#": 1, "d": 2, "e": 4, "f": 5, "f#": 6, "g": 7, "a": 9, "b": 11}
    bass = ["d3", "g3", "g3", "d3", "d3", "a3", "g3", "a3", "b3", "g3", "a3", "d3", "a3", "d3", "g3", "d3"]
    n = 16 * 4 * beat + 6
    x = np.zeros(int(SR * n))

    def pitch(name):
        return 440 * 2 ** ((names[name[:-1]] + 12 * (int(name[-1]) + 1) - 69) / 12)

    def pluck(at, f, loud):
        long = 3.2
        t = t_(long)
        tone = np.zeros(len(t))
        for h, g, d in ((1, 1.0, 1.25), (2, 0.34, 0.6), (3, 0.13, 0.35), (4.02, 0.06, 0.2), (5.4, 0.03, 0.08)):
            tone += g * np.sin(2 * np.pi * f * h * t) * np.exp(-t / d)
        tone *= np.clip(t / 0.006, 0, 1)
        i = int(SR * at)
        end = min(len(x), i + len(t))
        x[i:end] += tone[: end - i] * loud

    at = 0.4
    for i, bar in enumerate(b for b in notes.replace("\n", " ").split("|") if b.strip()):
        pluck(at + 0.02, pitch(bass[i]) , 0.42)
        pluck(at + 2 * beat + 0.03, pitch(bass[i]) * 1.5, 0.20)
        when = at
        for word in bar.split():
            name, _, long = word.partition(":")
            pluck(when + rng.uniform(-0.012, 0.018), pitch(name), 0.62 * rng.uniform(0.85, 1.05))
            when += beat * float(long or 1)
        at += 4 * beat
    room = x.copy()
    for ms, g in ((61, 0.22), (113, 0.17), (187, 0.12), (293, 0.08)):
        k = int(SR * ms / 1000)
        room[k:] += g * x[:-k]
    save("tune", fade(smooth(room, 3000), 0.02, 2.0), 0.5)


def morning():
    """Small waves on sand, close to one's ear."""
    n = 17.0
    t = t_(n)
    x = np.zeros(len(t))
    for at in (1.0, 5.1, 9.0, 13.2):
        rise = np.clip((t - at) / 1.1, 0, 1) * np.exp(-np.clip(t - at - 1.1, 0, None) / 0.9)
        x += band(noise(n), 250, 2300) * rise * 0.8
        back = np.clip((t - at - 1.6) / 0.7, 0, 1) * np.exp(-np.clip(t - at - 2.3, 0, None) / 0.8)
        x += band(noise(n), 1500, 5200) * back * 0.24
    save("shore", loop(x + 0.05 * band(noise(n), 200, 900), 1.0), 0.5)


def crackle():
    """Out of the water and over the side: a hand on wood, water that runs off."""
    t = t_(1.7)
    x = band(noise(1.7), 350, 3200) * (bell(t, 0.16, 0.10) + 0.45 * bell(t, 0.62, 0.24))
    for _ in range(26):
        at = rng.uniform(0.5, 1.5)
        d = np.clip(t - at, 0, None)
        x += (t >= at) * np.sin(2 * np.pi * (rng.uniform(600, 1400) * d + 1100 * d * d)) * np.exp(-d / 0.02) * rng.uniform(0.2, 0.9)
    x += knock(t, 0.36, 135, 1.6, 0.05) + knock(t, 0.78, 170, 0.9, 0.05)
    save("aboard", fade(x, 0.01, 0.3), 0.6)


ALL = [lambda: oar(0.93), lambda: oar(1.09), planks, wind, flap, rush, out, low, rattle, gulls, tune, morning, crackle]


def check():
    for f in sorted(OUT.glob("dawn_*.wav")):
        with wave.open(str(f)) as w:
            x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768
            f_ = np.fft.rfftfreq(len(x), 1 / SR)
            p = np.abs(np.fft.rfft(x)) ** 2
            print(f"{f.name:22} {len(x) / w.getframerate():6.2f} s  peak {np.abs(x).max():.2f}  rms {np.sqrt((x ** 2).mean()):.3f}  middle {(f_ * p).sum() / p.sum():6.0f} Hz  over 100 Hz {p[f_ > 100].sum() / p.sum():.2f}  ends {abs(x[0]):.3f} {abs(x[-1]):.3f}")


if __name__ == "__main__":
    if "--check" not in sys.argv:
        for make in ALL:
            make()
    check()
