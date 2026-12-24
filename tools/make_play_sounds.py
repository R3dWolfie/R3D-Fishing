#!/usr/bin/env python3
"""Music with instruments, skipping stones and kites: writes assets/sounds/play and four small
sounds, and nothing else. Needs numpy and ffmpeg.

    tools/make_play_sounds.py            make everything, then check it
    tools/make_play_sounds.py --check    only measure what is there

A song is a list of bars. A note is its name and octave, and after a colon how many beats it
lasts: "g5:2". A rest is "-". Bars that don't add up are refused. The guitar and the rhythm are
worked out from the chords and from small patterns, so to change a song change its lines below.
Its beats, speed and key stand in src/play/tunes.gd too; tests/play.gd compares them.
"""
import pathlib, subprocess, sys, wave
import numpy as np

SR = 24000
HERE = pathlib.Path(__file__).resolve().parent.parent
SOUNDS = HERE / "assets" / "sounds"
OUT = SOUNDS / "play"
INSTRUMENTS = ("guitar", "flute", "drum", "rattle")

# ------------------------------------------------------------------ the songs
# beat: seconds. bar: beats in one. strong: the beats that carry the bar.
# pick, for the guitar, one letter for each half beat (or beat, where `grid` is 1): b the bass,
# f the fifth in the bass, 1 2 3 the notes of the chord from below, t the chord note under the tune.
# drum: L and l deep, H and h high, s a brush over the leaf. rattle: X and x, o a slow roll.

SONGS = {
    # The sun comes up, somebody yawns.
    "morning": dict(beat=60 / 92, bar=4, strong=(0, 2), grid=0.5, chords="""
        G | D | Em | C | G | D | C | D | Em | Bm | C | G | Am | D | G C | G""", flute="""
        b4:1.5 d5:.5 g5:2 | f#5 e5:.5 d5:.5 a4:2 | b4 e5 g5:1.5 f#5:.5 | e5:3 - |
        d5:1.5 g5:.5 b5:2 | a5 g5:.5 f#5:.5 d5:2 | e5 g5 e5 c5 | d5:3 - |
        g5 f#5:.5 g5:.5 b5:2 | f#5 d5 b4:2 | c5 e5 g5 a5 | b5:1.5 a5:.5 g5:2 |
        a5 g5:.5 e5:.5 c5:2 | d5 f#5 a5:2 | g5 d5 e5 c5 | d5 b4 g4:2""",
        pick="b 1 t 2 f 1 t 3", drum="L . s h l . h .", rattle="x . X . x . X x"),
    # Out past the buoy and round again, six to the bar.
    "sailing": dict(beat=0.30, bar=6, strong=(0, 3), grid=1, chords="""
        D | D | C | G | D | D | A | A | Bm | G | D | A | Bm | G | A | D""", flute="""
        d5:2 f#5 a5:3 | a5 b5 a5 f#5:3 | g5:2 e5 c5:3 | b4 c5 b4 g4:3 |
        d5:2 f#5 a5:3 | a5 b5 c6 a5:3 | b5:2 a5 e5:3 | e5 f#5 g5 e5:3 |
        f#5:2 d5 b5:3 | b5 a5 g5 d5:3 | f#5:2 a5 d6:3 | c#6 b5 a5 e5:3 |
        f#5:2 g5 f#5 e5 d5 | b4:2 d5 g5:3 | f#5 e5 d5 c#5 d5 e5 | d5:5 -""",
        pick="bt 1 2 ft 2 3", drum="L . h l h h", rattle="X . x X . x"),
    # For the evening, and for two: a bar is one sway of the slow dance (Sweet.BEAT).
    "slow": dict(beat=0.60, bar=3, strong=(0,), grid=0.5, chords="""
        F | Dm | Bb | C | F | Am | Bb | C7 | Dm | Am | Bb | F | Gm | C7 | F | F""", flute="""
        a4:2 c5 | f5:2 e5 | d5:2 f5 | e5 c5:2 | a5:2 g5 | e5:2 c5 | d5 f5 g5 | e5:3 |
        f5:2 a5 | c6:2 a5 | bb5 a5 f5 | a5:2 c5 | d5 g5 bb5 | bb5 g5 e5 | f5:2 a4 | f5:3""",
        pick="b . 1t 2 3 2", drum="L . s . h .", rattle="x . o . x ."),
    # Shoes off, tail up.
    "merry": dict(beat=60 / 126, bar=4, strong=(0, 2), grid=0.5, chords="""
        D | D | G | D | D | D | A | A | D | D | G | D | G D | A | D A | D""", flute="""
        d5:.5 f#5:.5 a5:.5 f#5:.5 b5:.5 a5:.5 f#5:.5 d5:.5 | f#5:.5 e5:.5 d5:.5 e5:.5 f#5 a5 |
        b5:.5 g5:.5 d5:.5 g5:.5 b5 g5 | a5:.5 f#5:.5 d5:.5 f#5:.5 a5 f#5 |
        d5:.5 f#5:.5 a5:.5 f#5:.5 b5:.5 a5:.5 f#5:.5 d5:.5 | f#5:.5 e5:.5 d5:.5 e5:.5 f#5 d5 |
        e5:.5 f#5:.5 e5:.5 c#5:.5 a4:.5 b4:.5 c#5:.5 d5:.5 | e5 e5:.5 f#5:.5 e5 a4 |
        d6 a5:.5 b5:.5 a5:.5 f#5:.5 d5:.5 f#5:.5 | a5 f#5:.5 g5:.5 f#5:.5 e5:.5 d5 |
        g5:.5 a5:.5 b5:.5 g5:.5 d6 b5 | a5:.5 b5:.5 a5:.5 f#5:.5 d5 f#5 |
        g5:.5 f#5:.5 g5:.5 b5:.5 a5:.5 g5:.5 f#5:.5 a5:.5 | g5:.5 f#5:.5 e5:.5 f#5:.5 g5:.5 e5:.5 c#5:.5 e5:.5 |
        f#5:.5 a5:.5 d6:.5 a5:.5 e5:.5 c#5:.5 a4:.5 c#5:.5 | d5 f#5 d5 -""",
        pick="b . 23t 1 f . 23t 2", drum="L . h h l l H .", rattle="X x x x X x x x"),
    # Everybody's asleep but the one who sings it.
    "lullaby": dict(beat=0.42, bar=6, strong=(0, 3), grid=1, chords="""
        C | Am | F | G | C | Em | F | G | Am | F | C G | C""", flute="""
        g5:3 e5:3 | a5:2 g5 e5:3 | f5:2 e5 c5:3 | d5:5 - |
        g5:3 e5:3 | b5:2 a5 g5:3 | a5:2 g5 f5:2 e5 | g5:3 d5:2 - |
        c5:2 d5 e5:3 | a5:2 g5 f5:3 | e5:3 d5:3 | c5:5 -""",
        pick="b 1 2 t 2 1", drum="l . . s . .", rattle="o . . x . ."),
}

# The bass, then three notes of the chord from below. All of them lie on a small guitar.
CHORDS = {
    "G": "g2 b3 d4 g4", "D": "d3 a3 d4 f#4", "Em": "e3 b3 e4 g4", "C": "c3 c4 e4 g4", "Am": "a2 c4 e4 a4", "Bm": "b2 b3 d4 f#4",
    "A": "a2 a3 c#4 e4", "F": "f3 a3 c4 f4", "Dm": "d3 a3 d4 f4", "Bb": "bb2 bb3 d4 f4", "C7": "c3 c4 e4 bb4", "Gm": "g2 bb3 d4 g4",
}
# Notes to pick yourself: recorded here and there, the game bends them to the ones between.
SINGLES = {"guitar": ("eb3", "bb3", "f4", "c5"), "flute": ("eb4", "bb4", "f5", "c6"), "drum": ("L", "h", "s"), "rattle": ("X", "x", "o")}
# How loud each part is in the band. Four together stay under the top.
MIX = {"guitar": 0.29, "flute": 0.13, "drum": 0.245, "rattle": 0.085}

NAMES = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}


def midi(name):
    step = NAMES[name[0]]
    rest = name[1:]
    if rest[0] == "#": step += 1; rest = rest[1:]
    elif rest[0] == "b" and len(rest) > 1: step -= 1; rest = rest[1:]
    return 12 * (int(rest) + 1) + step


def hz(m): return 440.0 * 2 ** ((m - 69) / 12)


def lines(text): return [bar.split() for bar in text.replace("\n", " ").split("|")]


def melody(song):
    """[(beat, midi, beats)] of the flute."""
    out = []
    for n, bar in enumerate(lines(song["flute"])):
        at = 0.0
        for word in bar:
            name, _, held = word.partition(":")
            held = float(held or 1)
            if name != "-": out.append((n * song["bar"] + at, midi(name), held))
            at += held
        if abs(at - song["bar"]) > 1e-6: raise SystemExit(f"bar {n + 1} has {at} beats: {' '.join(bar)}")
    return out


def harmony(song):
    """The chord of every beat."""
    out = []
    for bar in lines(song["chords"]):
        part = song["bar"] // len(bar)
        for name in bar: out += [name] * part
    return out


def picking(song):
    """[(beat, midi, how hard)] of the guitar."""
    out = []
    chords = harmony(song)
    tune = melody(song)
    pattern = song["pick"].split()
    for step in range(int(len(chords) / song["grid"])):
        at = step * song["grid"]
        low, *hand = [midi(n) for n in CHORDS[chords[int(at)]].split()]
        for what in pattern[step % len(pattern)]:
            if what == ".": continue
            if what == "b": out.append((at, low, 1.0))
            elif what == "f": out.append((at, low + 7 if low < 46 else low - 5, 0.8))
            elif what == "t":
                # The highest note of the chord that lies well under the tune: it walks along with it.
                above = [m for a, m, held in tune if a <= at + 1e-6 < a + held] or [m for a, m, _ in tune if a <= at] or [79]
                ladder = [m + 12 * o for m in hand for o in (0, 1)]
                fits = [m for m in ladder if above[-1] - 10 <= m <= above[-1] - 3 and m <= 77]
                out.append((at, max(fits) if fits else hand[-1], 0.9))
            else: out.append((at, hand[int(what) - 1], 0.62))
    return out


def beats(song, which):
    pattern = song[which].split()
    step = song["bar"] / len(pattern)
    total = len(harmony(song))
    return [(n * step, pattern[n % len(pattern)]) for n in range(int(total / step)) if pattern[n % len(pattern)] != "."]


# ------------------------------------------------------------------ the instruments

def span(seconds): return np.arange(int(SR * seconds)) / SR


def soft(y, attack):                                       # no click at the start
    return 0.5 - 0.5 * np.cos(np.pi * np.minimum(1, y / attack))


def fade(x, seconds=0.03):                                 # and none at the end
    n = min(len(x), int(SR * seconds))
    x[-n:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(1, n + 1) / n)
    return x


def band(x, low, high):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(f / (1 + (low / np.maximum(k, 1e-3)) ** 4) / (1 + (k / high) ** 4), len(x))


def guitar(m, r, hard=1.0):
    """A nut with three strings: warm, short, a little wooden knock in front."""
    f = hz(m)
    ring = 0.95 * (220 / f) ** 0.45
    y = span(min(2.6, ring * 4.0))
    out = np.zeros(len(y))
    for k in range(1, 13):
        if f * k > SR * 0.42: break
        loud = abs(np.sin(np.pi * k * 0.23)) / k ** 1.35 * np.exp(-0.10 * k * (1.4 - 0.4 * hard))
        out += loud * np.sin(2 * np.pi * f * k * (1 + 0.00006 * k * k) * y) * np.exp(-y / (ring / (1 + 0.42 * (k - 1))))
    out *= soft(y, 0.0035)
    knock = band(r.uniform(-1, 1, len(y)), 140, 900) * soft(y, 0.002) * np.exp(-y / 0.010)
    return fade(hard * (out + 0.20 * knock), 0.08)


def flute(m, held, r):
    """Blown over a reed: a breath, a round tone, and a slow shimmer when it lasts."""
    f = hz(m)
    y = span(held + 0.09)
    n = len(y)
    shimmer = np.clip((y - 0.28) / 0.35, 0, 1)
    turn = 2 * np.pi * np.cumsum(f * (1 + 0.0035 * shimmer * np.sin(2 * np.pi * 4.8 * y))) / SR
    shape = soft(y, 0.055) * np.where(y < held, 1.0, 0.5 + 0.5 * np.cos(np.pi * np.clip((y - held) / 0.088, 0, 1)))
    swell = 0.86 + 0.14 * np.sin(np.pi * np.clip(y / held, 0, 1))
    tone = np.sin(turn) + 0.20 * np.sin(2 * turn + 0.4) + 0.10 * np.sin(3 * turn + 1.1) + 0.03 * np.sin(4 * turn)
    air = band(r.uniform(-1, 1, n), f * 0.8, min(f * 3.2, 9000))
    puff = band(r.uniform(-1, 1, n), 900, 5200) * soft(y, 0.012) * np.exp(-y / 0.040)
    return fade(shape * (swell * tone + 0.10 * air * (0.6 + 0.4 * swell)) + 0.16 * puff * shape, 0.02)


def drum(what, r):
    """A stump with a leaf over it: the flat of a paw, a finger at the rim, a brush over it."""
    hard = 1.0 if what.isupper() else 0.62
    kind = what.lower()
    if kind == "l":
        y = span(0.62)
        turn = 2 * np.pi * np.cumsum(88 + 46 * np.exp(-y / 0.030)) / SR
        body = np.sin(turn) * np.exp(-y / 0.135) + 0.32 * np.sin(1.59 * turn) * np.exp(-y / 0.060)
        leaf = band(r.uniform(-1, 1, len(y)), 260, 2100) * np.exp(-y / 0.014)
        return fade(hard * soft(y, 0.003) * (body + 0.16 * leaf), 0.06)
    if kind == "h":
        y = span(0.34)
        turn = 2 * np.pi * np.cumsum(228 + 40 * np.exp(-y / 0.012)) / SR
        body = np.sin(turn) * np.exp(-y / 0.055) + 0.40 * np.sin(1.51 * turn) * np.exp(-y / 0.032)
        leaf = band(r.uniform(-1, 1, len(y)), 700, 3600) * np.exp(-y / 0.010)
        return fade(hard * soft(y, 0.002) * (0.72 * body + 0.18 * leaf), 0.05)
    y = span(0.30)
    return fade(0.34 * band(r.uniform(-1, 1, len(y)), 500, 3000) * np.sin(np.pi * np.minimum(1, y / 0.24)) ** 2, 0.03)


def rattle(what, r):
    """A string of small shells: each grain is one shell against the next."""
    long = 0.42 if what == "o" else 0.17
    y = span(long + 0.10)
    out = np.zeros(len(y))
    for _ in range(46 if what == "o" else 26):
        # Most of them land together, some come after.
        at = r.beta(2.2, 2.6) * long if what == "o" else min(long, abs(r.normal(0.018, 0.022)) + (r.random() < 0.3) * r.uniform(0.02, 0.10))
        i = int(at * SR)
        g = span(0.05)[: len(y) - i]
        f = r.uniform(2300, 6400)
        out[i:i + len(g)] += r.uniform(0.3, 1.0) * np.sin(2 * np.pi * f * g + r.uniform(0, 6)) * soft(g, 0.0012) * np.exp(-g / r.uniform(0.004, 0.012))
    return fade((1.0 if what == "X" else 0.62 if what == "x" else 0.50) * out * soft(y, 0.004) * 0.34, 0.03)


# ------------------------------------------------------------------ putting a song together

def room(x, r, wet):
    """A little wood round it, folded over the end so the loop has no seam."""
    n = len(x)
    tail = np.zeros(n)
    for _ in range(160):
        i = int(r.uniform(0.011, 0.75) * SR); tail[i] += r.choice([-1, 1]) * np.exp(-i / SR / 0.20)
    k = np.fft.rfftfreq(n, 1 / SR)
    back = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(tail) / (1 + (k / 2400) ** 2), n)
    return x + wet * back / (np.max(np.abs(back)) + 1e-9) * np.max(np.abs(x))


def length(song): return int(round(len(harmony(song)) * song["beat"] * SR))


def stem(name, which):
    song = SONGS[name]
    r = np.random.default_rng([ord(c) for c in name + which])
    mix = np.zeros(length(song))
    def put(at, sound, loud=1.0):
        np.add.at(mix, (int(round(at * song["beat"] * SR)) + np.arange(len(sound))) % len(mix), loud * sound)
    if which == "flute":
        for at, m, held in melody(song): put(at, flute(m, held * song["beat"] * 0.97, r), 0.92 if at % song["bar"] else 1.0)
    elif which == "guitar":
        for at, m, hard in picking(song): put(at, guitar(m, r, hard), r.uniform(0.95, 1.0))
    elif which == "drum":
        for at, what in beats(song, "drum"): put(at, drum(what, r), r.uniform(0.92, 1.0))
    else:
        for at, what in beats(song, "rattle"): put(at, rattle(what, r), r.uniform(0.85, 1.0))
    return room(mix, r, {"guitar": 0.14, "flute": 0.20, "drum": 0.08, "rattle": 0.08}[which])


def level(which):
    """One loudness for an instrument in all songs."""
    return max(np.max(np.abs(stem(name, which))) for name in SONGS)


def ogg(path, x):
    raw = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                    "-c:a", "libvorbis", "-q:a", "2", str(path)], input=raw, check=True)


def back(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "s16le", "-ar", str(SR), "-ac", "1", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<i2") / 32768


def single(which, name):
    r = np.random.default_rng([ord(c) for c in which + name])
    if which == "guitar": return guitar(midi(name), r)
    if which == "flute": return flute(midi(name), 0.62, r)
    return drum(name, r) if which == "drum" else rattle(name, r)


def make():
    OUT.mkdir(exist_ok=True)
    for which in INSTRUMENTS:
        top = level(which)
        for name in SONGS: ogg(OUT / f"{name}_{which}.ogg", stem(name, which) / top * MIX[which] * 2.0)
        loud = max(np.max(np.abs(single(which, n))) for n in SINGLES[which])
        for n in SINGLES[which]: ogg(OUT / f"note_{which}_{SINGLES[which].index(n)}.ogg", single(which, n) / loud * MIX[which] * 2.0)
    small()


def small():
    """Stones on water and paper in the wind."""
    r = np.random.default_rng(91)
    def wav(name, x, peak):
        x = x / np.max(np.abs(x)) * peak
        with wave.open(str(SOUNDS / f"{name}.wav"), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
    # One hop: a round drop of water that jumps up, and a lick of spray.
    y = span(0.24)
    turn = 2 * np.pi * np.cumsum(520 + 420 * np.clip(y / 0.055, 0, 1) ** 1.6) / SR
    wav("skip", fade(np.sin(turn) * soft(y, 0.004) * np.exp(-y / 0.036) + 0.22 * band(r.uniform(-1, 1, len(y)), 1500, 6500) * soft(y, 0.003) * np.exp(-y / 0.022)), 0.42)
    # And the last: it goes under.
    y = span(0.50)
    turn = 2 * np.pi * np.cumsum(170 + 260 * np.clip((y - 0.05) / 0.13, 0, 1) ** 2) / SR
    wav("skip_sink", fade(np.sin(turn) * soft(y, 0.010) * np.exp(-y / 0.085) + 0.16 * band(r.uniform(-1, 1, len(y)), 500, 2600) * soft(y, 0.006) * np.exp(-y / 0.07), 0.08), 0.42)
    # Paper that catches the wind, and one tug at it.
    y = span(0.95)
    flap = 0.45 + 0.55 * np.abs(np.sin(2 * np.pi * np.cumsum(5.5 + 5.0 * np.exp(-y / 0.3)) / SR))
    wav("kite_up", fade(band(r.uniform(-1, 1, len(y)), 380, 3400) * flap * np.sin(np.pi * np.minimum(1, y / 0.95)) ** 0.8, 0.10), 0.32)
    y = span(0.34)
    wav("kite_tug", fade(band(r.uniform(-1, 1, len(y)), 320, 2600) * soft(y, 0.02) * np.exp(-y / 0.075) * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 13 * y))), 0.05), 0.30)


# ------------------------------------------------------------------ measuring

def pitch(x, near):
    """The frequency near `near`, from the strongest peak of a long window."""
    pad = 1 << 18
    s = np.abs(np.fft.rfft(x * np.hanning(len(x)), pad))
    lo, hi = int(near * 2 ** (-1 / 12) * pad / SR), int(near * 2 ** (1 / 12) * pad / SR) + 1
    i = lo + int(np.argmax(s[lo:hi]))
    a, b, c = np.log(s[i - 1:i + 2] + 1e-12)
    return (i + 0.5 * (a - c) / (a - 2 * b + c)) * SR / pad


def cents(got, want): return 1200 * np.log2(got / want)


def check():
    bad = []
    def ok(good, text):
        print(("  ok   " if good else "  BAD  ") + text)
        if not good: bad.append(text)
    r = np.random.default_rng(1)
    used = {"guitar": set(), "flute": set()}
    for name, song in SONGS.items():
        used["guitar"] |= {m for _, m, _ in picking(song)}; used["flute"] |= {m for _, m, _ in melody(song)}
    off = [(abs(cents(pitch(guitar(m, r)[: int(0.5 * SR)], hz(m)), hz(m))), "guitar", m) for m in used["guitar"]]
    off += [(abs(cents(pitch(flute(m, 0.5, r), hz(m)), hz(m))), "flute", m) for m in used["flute"]]
    ok(max(off)[0] < 5, f"{len(off)} notes measured, the worst is {max(off)[0]:.1f} cents off ({max(off)[1]} {max(off)[2]})")
    for name, song in SONGS.items():
        # In the finished files: the tune is really there, at its place.
        x = back(OUT / f"{name}_flute.ogg")
        worst = 0.0
        for at, m, held in melody(song):
            i = int((at * song["beat"] + 0.05) * SR); part = x[i:i + int(max(0.16, held * song["beat"] - 0.08) * SR)]
            if len(part) > 2000: worst = max(worst, abs(cents(pitch(part, hz(m)), hz(m))))
        ok(worst < 14, f"{name}: every note of the flute is where it should be, {worst:.1f} cents at most")
        stems = {w: back(OUT / f"{name}_{w}.ogg") for w in INSTRUMENTS}
        sizes = {len(s) for s in stems.values()}
        ok(sizes == {length(song)}, f"{name}: four parts, {length(song) / SR:.3f} s each")
        for w, s in stems.items():
            step = np.abs(np.diff(s)); seam = abs(s[0] - s[-1])
            ok(seam < max(0.03, np.percentile(step, 99.5)), f"{name} {w}: the end meets the beginning ({seam:.4f}, steps up to {np.max(step):.3f})")
        four = sum(stems.values())
        ok(np.max(np.abs(four)) < 0.98, f"{name}: four together reach {np.max(np.abs(four)):.2f}, loudness {np.sqrt(np.mean(four ** 2)):.3f}")
        # No two notes a half step apart where the bar leans on them.
        clash = []
        plucked = picking(song)
        for b in range(len(harmony(song))):
            if b % song["bar"] not in song["strong"]: continue
            low = [m for at, m, _ in plucked if b - 1e-6 <= at < b + 0.5]
            high = [m for at, m, held in melody(song) if at <= b + 1e-6 < at + held]
            clash += [(b, a, c) for a in low for c in high if abs(a - c) in (1, 13, 25)]
        ok(not clash, f"{name}: no half steps on the strong beats {clash[:3]}")
        # One guitar note right after another in the bass doesn't leave the chord.
        wrong = [m for at, m, _ in plucked if (m % 12) not in {midi(n) % 12 for n in CHORDS[harmony(song)[int(at)]].split()} | {(midi(CHORDS[harmony(song)[int(at)]].split()[0]) + 7) % 12}]
        ok(not wrong, f"{name}: the guitar stays in its chords")
    for w in INSTRUMENTS:
        for i, n in enumerate(SINGLES[w]):
            x = back(OUT / f"note_{w}_{i}.ogg")
            edge = max(abs(x[0]), abs(x[-1]))
            good = edge < 0.022 and np.max(np.abs(x)) < 0.8
            words = ""
            if w in ("guitar", "flute"):
                c = cents(pitch(x, hz(midi(n))), hz(midi(n))); good = good and abs(c) < 6; words = f", {c:+.1f} cents"
            ok(good, f"single {w} {n}: starts and ends at {edge:.4f}{words}")
    def loud(path):
        with wave.open(str(path)) as f: x = np.frombuffer(f.readframes(f.getnframes()), "<i2") / 32768
        return np.sqrt(np.mean(x ** 2)), np.max(np.abs(x))
    for old in ("record_boat", "record_crabs", "slow_dance"): print("       for comparison %s: loudness %.3f, top %.2f" % ((old,) + loud(SOUNDS / f"{old}.wav")))
    for w in INSTRUMENTS:
        x = [back(OUT / f"{n}_{w}.ogg") for n in SONGS]
        print("       %-7s loudness %s" % (w, " ".join("%.3f" % np.sqrt(np.mean(s ** 2)) for s in x)))
    size = sum(p.stat().st_size for p in OUT.glob("*.ogg")) + sum((SOUNDS / f"{n}.wav").stat().st_size for n in ("skip", "skip_sink", "kite_up", "kite_tug"))
    ok(size < 3_000_000, f"everything together: {size / 1e6:.2f} MB")
    print("RESULT ok" if not bad else f"RESULT {len(bad)} bad")
    return not bad


if __name__ == "__main__":
    if "--check" not in sys.argv: make()
    sys.exit(0 if check() else 1)
