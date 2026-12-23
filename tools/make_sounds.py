#!/usr/bin/env python3
"""Makes every sound in assets/sounds from scratch. Needs numpy."""
import pathlib, sys, wave
import numpy as np

SR = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(3)

def t(s): return np.arange(int(SR * s)) / SR
def env(x, attack, decay): return np.minimum(1, x / max(attack, 1e-4)) * np.exp(-x / decay)
def sweep(x, f0, f1): return np.sin(2 * np.pi * np.cumsum(np.geomspace(f0, f1, len(x))) / SR)
def noise(n): return rng.uniform(-1, 1, n)
def band(x, lo, hi, loop=False):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(k, 1e-3)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))
def norm(x, peak=0.8): return x / (np.max(np.abs(x)) + 1e-9) * peak
def save(name, x, peak=0.8, fade=True):
    x = norm(x, peak)
    if fade:
        n = min(len(x) // 4, 400); x[-n:] *= np.linspace(1, 0, n)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def scooter():
    x = t(1.0)
    flutter = 0.78 + 0.14 * np.sin(2 * np.pi * 9 * x) + 0.08 * np.sin(2 * np.pi * 17 * x)
    hum = 0.7 * np.sin(2 * np.pi * 94 * x) + 0.24 * np.sin(2 * np.pi * 188 * x)
    wash = band(noise(len(x)), 140, 610)
    save("scooter_whirr", flutter * (hum + 0.32 * wash), 0.40, fade=False)

if sys.argv[1:] == ["--scooter"]:
    scooter()
    sys.exit()

def kitchen():
    random = np.random.default_rng(3)
    x = t(1.24)
    crackle = band(random.uniform(-1, 1, len(x)), 1700, 7800) * (0.55 + 0.22 * np.sin(x * 54))
    for _ in range(31):
        spark = t(random.uniform(0.008, 0.038))
        start = random.integers(0, len(x) - len(spark))
        crackle[start:start + len(spark)] += 0.7 * band(random.uniform(-1, 1, len(spark)), 960, 8800) * env(spark, 0.001, 0.011)
    save("kitchen_sizzle", crackle * np.minimum(1, x / 0.04), 0.43)

    x = t(1.43)
    bubbles = np.zeros(len(x))
    for _ in range(12):
        pop = t(random.uniform(0.045, 0.135))
        start = random.integers(0, len(x) - len(pop))
        pitch = random.uniform(170, 360)
        body = sweep(pop, pitch, pitch * 2.6) + 0.22 * band(random.uniform(-1, 1, len(pop)), 420, 2300)
        bubbles[start:start + len(pop)] += body * env(pop, 0.009, 0.035)
    save("kitchen_bubble", bubbles, 0.46)

    x = t(0.20)
    wood = sweep(x, 410, 140) * env(x, 0.003, 0.033)
    blade = band(random.uniform(-1, 1, len(x)), 1300, 8100) * env(x, 0.001, 0.017)
    save("kitchen_chop", wood + blade * 0.62, 0.63)

    x = t(0.76)
    air = band(random.uniform(-1, 1, len(x)), 430, 5200) * env(x, 0.06, 0.15)
    y = t(0.18)
    land = band(random.uniform(-1, 1, len(y)), 1000, 6400) * env(y, 0.005, 0.048)
    air[-len(y):] += land * 1.21
    save("kitchen_flip", air, 0.54)


if sys.argv[1:] == ["kitchen"]:
    kitchen()
    sys.exit()


def wind_loops():
    random = np.random.default_rng(504)
    x = t(12)
    air = band(random.uniform(-1, 1, len(x)), 85, 630)
    leaves = band(random.uniform(-1, 1, len(x)), 560, 4100)
    flutter = (0.64 + 0.19 * np.sin(2 * np.pi * x * 29 / 12)
               + 0.17 * np.cos(2 * np.pi * x * 43 / 12))
    save("wind", air, 0.43, fade=False)
    save("wind_rustle", leaves * flutter, 0.30, fade=False)


def rain_loops():
    random = np.random.default_rng(574)
    x = t(12)
    scatter = random.uniform(-1, 1, len(x))
    rain = 0.55 * band(scatter, 155, 1700) + 0.25 * band(scatter, 760, 4800)
    for _ in range(210):
        tick = t(random.uniform(0.014, 0.067))
        start = random.integers(len(x))
        drop = sweep(tick, random.uniform(490, 1400), 260) * env(tick, 0.003, 0.011)
        rain[(start + np.arange(len(tick))) % len(x)] += drop * random.uniform(0.035, 0.17)
    save("rain", rain, 0.32, fade=False)
    save("rain_inside", band(rain, 84, 510), 0.29, fade=False)


def walnut():
    x = t(0.23)
    pedal = band(noise(len(x)), 160, 1160) * env(x, 0.012, 0.044)
    pedal += 0.5 * sweep(x, 168, 82) * env(x, 0.006, 0.04)
    save("walnut_pedal", pedal, 0.33)
    x = t(0.41)
    water = np.zeros(len(x))
    for at, pitch, much in [(0.0, 355, 0.42), (0.071, 570, 0.26), (0.18, 395, 0.19)]:
        b = t(0.13)
        start = int(at * SR)
        water[start:start + len(b)] += much * sweep(b, pitch, pitch * 2.5) * env(b, 0.013, 0.025)
    save("walnut_bubbles", water, 0.32)
    x = t(0.57)
    rubbing = band(noise(len(x)), 160, 840) * (0.7 + 0.3 * np.sin(2 * np.pi * 14 * x))
    save("walnut_wood", (rubbing + 0.2 * sweep(x, 102, 69)) * np.sin(np.pi * x / 0.57) ** 1.3, 0.35)
    x = t(1.65)
    chime = sum(vol * np.sin(2 * np.pi * hz * x) * env(x, 0.007, fall)
                for hz, vol, fall in [(451, 0.7, 0.46), (861, 0.3, 0.31), (1236, 0.13, 0.17), (2084, 0.10, 0.08)])
    save("walnut_bell", chime, 0.42)


def acorn():
    # Water running along a wooden side: a soft swell with small gurgles in it.
    own = np.random.default_rng(77)
    x = t(1.25)
    swell = np.sin(np.pi * np.minimum(x / 1.25, 1)) ** 1.6
    wash = band(own.uniform(-1, 1, len(x)), 260, 2100) * swell * (0.8 + 0.2 * np.sin(2 * np.pi * 3.1 * x))
    wash += 0.5 * band(own.uniform(-1, 1, len(x)), 90, 420) * swell
    for _ in range(7):
        b = t(own.uniform(0.05, 0.11)); s = own.integers(int(0.15 * SR), len(x) - len(b) - 1); f0 = own.uniform(300, 620)
        wash[s:s + len(b)] += sweep(b, f0, f0 * 1.8) * np.sin(np.pi * np.linspace(0, 1, len(b))) * own.uniform(0.05, 0.16)
    save("acorn_wash", wash, 0.34)
    # Two gulps and a small breath after.
    x = t(0.72)
    sip = np.zeros(len(x))
    for at, f0 in [(0.02, 210), (0.24, 185)]:
        b = t(0.15); s = int(at * SR)
        sip[s:s + len(b)] += sweep(b, f0, f0 * 2.3) * np.sin(np.pi * b / 0.15) ** 2
        sip[s:s + len(b)] += 0.25 * band(own.uniform(-1, 1, len(b)), 300, 1500) * np.sin(np.pi * b / 0.15) ** 3
    b = t(0.24); s = int(0.45 * SR)
    sip[s:s + len(b)] += 0.22 * band(own.uniform(-1, 1, len(b)), 700, 3200) * np.sin(np.pi * b / 0.24) ** 2
    save("sip", sip, 0.5)


def manta_call():
    x = t(2.7)
    horn = 64 + 29 * np.sin(np.pi * x / 2.7) - 10 * x / 2.7
    phase = 2 * np.pi * np.cumsum(horn) / SR
    breath = np.sin(np.pi * x / 2.7) ** 1.8
    chord = np.sin(phase) + 0.32 * np.sin(2.01 * phase) + 0.14 * np.sin(3.02 * phase)
    undertone = 0.16 * np.sin(phase * 0.502 + 0.23 * np.sin(x * 5.4))
    g = (chord + undertone) * breath * (0.86 + 0.14 * np.cos(2 * np.pi * 1.2 * x))
    save("manta_call", g, 0.52)


OUT.mkdir(parents=True, exist_ok=True)
def animals():
    own = np.random.default_rng(81)
    sound = np.zeros(int(SR * 0.69))
    for at, hz, loud in [(0.018, 340, 0.80), (0.29, 411, 0.57), (0.48, 292, 0.39)]:
        x = t(0.18)
        f = hz * (1 + 0.19 * np.sin(np.pi * x / 0.18)) - 70 * x / 0.18
        phase = 2 * np.pi * np.cumsum(f) / SR
        grains = band(own.uniform(-1, 1, len(x)), 560, 2800)
        body = np.sin(phase) + 0.39 * np.sin(2 * phase) + 0.21 * np.sin(3 * phase)
        start = int(at * SR)
        sound[start:start + len(x)] += loud * (body + grains * 0.35) * env(x, 0.015, 0.058)
    save("duck_talk", sound, 0.53)

    sound = np.zeros(int(SR * 0.59))
    for at, hz, length in [(0.03, 1010, 0.15), (0.21, 1280, 0.11), (0.35, 880, 0.21)]:
        x = t(length)
        f = hz * (0.83 + 0.26 * np.sin(np.pi * x / length)) + np.sin(31 * x) * 57
        phase = 2 * np.pi * np.cumsum(f) / SR
        start = int(at * SR)
        sound[start:start + len(x)] += (np.sin(phase) + 0.23 * np.sin(phase * 2)) * np.sin(np.pi * x / length) ** 1.8
    save("otter_chirp", sound, 0.36)

    x = t(2.3)
    buzz = np.zeros_like(x)
    for i, hz in enumerate([124, 139, 153]):
        f = hz + 7 * np.sin(x * (4.9 + i)) + 3 * np.sin(x * (9.0 + i))
        phase = 2 * np.pi * np.cumsum(f) / SR
        buzz += (np.sin(phase) + 0.38 * np.sin(2 * phase) + 0.19 * np.sin(3 * phase)) * (0.71 + 0.29 * np.sin(x * (7.0 + i)))
    save("bee_hum", buzz * np.sin(np.pi * x / 2.3) ** 1.7, 0.28)


if "--animals" in sys.argv:
    animals()
    sys.exit(0)

if "--acorn" in sys.argv:
    acorn()
    sys.exit(0)
if "--manta" in sys.argv:
    manta_call()
    sys.exit(0)
manta_call()
if "--walnut" in sys.argv:
    walnut()
    sys.exit(0)
if sys.argv[1:] == ["--rain-only"]:
    rain_loops()
    sys.exit(0)
wind_loops()
if sys.argv[1:] == ["--wind-only"]:
    sys.exit(0)
rain_loops()
walnut()

x = t(0.05); save("click", np.sign(np.sin(2 * np.pi * 900 * x)) * np.exp(-x / 0.01), 0.4)
x = t(0.04); save("tick", sweep(x, 1900, 1200) * np.exp(-x / 0.008), 0.5)
x = t(0.035); save("reel", band(noise(len(x)), 1500, 6000) * np.exp(-x / 0.006) + 0.5 * sweep(x, 2400, 1800) * np.exp(-x / 0.006), 0.6)
x = t(0.09); save("step", band(noise(len(x)), 120, 900) * env(x, 0.004, 0.02), 0.7)
x = t(0.35); save("cast", band(noise(len(x)), 700, 4500) * np.sin(np.pi * x / 0.35) ** 2, 0.5)
x = t(0.3); save("plop", sweep(x, 260, 900) * env(x, 0.004, 0.05) + 0.4 * band(noise(len(x)), 500, 4000) * env(x, 0.004, 0.06), 0.7)
x = t(0.9); save("splash", band(noise(len(x)), 350, 5500) * env(x, 0.01, 0.2) + 0.5 * sweep(x, 180, 60) * env(x, 0.005, 0.1), 0.8)
x = t(0.35); save("bite", sweep(x, 520, 190) * env(x, 0.002, 0.08) + 0.7 * band(noise(len(x)), 300, 3500) * env(x, 0.002, 0.07) + 0.5 * np.sign(np.sin(2 * np.pi * 1250 * x)) * np.exp(-x / 0.03), 0.85)
x = t(0.35); save("creak", np.sign(np.sin(2 * np.pi * np.cumsum(70 + 60 * x / 0.35) / SR)) * band(noise(len(x)), 300, 2600) * np.sin(np.pi * x / 0.35), 0.6)
x = t(0.4); save("snap", band(noise(len(x)), 900, 9000) * np.exp(-x / 0.02) + 0.6 * sweep(x, 2600, 300) * np.exp(-x / 0.06), 0.9)
x = t(0.7); save("gasp", band(noise(len(x)), 600, 3800) * np.sin(np.pi * np.minimum(x / 0.5, 1)) ** 1.5, 0.5)
def notes(seq, step, length):
    y = np.zeros(int(SR * (step * len(seq) + length)))
    for i, f in enumerate(seq):
        x = t(length); s = int(i * step * SR)
        y[s:s + len(x)] += (np.sin(2 * np.pi * f * x) + 0.35 * np.sign(np.sin(2 * np.pi * f * x)) + 0.2 * np.sin(4 * np.pi * f * x)) * env(x, 0.004, length / 4)
    return y
save("jingle", notes([523.3, 659.3, 784.0, 1046.5], 0.09, 0.5), 0.6)
save("coin", notes([987.8, 1318.5], 0.07, 0.35), 0.5)
x = t(0.45); save("chomp", band(noise(len(x)), 60, 1400) * env(x, 0.002, 0.06) + sweep(x, 130, 38) * env(x, 0.002, 0.12) + np.roll(band(noise(len(x)), 900, 5000) * env(x, 0.001, 0.02), int(0.09 * SR)), 0.95)
x = t(3.4)
f = 46 + 22 * np.sin(np.pi * x / 3.4) + 5 * np.sin(2 * np.pi * 5.5 * x)
p = 2 * np.pi * np.cumsum(f) / SR
r = np.tanh(3 * (np.sin(p) + 0.6 * np.sin(2.02 * p) + 0.4 * np.sin(3.01 * p))) + 0.9 * band(noise(len(x)), 70, 700) * (0.5 + 0.5 * np.sin(2 * np.pi * 23 * x))
save("roar", r * np.sin(np.pi * np.minimum(1, x / 3.4) ** 0.6) ** 1.3, 0.95)

x = t(0.22); save("chop", band(noise(len(x)), 250, 2200) * env(x, 0.001, 0.035) + 0.9 * sweep(x, 330, 140) * env(x, 0.001, 0.05), 0.85)
x = t(0.3); save("clink", (np.sin(2 * np.pi * 2350 * x) + 0.6 * np.sin(2 * np.pi * 3720 * x)) * np.exp(-x / 0.05) + band(noise(len(x)), 600, 5000) * np.exp(-x / 0.02), 0.6)
x = t(0.7); g = band(noise(len(x)), 150, 2600) * np.exp(-x / 0.16)
for s0 in (0.07, 0.14, 0.2, 0.29, 0.38):
    n0 = int(s0 * SR); b = t(0.06); g[n0:n0 + len(b)] += band(noise(len(b)), 200, 1800) * np.exp(-b / 0.018) * rng.uniform(0.5, 1.0)
save("crumble", g, 0.8)
x = t(1.7); g = band(noise(len(x)), 180, 1500) * np.clip((x - 0.15) / 1.0, 0, 1) ** 2 * (x < 1.2) * 0.35 + np.sign(np.sin(2 * np.pi * np.cumsum(38 + 20 * x) / SR)) * band(noise(len(x)), 200, 1800) * (x < 1.0) * 0.5
n0 = int(1.15 * SR); b = t(0.5); g[n0:n0 + len(b)] += 1.3 * sweep(b, 120, 40) * env(b, 0.002, 0.12) + band(noise(len(b)), 200, 3000) * env(b, 0.002, 0.14)
save("treefall", g, 0.9)
g = np.zeros(int(SR * 0.36))
for s0 in (0.0, 0.13):
    b = t(0.18); n0 = int(s0 * SR); g[n0:n0 + len(b)] += (0.8 * sweep(b, 420, 210) + 0.5 * np.sin(2 * np.pi * 1500 * b) * np.exp(-b / 0.01)) * env(b, 0.001, 0.04) + band(noise(len(b)), 400, 3000) * env(b, 0.001, 0.02)
save("build", g, 0.85)
x = t(0.5); save("door", np.sign(np.sin(2 * np.pi * np.cumsum(95 + 70 * np.sin(2 * np.pi * 1.6 * x)) / SR)) * band(noise(len(x)), 300, 2400) * np.sin(np.pi * x / 0.5) * 0.5 + np.roll(sweep(x, 190, 80) * env(x, 0.001, 0.04), int(0.38 * SR)), 0.6)
x = t(0.5); save("drip", sweep(x, 700, 1500) * env(x, 0.002, 0.03) + 0.35 * np.roll(sweep(x, 700, 1500) * env(x, 0.002, 0.03), int(0.13 * SR)) + 0.15 * np.roll(sweep(x, 700, 1500) * env(x, 0.002, 0.03), int(0.27 * SR)), 0.35)
x = t(0.5); save("eat", band(noise(len(x)), 500, 3600) * (np.exp(-(x % 0.16) / 0.03)), 0.6)
save("pickup", notes([659.3, 880.0], 0.05, 0.18), 0.4)
x = t(0.9); save("pour", band(noise(len(x)), 700, 5200) * np.sin(np.pi * x / 0.9) * (0.6 + 0.4 * np.sin(2 * np.pi * 17 * x)), 0.5)
x = t(1.5); save("saw", (np.tanh(2 * np.sin(2 * np.pi * np.cumsum(330 + 60 * np.sin(np.pi * x / 1.5)) / SR)) * 0.35 + band(noise(len(x)), 1200, 7000) * 0.8) * np.sin(np.pi * x / 1.5) ** 0.6, 0.6)

x = t(2.0); save("spin", (np.tanh(1.5 * np.sin(2 * np.pi * 96 * x)) * 0.5 + band(noise(len(x)), 250, 1600) * 0.5) * np.sin(np.pi * x / 2.0) ** 0.5, 0.35)
x = t(1.8); save("router", (np.sin(2 * np.pi * np.cumsum(410 + 25 * np.sin(2 * np.pi * 1.7 * x)) / SR) * 0.4 + band(noise(len(x)), 900, 5000) * 0.6) * np.sin(np.pi * x / 1.8) ** 0.5, 0.35)
g = np.zeros(int(SR * 1.2)); u = t(1.2)
for i, f in enumerate([392, 523, 440, 587, 494, 659]):      # steppers sing
    b = t(0.19); n0 = int(i * 0.2 * SR); g[n0:n0 + len(b)] += np.tanh(2.5 * np.sin(2 * np.pi * f * b)) * np.sin(np.pi * b / 0.19) ** 0.4
save("print", band(g, 200, 3500), 0.22)
x = t(0.35); save("brush", band(noise(len(x)), 500, 3200) * np.sin(np.pi * x / 0.35) ** 1.5, 0.35)
x = t(0.28); save("squeak", sweep(x, 900, 1700) * np.sin(np.pi * x / 0.28) ** 1.4 + 0.3 * sweep(x, 1800, 3300) * np.sin(np.pi * x / 0.28) ** 2, 0.35)
x = t(5.0); f = 150 + 70 * np.sin(2 * np.pi * x / 5.0 * 1.5) ** 2 + 4 * np.sin(2 * np.pi * 5 * x); p = 2 * np.pi * np.cumsum(f) / SR
g = (np.sin(p) + 0.35 * np.sin(2 * p) + 0.12 * np.sin(3 * p)) * np.sin(np.pi * x / 5.0) ** 1.2
for d, k in ((0.31, 0.4), (0.67, 0.22)): g = g + k * np.roll(g, int(d * SR))
save("song", g, 0.6)


def tune(name, chords, scale, density, seed, bright):
    """Slow pads with a kalimba wandering over them. Loops cleanly."""
    r2 = np.random.default_rng(seed)
    bar = 6.0; n = int(SR * bar * len(chords)); y = np.zeros(n)
    def add(at, s):
        i = (int(at * SR) + np.arange(len(s))) % n
        np.add.at(y, i, s)
    for c, chord in enumerate(chords):
        b = t(bar * 1.5); shape = np.sin(np.pi * b / (bar * 1.5)) ** 1.5
        for f in chord:
            add(c * bar, 0.09 * shape * (np.sin(2 * np.pi * f * b) + 0.5 * np.sin(2 * np.pi * f * 1.004 * b) + 0.18 * np.sin(4 * np.pi * f * b)))
    beats = int(len(chords) * bar / 0.75); last = len(scale) // 2
    for i in range(beats):
        if r2.random() > density: continue
        last = int(np.clip(last + r2.integers(-2, 3), 0, len(scale) - 1)); f = scale[last]
        b = t(2.2); pluck = (np.sin(2 * np.pi * f * b) + bright * np.sin(2 * np.pi * f * 3.01 * b) * np.exp(-b / 0.08)) * np.minimum(1, b / 0.004) * np.exp(-b / 0.55)
        v = 0.16 * r2.uniform(0.6, 1.0)
        for d, k in ((0, 1), (0.375, 0.35), (0.75, 0.15)): add(i * 0.75 + d, v * k * pluck)
    save(name, y, 0.5, fade=False)


C = lambda *m: [440 * 2 ** ((k - 69) / 12) for k in m]
tune("calm_day", [C(48, 55, 64, 71), C(45, 52, 60, 67), C(41, 53, 57, 64), C(43, 55, 59, 62), C(48, 55, 64, 71), C(40, 52, 59, 67), C(41, 53, 60, 64), C(43, 50, 59, 65)], C(60, 62, 64, 67, 69, 72, 74, 76, 79), 0.55, 5, 0.3)
tune("calm_night", [C(45, 52, 60, 64), C(41, 48, 57, 64), C(48, 55, 60, 64), C(43, 50, 59, 62), C(45, 52, 59, 67), C(41, 53, 60, 67)], C(57, 60, 62, 64, 67, 69, 72), 0.3, 8, 0.15)
tune("calm_deep", [C(38, 45, 57, 60), C(36, 43, 55, 62), C(34, 46, 53, 60), C(36, 48, 55, 59)], C(57, 60, 62, 65, 67, 69), 0.22, 12, 0.08)

# Loops: band() works on the whole circle, so the ends already meet.
n = SR * 8; x = np.arange(n) / SR
swell = 0.45 + 0.35 * np.sin(2 * np.pi * x / 4) + 0.2 * np.sin(2 * np.pi * x * 3 / 8 + 1)
save("waves", band(noise(n), 250, 2600) * swell, 0.6, fade=False)
drone = sum(a * np.sin(2 * np.pi * f * x + 1.5 * np.sin(2 * np.pi * x * m / 8)) for f, a, m in [(41.25, 1, 1), (55, 0.6, 2), (61.875, 0.45, 1), (110, 0.15, 3)])
bubbles = np.zeros(n)
for _ in range(14):
    b = t(rng.uniform(0.04, 0.1)); s = rng.integers(0, n - len(b)); f0 = rng.uniform(300, 700)
    bubbles[s:s + len(b)] += sweep(b, f0, f0 * 2) * np.sin(np.pi * np.linspace(0, 1, len(b))) * rng.uniform(0.1, 0.35)
save("deep", norm(drone) + 0.5 * norm(band(noise(n), 40, 260)) + bubbles, 0.7, fade=False)
n = SR; x = np.arange(n) / SR
beat = sweep(x, 75, 38) * env(x, 0.004, 0.07)
save("heart", beat + 0.7 * np.roll(beat, int(0.28 * SR)), 0.9, fade=False)

walnut()
acorn()

animals()
kitchen()

scooter()


def knock():
    """Three soft knocks on a round wooden door."""
    r = np.random.default_rng(11)
    x = t(0.62); out = np.zeros(len(x))
    for at, loud in ((0.0, 1.0), (0.16, 0.85), (0.33, 0.95)):
        y = t(0.14); i = int(SR * at)
        hit = band(r.uniform(-1, 1, len(y)), 160, 1300) * env(y, 0.001, 0.018) + 0.85 * sweep(y, 190, 105) * env(y, 0.001, 0.045)
        out[i:i + len(y)] += hit * loud
    save("knock", out, 0.62)


knock()


def together():
    """Two paws meeting, and a hug."""
    r = np.random.default_rng(29)
    x = t(0.30)
    pat = band(r.uniform(-1, 1, len(x)), 380, 2300) * env(x, 0.001, 0.022)
    pat += 0.75 * sweep(x, 330, 150) * env(x, 0.001, 0.040)
    ping = 0.16 * (np.sin(2 * np.pi * 880 * x) + 0.6 * np.sin(2 * np.pi * 1318.5 * x)) * env(x, 0.004, 0.075)
    save("paws", pat + ping, 0.62)
    x = t(0.95); hum = np.zeros(len(x))
    for at, hz, loud in ((0.0, 392.0, 0.9), (0.17, 523.3, 1.0), (0.17, 659.3, 0.55)):
        y = t(0.72); i = int(SR * at)
        hum[i:i + len(y)] += loud * (np.sin(2 * np.pi * hz * y) + 0.22 * np.sin(4 * np.pi * hz * y)) * np.minimum(1, y / 0.05) * np.exp(-y / 0.21)
    cloth = 0.35 * band(r.uniform(-1, 1, len(x)), 300, 1500) * np.sin(np.pi * np.minimum(1, x / 0.42)) ** 2
    save("hug", hum + cloth, 0.42)
    x = t(0.62); click = np.zeros(len(x))
    for at, hz, loud in ((0.0, 520, 1.0), (0.075, 350, 0.8)):
        y = t(0.09); i = int(SR * at)
        click[i:i + len(y)] += loud * (band(r.uniform(-1, 1, len(y)), 700, 4200) * env(y, 0.001, 0.011) + 0.5 * sweep(y, hz, hz * 0.5) * env(y, 0.001, 0.018))
    y = t(0.38); i = int(SR * 0.2)
    click[i:i + len(y)] += 0.20 * band(r.uniform(-1, 1, len(y)), 600, 2600) * np.sin(np.pi * y / 0.38) ** 1.3
    save("shutter", click, 0.5)


together()


def deep():
    """The deep places: a smoker muttering like a kettle on a low fire, and a shell opening."""
    r = np.random.default_rng(23)
    x = t(1.7); out = np.zeros(len(x))
    for _ in range(19):
        y = t(r.uniform(0.05, 0.13)); i = r.integers(0, len(x) - len(y))
        low = r.uniform(120, 260)
        out[i:i + len(y)] += sweep(y, low, low * r.uniform(1.5, 2.1)) * np.sin(np.pi * np.linspace(0, 1, len(y))) * r.uniform(0.3, 1.0)
    out += 0.35 * norm(band(r.uniform(-1, 1, len(x)), 70, 330))
    save("smoker_mutter", out * np.sin(np.pi * np.linspace(0, 1, len(x))) ** 0.6, 0.5)
    x = t(1.9); chime = np.zeros(len(x))
    for at, hz, loud in ((0.0, 659.3, 0.7), (0.16, 880.0, 0.8), (0.34, 1318.5, 0.6)):
        i = int(SR * at); y = x[:len(x) - i]
        chime[i:] += loud * (np.sin(2 * np.pi * hz * y) + 0.28 * np.sin(2 * np.pi * hz * 2.76 * y) * np.exp(-y / 0.12)) * env(y, 0.012, 0.42)
    save("shell_chime", chime, 0.42)


deep()


def tidy():
    """A wind-up key turning over its ratchet, and a nutshell knocking softly on a lid."""
    r = np.random.default_rng(47)
    x = t(0.78); out = np.zeros(len(x))
    for i in range(9):
        y = t(0.06); at = int(SR * (0.02 + i * 0.075 + (0.05 if i > 4 else 0.0)))
        tick = band(r.uniform(-1, 1, len(y)), 900, 5200) * env(y, 0.0006, 0.007)
        tick += 0.5 * np.sin(2 * np.pi * (620 + 42 * i) * y) * env(y, 0.001, 0.014)
        out[at:at + len(y)] += tick * (0.55 + 0.05 * i)
    y = t(0.3); at = int(SR * 0.44)
    spring = 0.16 * np.sin(2 * np.pi * (1180 * y + 9 * np.sin(2 * np.pi * 23 * y))) * env(y, 0.01, 0.09)
    out[at:at + len(y)] += spring[:len(out) - at]
    save("wind_key", out, 0.5)
    x = t(0.26); knock_ = np.zeros(len(x))
    for at, hz, loud in ((0.0, 430.0, 1.0), (0.07, 540.0, 0.5)):
        i = int(SR * at); y = x[:len(x) - i]
        knock_[i:] += loud * (np.sin(2 * np.pi * hz * y) + 0.45 * np.sin(2 * np.pi * hz * 2.62 * y) * np.exp(-y / 0.012)) * env(y, 0.0012, 0.034)
        knock_[i:] += loud * 0.35 * band(r.uniform(-1, 1, len(y)), 300, 2400) * env(y, 0.001, 0.009)
    save("nut_knock", knock_, 0.5)


tidy()


def decks():
    """Piers and decks: the big brass bell, the little one on a rod, and an umbrella going up."""
    r = np.random.default_rng(29)
    x = t(2.6); bell = np.zeros(len(x))
    for ratio, loud, last in ((0.5, 0.45, 1.05), (1.0, 1.0, 0.8), (1.19, 0.5, 0.5), (1.5, 0.35, 0.42), (2.0, 0.42, 0.32), (2.74, 0.2, 0.16), (3.76, 0.1, 0.09)):
        bell += loud * np.sin(2 * np.pi * 523.3 * ratio * x + ratio) * env(x, 0.003, last)
    again = np.zeros(len(x)); i = int(SR * 0.42)
    again[i:] = bell[:len(x) - i] * 0.55
    save("pier_bell", bell + again, 0.55)
    x = t(1.1); small = np.zeros(len(x))
    for k in range(7):
        at = 0.02 + 0.105 * k + r.uniform(0, 0.02); y = t(0.34); i = int(SR * at)
        hz = 2093.0 if k % 2 == 0 else 2349.3
        small[i:i + len(y)] += (1.0 - 0.09 * k) * (np.sin(2 * np.pi * hz * y) + 0.3 * np.sin(2 * np.pi * hz * 2.4 * y) * np.exp(-y / 0.03)) * env(y, 0.002, 0.085)
    save("rod_bell", small, 0.5)
    x = t(0.6); swish = band(r.uniform(-1, 1, len(x)), 220, 1900) * np.sin(np.pi * np.minimum(1, x / 0.34)) ** 2
    y = t(0.16); i = int(SR * 0.27); puff = np.zeros(len(x))
    puff[i:i + len(y)] = 1.3 * sweep(y, 190, 90) * env(y, 0.004, 0.045) + 0.5 * band(r.uniform(-1, 1, len(y)), 500, 2600) * env(y, 0.002, 0.02)
    save("umbrella", norm(swish) * 0.5 + puff, 0.5)


decks()


def submarines():
    """The little submarine's wound-up burst, a fitting clicking home, and the hum of the echo shell."""
    r = np.random.default_rng(31)
    x = t(0.75)
    whirr = sweep(x, 190, 520) * (0.6 + 0.4 * np.sin(2 * np.pi * 27 * x)) * np.exp(-x / 0.22)
    rush = band(r.uniform(-1, 1, len(x)), 260, 2100) * np.sin(np.pi * np.minimum(1, x / 0.75)) ** 1.6
    for at in (0.18, 0.29, 0.43):
        y = t(0.11); i = int(SR * at)
        whirr[i:i + len(y)] += 0.35 * sweep(y, 420, 940) * np.sin(np.pi * y / 0.11)
    save("hazel_burst", 0.75 * whirr + 0.6 * rush, 0.5)
    x = t(0.42); click = np.zeros(len(x))
    for at, hz, loud in ((0.0, 210, 0.7), (0.085, 300, 1.0)):
        y = t(0.12); i = int(SR * at)
        click[i:i + len(y)] += loud * (band(r.uniform(-1, 1, len(y)), 250, 1900) * env(y, 0.001, 0.016) + 0.8 * sweep(y, hz, hz * 0.7) * env(y, 0.001, 0.028))
    i = int(SR * 0.085); y = x[:len(x) - i]
    click[i:] += 0.22 * (np.sin(2 * np.pi * 1174.7 * y) + 0.5 * np.sin(2 * np.pi * 1760 * y)) * env(y, 0.002, 0.09)
    save("fit_click", click, 0.55)
    x = t(3.2)
    slide = 196 + 26 * np.sin(np.pi * np.minimum(1, x / 1.5)) ** 2
    tone = np.sin(2 * np.pi * np.cumsum(slide) / SR)
    hum = (tone + 0.42 * np.sin(4 * np.pi * np.cumsum(slide) / SR) + 0.16 * np.sin(6 * np.pi * np.cumsum(slide) / SR)) * np.minimum(1, x / 0.18) * np.exp(-np.maximum(0, x - 0.75) / 0.36)
    out = hum.copy()
    for wait, loud in ((0.62, 0.34), (1.18, 0.17), (1.74, 0.08)):
        out += loud * np.concatenate([np.zeros(int(SR * wait)), hum])[:len(hum)]
    save("echo_hum", band(out, 90, 2200), 0.55)


submarines()


def sea_power():
    """A home on the sea floor: a pot that burps, sparks poured into a jar, a warm spring."""
    r = np.random.default_rng(61)
    x = t(0.62)
    # A round, friendly burp: a low wobbling voice with a bubble at the end.
    pitch = 92 + 46 * np.sin(np.pi * np.minimum(1, x / 0.42)) + 7 * np.sin(2 * np.pi * 21 * x)
    voice = np.tanh(2.2 * np.sin(2 * np.pi * np.cumsum(pitch) / SR)) * (0.72 + 0.28 * np.sin(2 * np.pi * 24 * x))
    voice = band(voice, 90, 900) * np.sin(np.pi * np.minimum(1, x / 0.44)) ** 0.7 * (x < 0.44)
    y = t(0.16); i = int(SR * 0.43)
    voice[i:i + len(y)] += 0.7 * sweep(y, 240, 760) * env(y, 0.004, 0.045)
    save("pot_burp", voice, 0.5)

    x = t(0.95); fill = np.zeros(len(x))
    # Sparks running into glass: quick little glassy drops that climb.
    for n in range(11):
        y = t(0.30); i = int(SR * (0.02 + 0.055 * n))
        hz = 620 * 2 ** (n / 9.0) * r.uniform(0.985, 1.015)
        drop = (np.sin(2 * np.pi * hz * y) + 0.35 * np.sin(2 * np.pi * hz * 2.71 * y) * np.exp(-y / 0.03)) * env(y, 0.003, 0.06)
        fill[i:i + len(y)] += drop[:len(fill) - i] * (0.5 + 0.05 * n)
    save("jar_fill", fill, 0.4)

    x = t(2.1); warm = np.zeros(len(x))
    for _ in range(30):
        y = t(r.uniform(0.05, 0.14)); i = r.integers(0, len(x) - len(y))
        low = r.uniform(210, 470)
        warm[i:i + len(y)] += sweep(y, low, low * r.uniform(1.5, 2.3)) * np.sin(np.pi * np.linspace(0, 1, len(y))) * r.uniform(0.2, 1.0)
    warm += 0.3 * norm(band(r.uniform(-1, 1, len(x)), 90, 420))
    save("spring_murmur", warm * np.sin(np.pi * np.linspace(0, 1, len(x))) ** 0.8, 0.42)

    x = t(0.52); gulp = np.zeros(len(x))
    # A small soft swallow and the bubble that slips past it.
    for at, low, high, loud in ((0.0, 150, 265, 1.0), (0.15, 190, 330, 0.8), (0.29, 420, 980, 0.35)):
        y = t(0.16); i = int(SR * at)
        gulp[i:i + len(y)] += loud * sweep(y, low, high) * np.sin(np.pi * np.linspace(0, 1, len(y))) ** 1.6
    gulp += 0.10 * norm(band(r.uniform(-1, 1, len(x)), 200, 900)) * np.sin(np.pi * np.linspace(0, 1, len(x))) ** 2
    save("gulp", gulp, 0.4)


sea_power()


def sea_farm():
    """A kelp frond cut under water."""
    r = np.random.default_rng(37)
    x = t(0.42); out = np.zeros(len(x))
    for at, loud in ((0.0, 0.8), (0.055, 1.0)):
        y = t(0.09); i = int(SR * at)
        out[i:i + len(y)] += loud * (band(r.uniform(-1, 1, len(y)), 700, 2600) * env(y, 0.002, 0.014) + 0.5 * sweep(y, 420, 240) * env(y, 0.002, 0.03))
    y = t(0.32); i = int(SR * 0.09)
    out[i:i + len(y)] += 0.4 * band(r.uniform(-1, 1, len(y)), 260, 1100) * np.sin(np.pi * y / 0.32) ** 1.5
    for k in range(3):
        y = t(0.07); i = int(SR * (0.14 + 0.07 * k))
        out[i:i + len(y)] += 0.3 * sweep(y, 420 + 130 * k, 760 + 160 * k) * np.sin(np.pi * y / 0.07)
    save("kelp_cut", out, 0.5)


sea_farm()


def cafe():
    """A small brass counter bell, tapped once with a paw."""
    r = np.random.default_rng(41)
    x = t(1.25); ring = np.zeros(len(x))
    for ratio, loud, fade in ((1.0, 1.0, 0.36), (2.01, 0.45, 0.24), (2.98, 0.3, 0.15), (4.23, 0.16, 0.08)):
        ring += loud * np.sin(2 * np.pi * 1174.7 * ratio * x + 0.4 * ratio) * env(x, 0.002, fade)
    ring *= 1.0 + 0.10 * np.sin(2 * np.pi * 5.6 * x)
    tap = 0.35 * band(r.uniform(-1, 1, len(x)), 900, 5200) * env(x, 0.001, 0.010)
    save("cafe_bell", ring + tap, 0.42)


cafe()


def couple():
    """A shy question, a kiss on the cheek, and a slow waltz for two."""
    r = np.random.default_rng(31)
    x = t(0.62); shy = np.zeros(len(x))
    for at, hz, loud in ((0.0, 659.3, 0.8), (0.13, 784.0, 1.0)):
        y = t(0.46); i = int(SR * at)
        shy[i:i + len(y)] += loud * (np.sin(2 * np.pi * hz * y) + 0.16 * np.sin(4 * np.pi * hz * y)) * np.minimum(1, y / 0.018) * np.exp(-y / 0.12)
    save("ask", shy, 0.34)
    x = t(0.55)
    # Lips: a tiny drawn breath, a soft pop, and a warm note under it.
    draw = 0.16 * band(r.uniform(-1, 1, len(x)), 1800, 5200) * np.sin(np.pi * np.minimum(1, x / 0.10)) ** 2
    pop = np.zeros(len(x)); y = t(0.10); i = int(SR * 0.10)
    pop[i:i + len(y)] = sweep(y, 1150, 520) * env(y, 0.001, 0.014) + 0.35 * band(r.uniform(-1, 1, len(y)), 900, 4200) * env(y, 0.001, 0.009)
    glow = np.zeros(len(x)); y = t(0.40); i = int(SR * 0.13)
    glow[i:i + len(y)] = 0.30 * (np.sin(2 * np.pi * 523.3 * y) + 0.7 * np.sin(2 * np.pi * 784 * y)) * np.minimum(1, y / 0.03) * np.exp(-y / 0.10)
    save("kiss", draw + pop + glow, 0.40)

    # Sixteen bars of three, 0.6 s a beat, at half the rate: it plays softly and far away.
    rate = SR // 2
    beat = int(rate * 0.6)
    long = beat * 48
    tune = np.zeros(long)
    def pluck(start, midi, loud, ring, soft=0.22):
        y = np.arange(int(rate * ring * 5)) / rate
        hz = 440.0 * 2 ** ((midi - 69) / 12)
        n = (np.sin(2 * np.pi * hz * y) + soft * np.sin(4 * np.pi * hz * y) + 0.07 * np.sin(6 * np.pi * hz * y)) * np.minimum(1, y / 0.012) * np.exp(-y / ring)
        np.add.at(tune, (int(start * beat) + np.arange(len(y))) % long, loud * n)
    chords = [(48, 64, 67), (45, 60, 64), (41, 57, 60), (43, 59, 62), (48, 64, 67), (52, 59, 67), (41, 57, 65), (43, 59, 65),
              (45, 60, 64), (52, 59, 64), (41, 57, 60), (48, 60, 64), (50, 57, 65), (43, 59, 65), (48, 60, 64), (48, 64, 67)]
    for bar, (low, mid, high) in enumerate(chords):
        pluck(bar * 3, low, 0.50, 0.62, 0.35)
        for b in (1, 2):
            pluck(bar * 3 + b, mid, 0.17, 0.34)
            pluck(bar * 3 + b, high, 0.15, 0.34)
    air = [(0, 76), (2, 79), (3, 81), (5, 79), (6, 77), (7, 76), (8, 74), (9, 71), (12, 76), (14, 79), (15, 83), (17, 81), (18, 84), (20, 81), (21, 79),
           (24, 81), (26, 84), (27, 83), (29, 79), (30, 77), (31, 79), (32, 81), (33, 79), (36, 77), (37, 76), (38, 74), (39, 74), (40, 77), (41, 71), (42, 72)]
    for at, midi in air:
        pluck(at + r.uniform(-0.02, 0.02) if at else 0, midi, 0.42, 0.46, 0.15)
    tune = tune / np.max(np.abs(tune)) * 0.5
    with wave.open(str(OUT / "slow_dance.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
        w.writeframes((tune * 32767).astype("<i2").tobytes())


couple()


def reef_home():
    """Rooms under water: glass and copper settling, a gurgle in the pipes, a chute."""
    r = np.random.default_rng(41)
    x = t(1.5); out = np.zeros(len(x))
    for at, low, high, loud in ((0.0, 96, 128, 1.0), (0.42, 141, 118, 0.55), (0.80, 88, 101, 0.7)):
        y = t(0.6); i = int(SR * at)
        grain = 0.55 + 0.45 * np.sin(2 * np.pi * np.cumsum(np.linspace(17, 31, len(y))) / SR)
        tone = sweep(y, low, high) + 0.4 * sweep(y, low * 2.02, high * 2.02) + 0.18 * sweep(y, low * 3.4, high * 3.3)
        out[i:i + len(y)] += loud * tone * grain * np.sin(np.pi * np.linspace(0, 1, len(y))) ** 1.4
    save("reef_creak", out + 0.10 * norm(band(r.uniform(-1, 1, len(x)), 90, 420)) * np.sin(np.pi * x / 1.5), 0.42)
    x = t(1.3); out = np.zeros(len(x))
    for _ in range(9):
        y = t(r.uniform(0.07, 0.16)); i = r.integers(0, len(x) - len(y))
        low = r.uniform(190, 420)
        out[i:i + len(y)] += sweep(y, low, low * r.uniform(1.4, 1.9)) * np.sin(np.pi * np.linspace(0, 1, len(y))) * r.uniform(0.35, 1.0)
    save("reef_gurgle", out, 0.36)
    x = t(0.95)
    rush = band(r.uniform(-1, 1, len(x)), 240, 2600) * np.sin(np.pi * np.minimum(1, x / 0.95)) ** 1.1
    slide = 0.32 * sweep(x, 170, 520) * np.sin(np.pi * x / 0.95) ** 2
    pops = np.zeros(len(x))
    for _ in range(12):
        y = t(r.uniform(0.03, 0.07)); i = r.integers(int(0.35 * SR), len(x) - len(y))
        low = r.uniform(380, 900)
        pops[i:i + len(y)] += 0.3 * sweep(y, low, low * 1.7) * np.sin(np.pi * np.linspace(0, 1, len(y)))
    save("reef_whoosh", rush + slide + pops, 0.6)


reef_home()


def nights():
    """Six quiet tunes for the places that wake at night, and what goes with them. The tunes run
    round without a seam. They're kept at a lower rate: soft, far away, under water."""
    r = np.random.default_rng(6021)
    rate = 12000

    def hz(midi): return 440.0 * 2 ** ((midi - 69) / 12)

    def loop(name, seconds, fill, peak):
        long = int(rate * seconds)
        out = np.zeros(long)

        def add(at, y, loud=1.0):
            np.add.at(out, (int(at * rate) + np.arange(len(y))) % long, loud * y)

        fill(add, seconds)
        out = out / np.max(np.abs(out)) * peak
        with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
            w.writeframes((out * 32767).astype("<i2").tobytes())

    def span(s): return np.arange(int(rate * s)) / rate

    def bell(midi, ring, bright=0.25):
        x = span(ring * 5)
        f = hz(midi)
        y = np.sin(2 * np.pi * f * x) + bright * np.sin(2 * np.pi * f * 2.76 * x) * np.exp(-x / (ring * 0.3)) + 0.12 * np.sin(4 * np.pi * f * x)
        return y * np.minimum(1, x / 0.006) * np.exp(-x / ring)

    def hum(midi, s, wide=0.004, soft=0.3, rise=0.35):
        """A held note with a slow swell, a little unsure of itself, like glass or a voice."""
        x = span(s)
        shake = 1 + wide * np.sin(2 * np.pi * 4.6 * x + r.uniform(0, 6)) * np.minimum(1, x / 0.8)
        turn = 2 * np.pi * np.cumsum(hz(midi) * shake) / rate
        y = np.sin(turn) + soft * np.sin(2 * turn + 0.3) + 0.35 * soft * np.sin(3 * turn)
        return y * np.sin(np.pi * np.minimum(1, x / (2 * rise * s))  * 0.5) ** 2 * np.sin(np.pi * 0.5 * np.minimum(1, (s - x) / (0.42 * s))) ** 2

    def snow(add, s):
        for i, chord in enumerate([(53, 60, 64, 69), (50, 57, 65, 69), (53, 60, 67, 72), (48, 55, 64, 71)]):
            for n in chord:
                add(i * s / 4, hum(n, s / 4 * 1.7, 0.002, 0.18), 0.16)
        scale = [77, 79, 81, 84, 86, 89, 91, 93]
        for i in range(118):
            at = s * (i + r.uniform(0, 0.8)) / 118
            add(at, bell(scale[int(r.integers(0, 8))], r.uniform(0.16, 0.34), 0.12), r.uniform(0.05, 0.16))

    def choir(add, s):
        # Eight notes of two beats. High voices first, the way the rows sit.
        parts = [(76, 72, 69, 71, 67, 72, 74, 71), (67, 64, 65, 67, 64, 69, 65, 67), (60, 57, 60, 62, 60, 60, 62, 59), (48, 45, 41, 43, 52, 45, 50, 43)]
        for row, line in enumerate(parts):
            for i, n in enumerate(line):
                x = hum(n, 3.0 * 1.16, 0.006, 0.42 if row < 2 else 0.62, 0.20)
                sung = (i + row) % 4 < 2
                add(i * 3.0 + 0.10, x, (0.30 if sung else 0.13) * (1.0, 0.8, 0.9, 1.0)[row])
        for i in range(16):
            chord = [p[i // 2] for p in parts]
            add(i * 1.5, bell(chord[1 + i % 2] + 12, 0.42, 0.08), 0.11)

    def tree(add, s):
        scale = [50, 54, 57, 59, 62, 66, 69, 71, 74, 78, 81, 83, 86]
        step = s / 64
        for i in range(64):
            bar = i // 8
            n = scale[min(12, bar % 4 + bar // 2 + (0, 2, 1, 3, 2, 4, 3, 5)[i % 8])]
            add(i * step + r.uniform(-0.012, 0.012), bell(n, 0.30, 0.34), 0.34 if i % 4 == 0 else 0.20)
            if i % 2 == 0:
                x = span(0.05)
                add(i * step + 0.02, r.uniform(-1, 1, len(x)) * np.exp(-x / 0.007), 0.05)
        for i, n in enumerate((38, 43, 35, 45)):
            add(i * s / 4, hum(n, s / 4 * 1.3, 0.001, 0.5), 0.20)

    def burst(add, s):
        for i, chord in enumerate([(41, 53, 60, 67), (43, 55, 62, 69), (45, 52, 60, 67), (41, 48, 60, 64)]):
            for n in chord:
                add(i * s / 4, hum(n, s / 4 * 1.8, 0.002, 0.35), 0.18)
        for i in range(10):
            at = s * i / 10 + r.uniform(0, 1.2)
            for j in range(9):
                add(at + j * 0.13, bell(98 - 2 * j - (j > 4), 0.12, 0.05), 0.045 * (1 - j / 10))

    def school(add, s):
        words = [(62, 66, 69), (69, 66, 71), (66, 62, 74)]
        for i, word in enumerate(words):
            for j, n in enumerate(word):
                add(i * 6.0 + 0.25 + j * 0.62, bell(n, 0.40, 0.45), 0.55)
                for k in range(4):
                    off = r.uniform(-0.03, 0.04)
                    x = span(0.34)
                    f = hz(n + 12) * (1 + r.uniform(-0.006, 0.006))
                    chirp = np.sin(2 * np.pi * np.cumsum(f * (1 + 0.05 * np.exp(-x / 0.03))) / rate) * np.minimum(1, x / 0.02) * np.exp(-x / 0.10)
                    add(i * 6.0 + 3.22 + j * 0.62 + off, chirp, 0.17)
            # And the one who isn't sure.
            add(i * 6.0 + 3.6 + 0.62 * 2.4, bell(words[(i + 1) % 3][1] + 12, 0.16, 0.1), 0.18)
        for i, n in enumerate((38, 43, 45)):
            add(i * 6.0, hum(n, 8.0, 0.001, 0.45), 0.16)
            add(i * 6.0, hum(n + 19, 8.0, 0.002, 0.2), 0.07)

    def sky(add, s):
        for i, chord in enumerate([(38, 57, 66, 73), (47, 62, 66, 73), (43, 59, 66, 74), (45, 61, 64, 71)]):
            for j, n in enumerate(chord):
                add(i * s / 4 + j * 0.5, hum(n, s / 4 * 1.8, 0.0025, 0.22), 0.22)
                add(i * s / 4 + j * 0.5, hum(n + 0.06, s / 4 * 1.8, 0.0025, 0.1), 0.14)
        for i in range(26):
            add(s * (i + r.uniform(0, 0.9)) / 26, bell([90, 93, 97, 98, 102][int(r.integers(0, 5))], 0.5, 0.06), r.uniform(0.02, 0.07))

    loop("night_snow", 22, snow, 0.42)
    loop("night_choir", 24, choir, 0.50)
    loop("night_tree", 20, tree, 0.42)
    loop("night_burst", 24, burst, 0.42)
    loop("night_school", 18, school, 0.42)
    loop("night_sky", 30, sky, 0.44)

    # A firework that takes its time: a soft push, and a chord that opens after it.
    x = t(3.2)
    push = sweep(x, 118, 62) * env(x, 0.05, 0.30)
    open_ = np.zeros(len(x))
    for i, n in enumerate((60, 67, 72, 76, 79)):
        y = np.maximum(0, x - 0.10 - 0.07 * i)
        open_ += np.sin(2 * np.pi * hz(n) * x + i) * np.minimum(1, y / 0.35) * np.exp(-y / 0.85) / (1 + 0.35 * i)
    dust = 0.10 * band(r.uniform(-1, 1, len(x)), 1800, 6500) * np.minimum(1, x / 0.4) * np.exp(-x / 0.7)
    save("night_bloom", push * 0.9 + open_ * 0.42 + dust, 0.5)

    # A card slides into the pack.
    x = t(1.0); out = np.zeros(len(x))
    y = t(0.26)
    out[:len(y)] = 0.5 * band(r.uniform(-1, 1, len(y)), 900, 5200) * np.sin(np.pi * y / 0.26) ** 1.5
    for at, n, loud in ((0.16, 81, 0.5), (0.30, 88, 0.6)):
        y = t(0.68); i = int(SR * at)
        out[i:i + len(y)] += loud * (np.sin(2 * np.pi * hz(n) * y) + 0.2 * np.sin(4 * np.pi * hz(n) * y)) * env(y, 0.006, 0.15)
    save("night_card", out, 0.42)

    # They pull in their heads.
    x = t(0.7)
    save("night_hush", (sweep(x, 392, 262) + 0.4 * sweep(x, 588, 393)) * np.sin(np.pi * np.minimum(1, x / 0.7)) ** 1.3, 0.3)
    # "We heard you."
    x = t(0.62); out = np.zeros(len(x))
    for at, low in ((0.0, 740), (0.14, 880), (0.28, 1108)):
        y = t(0.3); i = int(SR * at)
        out[i:i + len(y)] += sweep(y, low, low * 1.12) * env(y, 0.012, 0.07)
    save("night_reply", out, 0.34)


nights()


def gifts():
    """Presents: wrapping one, tearing the paper, the lid coming off, a shake. And a needle on a record."""
    r = np.random.default_rng(53)
    def rustle(seconds, low, high, crackles):
        x = t(seconds)
        paper = band(r.uniform(-1, 1, len(x)), low, high) * (0.35 + 0.65 * np.abs(np.sin(2 * np.pi * np.cumsum(r.uniform(3, 9, len(x))) / SR)))
        for _ in range(crackles):
            y = t(r.uniform(0.004, 0.016)); i = r.integers(0, len(x) - len(y))
            paper[i:i + len(y)] += r.uniform(0.6, 1.7) * band(r.uniform(-1, 1, len(y)), 1500, 8000) * env(y, 0.0006, 0.004)
        return x, paper
    def bell(hz, seconds, ring):
        y = t(seconds)
        return (np.sin(2 * np.pi * hz * y) + 0.30 * np.sin(2 * np.pi * hz * 2.0 * y) + 0.10 * np.sin(2 * np.pi * hz * 3.01 * y) * np.exp(-y / 0.05)) * np.minimum(1, y / 0.004) * np.exp(-y / ring)
    x, paper = rustle(0.85, 900, 5200, 46)
    paper *= np.sin(np.pi * np.minimum(1, x / 0.62)) ** 0.7 * (x < 0.62)
    out = paper
    y = t(0.20); i = int(SR * 0.60)                                   # the ribbon pulls tight
    out[i:i + len(y)] += 0.55 * band(r.uniform(-1, 1, len(y)), 1800, 6400) * np.linspace(0.2, 1, len(y)) ** 2 * np.sin(np.pi * np.linspace(0, 1, len(y))) ** 0.5
    y = t(0.05); i = int(SR * 0.79); out[i:i + len(y)] += 0.7 * sweep(y, 520, 300) * env(y, 0.002, 0.012)
    save("wrap", out, 0.42)

    x, paper = rustle(0.55, 1300, 7400, 70)
    save("tear", paper * np.linspace(0.25, 1.0, len(x)) ** 1.5 * np.minimum(1, (0.55 - x) / 0.04), 0.40)

    x = t(1.45); out = np.zeros(len(x))
    y = t(0.11); out[:len(y)] += 1.2 * sweep(y, 260, 820) * env(y, 0.002, 0.030)
    y, paper = rustle(0.7, 1100, 5600, 24); out[:len(y)] += 0.30 * paper * np.exp(-y / 0.16)
    for k, hz in enumerate((523.3, 659.3, 784.0, 1046.5, 1318.5)):
        b = bell(hz, 0.95, 0.24); i = int(SR * (0.06 + 0.075 * k)); out[i:i + len(b)] += (0.34 if k < 4 else 0.26) * b
    save("unwrap", out, 0.46)

    x = t(0.55); out = np.zeros(len(x))
    for at in (0.0, 0.10, 0.21, 0.33):
        y = t(0.12); i = int(SR * (at + r.uniform(0, 0.015)))
        knock = sweep(y, r.uniform(210, 260), 150) * env(y, 0.002, 0.020) + 0.45 * band(r.uniform(-1, 1, len(y)), 700, 3600) * env(y, 0.001, 0.012)
        out[i:i + len(y)] += r.uniform(0.7, 1.0) * knock
    save("rattle", out, 0.40)

    x = t(0.9); out = 0.05 * band(r.uniform(-1, 1, len(x)), 300, 4200)
    y = t(0.07); out[:len(y)] += 0.8 * sweep(y, 240, 120) * env(y, 0.002, 0.018)
    for _ in range(34):
        y = t(0.006); i = r.integers(int(0.06 * SR), len(x) - len(y)); out[i:i + len(y)] += r.uniform(0.1, 0.55) * r.uniform(-1, 1, len(y)) * env(y, 0.0004, 0.0012)
    save("needle", out * np.minimum(1, (0.9 - x) / 0.25), 0.30)


def records():
    """Four short records for the record player. Every one loops without a seam: whatever rings over
    the end rings on at the beginning."""
    rate = SR // 2
    def song(name, beats, second, play, seed, room=0.22):
        r = np.random.default_rng(seed)
        long = int(round(beats * second * rate)); mix = np.zeros(long); wet = np.zeros(long)
        def put(at, s, loud, far=1.0):
            i = (int(at * second * rate) + np.arange(len(s))) % long
            np.add.at(mix, i, loud * s); np.add.at(wet, i, loud * far * s)
        play(put, second, r)
        f = np.fft.rfft(wet); k = np.fft.rfftfreq(long, 1 / rate)      # a small wooden room, round and round
        tail = np.zeros(long)
        for _ in range(260):
            i = int(r.uniform(0.012, 1.25) * rate); tail[i] += r.choice([-1, 1]) * np.exp(-i / rate / 0.34)
        back = np.fft.irfft(f * np.fft.rfft(tail) / (1 + (k / 2600) ** 2), long)
        mix = mix + room * back / (np.max(np.abs(back)) + 1e-9) * np.max(np.abs(mix))
        f = np.fft.rfft(mix); mix = np.fft.irfft(f / (1 + (k / 5200) ** 4) * (k > 38), long)
        for _ in range(int(long / rate * 1.6)):                        # a little dust in the groove
            i = r.integers(0, long - 60); mix[i:i + 40] += r.uniform(0.004, 0.014) * np.max(np.abs(mix)) * r.uniform(-1, 1, 40) * np.exp(-np.arange(40) / 6)
        mix = np.tanh(1.15 * mix / np.max(np.abs(mix))) ; mix = mix / np.max(np.abs(mix)) * 0.52
        with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
            w.writeframes((mix * 32767).astype("<i2").tobytes())
    hz = lambda m: 440.0 * 2 ** ((m - 69) / 12)
    def span(s): return np.arange(int(rate * s)) / rate
    def let_go(y, held, away): return np.where(y < held, 1.0, np.exp(-(np.maximum(y, held) - held) / away))
    def keys(m, held, ring=1.3):                                       # a soft electric piano
        y = span(held + 0.5); f = hz(m)
        bark = 1.1 * np.exp(-y / 0.16) + 0.25
        return np.sin(2 * np.pi * f * y + bark * np.sin(2 * np.pi * f * y)) * np.minimum(1, y / 0.006) * np.exp(-y / ring) * let_go(y, held, 0.10) * (1 + 0.10 * np.sin(2 * np.pi * 4.6 * y))
    def piano(m, held, ring=1.5):                                      # felt between hammer and string
        y = span(min(3.6, held + 1.2)); f = hz(m); out = np.zeros(len(y))
        for n, loud in enumerate((1.0, 0.42, 0.20, 0.09, 0.05), 1):
            out += loud * np.sin(2 * np.pi * f * n * (1 + 0.00035 * n * n) * y) * np.exp(-y / (ring / (0.6 + 0.4 * n)))
        return out * np.minimum(1, y / 0.009) * let_go(y, held, 0.35)
    def harp(m, ring=0.9):
        y = span(ring * 3.2); f = hz(m)
        return (np.sin(2 * np.pi * f * y) + 0.38 * np.sin(4 * np.pi * f * y) * np.exp(-y / 0.25) + 0.16 * np.sin(6 * np.pi * f * y) * np.exp(-y / 0.12)) * np.minimum(1, y / 0.005) * np.exp(-y / ring)
    def vibes(m, held, ring=1.1):
        y = span(held + 1.4); f = hz(m)
        return (np.sin(2 * np.pi * f * y) + 0.22 * np.sin(2 * np.pi * 4 * f * y) * np.exp(-y / 0.10)) * np.minimum(1, y / 0.004) * np.exp(-y / ring) * let_go(y, held, 0.30) * (1 + 0.16 * np.sin(2 * np.pi * 5.1 * y))
    def reed(m, held, r):                                              # round and a bit breathy, like blowing over a bottle
        y = span(held + 0.16); f = hz(m)
        wobble = np.cumsum(f * (1 + 0.0045 * np.sin(2 * np.pi * 5.0 * y) * np.clip((y - 0.18) / 0.25, 0, 1))) / rate
        body = np.sin(2 * np.pi * wobble) + 0.12 * np.sin(4 * np.pi * wobble) + 0.17 * np.sin(6 * np.pi * wobble)
        return (body + 0.05 * r.uniform(-1, 1, len(y))) * np.minimum(1, y / 0.045) * let_go(y, held - 0.02, 0.045)
    def bass(m, held):
        y = span(held + 0.25); f = hz(m)
        return (np.sin(2 * np.pi * f * y) + 0.30 * np.sin(4 * np.pi * f * y) * np.exp(-y / 0.2) + 0.10 * np.sin(6 * np.pi * f * y) * np.exp(-y / 0.08)) * np.minimum(1, y / 0.010) * np.exp(-y / 0.75) * let_go(y, held, 0.07)
    def brush(r, s, high=3600):
        y = span(s); n = r.uniform(-1, 1, len(y)); n = n - np.concatenate(([0], n[:-1])) * 0.6
        return n * np.sin(np.pi * np.minimum(1, y / s)) ** 1.6
    def tick(r):
        y = span(0.05); return (np.sin(2 * np.pi * 1250 * y) + 0.5 * r.uniform(-1, 1, len(y))) * np.exp(-y / 0.006)

    def kettle(put, beat, r):
        chords = [(41, 57, 60, 64, 67), (38, 57, 60, 65, 69), (43, 58, 62, 65, 69), (36, 58, 60, 64, 69), (41, 57, 60, 64, 67), (38, 57, 60, 65, 69), (43, 58, 62, 65, 69), (41, 57, 60, 62, 67),
                  (46, 57, 62, 65, 69), (45, 55, 60, 64, 67), (43, 58, 62, 65, 69), (36, 58, 62, 64, 69), (41, 57, 60, 64, 67), (38, 54, 60, 64, 69), (43, 58, 62, 65, 69), (41, 57, 60, 62, 67)]
        for b, (low, *hand) in enumerate(chords):
            fifth = low + 7 if low < 43 else low - 5
            put(b * 4, bass(low, 1.5 * beat), 0.55, 0.3); put(b * 4 + 2, bass(fifth, 0.9 * beat), 0.44, 0.3)
            if b in (6, 14): put(b * 4 + 2, bass(36, 0.9 * beat), 0.10, 0.3)
            for n, m in enumerate(hand):
                put(b * 4 + 0.014 * n, keys(m, 1.9 * beat), 0.115); put(b * 4 + 2.667 + 0.010 * n, keys(m, 0.8 * beat), 0.085)
            for q in range(4):
                put(b * 4 + q, brush(r, 0.10 if q % 2 == 0 else 0.20), 0.020 if q % 2 == 0 else 0.042); put(b * 4 + q + 0.667, brush(r, 0.06), 0.016)
        for at, m, held in [(0, 72, 1), (1, 74, .66), (1.667, 72, .9), (3, 69, 1), (4, 74, 1), (5, 72, .66), (5.667, 69, 1.6), (8, 70, 1), (9, 69, .66), (9.667, 67, .9), (11, 70, 1), (12, 69, 1.4), (13.667, 67, .3), (14, 64, 1.7),
                            (16, 72, 1), (17, 74, .66), (17.667, 76, .9), (19, 77, 1), (20, 76, 1), (21, 74, .66), (21.667, 72, 1.5), (23.667, 69, .3), (24, 70, 1), (25, 74, .66), (25.667, 72, .9), (27, 70, .66), (27.667, 67, .3), (28, 69, 1.4), (29.667, 65, 2),
                            (32, 74, 1.9), (34, 77, 1), (35, 74, 1), (36, 72, 2.3), (38.667, 69, .3), (39, 72, 1), (40, 70, 1.9), (42, 74, 1), (43, 70, 1), (44, 69, 1), (45, 67, 1), (46, 62, .6), (46.667, 64, 1.2),
                            (48, 72, 1), (49, 74, .66), (49.667, 72, .9), (51, 69, 1), (52, 74, 1), (53, 78, .66), (53.667, 76, .9), (55, 74, 1), (56, 70, 1), (57, 69, .66), (57.667, 67, .9), (59, 64, 1), (60, 65, 2.8)]:
            put(at + r.uniform(0, 0.03), vibes(m, held * beat), 0.36)
    song("record_kettle", 64, 60 / 86, kettle, 61)

    def boat(put, beat, r):
        chords = [(43, 50, 59, 62), (40, 47, 55, 59), (36, 48, 55, 60), (38, 50, 57, 62), (43, 50, 59, 62), (47, 54, 59, 62), (36, 48, 55, 64), (38, 50, 57, 60),
                  (40, 52, 59, 64), (36, 48, 55, 64), (43, 50, 59, 62), (38, 50, 57, 66), (36, 48, 55, 60), (38, 50, 57, 60), (43, 50, 55, 59), (43, 50, 59, 67)]
        for b, (low, fifth, third, top) in enumerate(chords):
            for n, m in enumerate((low, fifth, third, top, third, fifth)):
                put(b * 6 + n + r.uniform(0, 0.02), harp(m, 1.1 if n == 0 else 0.7), 0.34 if n == 0 else 0.17)
            y = span(6 * beat * 1.15); swell = np.sin(np.pi * np.linspace(0, 1, len(y))) ** 1.3
            for m in (fifth + 12, third + 12): put(b * 6, swell * (np.sin(2 * np.pi * hz(m) * y) + 0.6 * np.sin(2 * np.pi * hz(m) * 1.003 * y)), 0.028)
        for at, m, held in [(0, 71, 3), (3, 74, 2), (5, 71, 1), (6, 67, 5), (12, 72, 2), (14, 71, 1), (15, 69, 3), (18, 69, 2), (20, 67, 1), (21, 66, 3), (24, 67, 2), (26, 69, 1), (27, 71, 3), (30, 74, 2), (32, 71, 1), (33, 66, 3),
                            (36, 67, 2), (38, 69, 1), (39, 72, 2), (41, 71, 1), (42, 69, 5.5), (48, 76, 3), (51, 74, 2), (53, 71, 1), (54, 72, 2), (56, 74, 1), (57, 76, 3), (60, 74, 2), (62, 71, 1), (63, 67, 3), (66, 69, 3), (69, 66, 3),
                            (72, 64, 2), (74, 67, 1), (75, 72, 3), (78, 71, 2), (80, 69, 1), (81, 66, 3), (84, 67, 5.5)]:
            put(at, reed(m, held * beat, r), 0.20)
        for at, m in [(8, 79), (9, 83), (10, 86), (44, 81), (45, 86), (46, 90), (90, 79), (91, 83), (92, 86), (93, 91)]: put(at, vibes(m, 1.2, 0.8), 0.10)
    song("record_boat", 96, 0.40, boat, 67, 0.28)

    def rain(put, beat, r):
        chords = [(38, 57, 60, 64, 65), (34, 53, 58, 62, 65), (33, 53, 57, 60, 65), (36, 52, 55, 60, 64), (38, 57, 60, 64, 65), (43, 55, 58, 62, 69), (34, 53, 57, 62, 65), (33, 52, 57, 62, 64),
                  (34, 53, 58, 62, 65), (36, 52, 55, 60, 67), (41, 53, 57, 60, 67), (33, 52, 57, 62, 64)]
        for b, (low, *hand) in enumerate(chords):
            put(b * 4, piano(low, 3.6 * beat, 2.2), 0.40); put(b * 4 + 0.03, piano(low + 12, 3.4 * beat, 1.8), 0.18)
            for n, m in enumerate((hand[0], hand[1], hand[2], hand[3], hand[2], hand[1], hand[2])):
                put(b * 4 + 0.5 + n * 0.5 + r.uniform(0, 0.03), piano(m, 1.4 * beat, 1.2), 0.135 * (1.0 - 0.05 * n))
        for at, m, held in [(1, 74, 1), (2, 77, 1.4), (3.5, 76, .5), (4, 74, 2.2), (6.5, 72, .5), (7, 70, 1), (8, 69, 2.6), (11, 72, 1), (12, 67, 3), (17, 74, 1), (18, 77, 1), (19, 81, 1), (20, 79, 2), (22, 77, 1), (23, 74, 1),
                            (24, 77, 1.4), (25.5, 76, .5), (26, 74, 1), (27, 72, 1), (28, 74, 2), (30, 73, 2), (32, 70, 1), (33, 74, 1), (34, 77, 1), (35, 82, 1), (36, 79, 2), (38, 76, 1), (39, 72, 1), (40, 77, 3), (43, 81, .5), (43.5, 79, .5), (44, 76, 1), (45, 74, 2.8)]:
            put(at + r.uniform(0, 0.025), piano(m, held * beat, 1.7), 0.42)
        for _ in range(15): put(r.uniform(0, 48), vibes(int(r.choice([86, 88, 89, 93, 81])), 0.3, 0.28), r.uniform(0.020, 0.045))      # drops
    song("record_rain", 48, 60 / 64, rain, 71, 0.34)

    def crabs(put, beat, r):
        C, F, G, A, D, D7 = (48, 60, 64, 67), (41, 60, 65, 69), (43, 59, 62, 67), (45, 60, 64, 69), (50, 62, 65, 69), (50, 60, 66, 69)
        for b, chord in enumerate([C, C, F, G, C, A, D, C, F, F, C, C, D7, G, C, C]):
            low, *hand = chord; fifth = low + 7 if low < 45 else low - 5
            for q in (0, 2):
                now = G if (b == 6 and q == 2) or (b == 14 and q == 2) else chord
                put(b * 4 + q, bass(now[0] if q == 0 or now is G else fifth, 0.42 * beat), 0.52, 0.4)
                for m in now[1:]: put(b * 4 + q + 1, harp(m, 0.16), 0.13)
            for q in range(4): put(b * 4 + q + 0.5, tick(r), 0.028 if q % 2 else 0.040)
            put(b * 4 + 1, brush(r, 0.07), 0.024); put(b * 4 + 3, brush(r, 0.07), 0.030)
        for at, m, held in [(0, 67, .4), (.5, 72, .4), (1, 76, .4), (1.5, 72, .4), (2, 74, .9), (3, 72, .4), (3.5, 69, .4), (4, 67, .9), (5, 64, .9), (6, 67, 1.5), (8, 69, .4), (8.5, 72, .4), (9, 77, .4), (9.5, 72, .4), (10, 76, .9), (11, 74, .4), (11.5, 72, .4),
                            (12, 71, .9), (13, 67, .9), (14, 74, 1.5), (16, 67, .4), (16.5, 72, .4), (17, 76, .4), (17.5, 72, .4), (18, 74, .9), (19, 72, .4), (19.5, 69, .4), (20, 69, .9), (21, 76, .9), (22, 72, 1.5), (24, 74, .4), (24.5, 77, .4), (25, 74, .4), (25.5, 72, .4), (26, 71, .4), (26.5, 74, .4), (27, 71, .4), (27.5, 67, .4), (28, 72, .9), (29.5, 71, .4), (30, 72, 1.3),
                            (32, 81, 1.4), (33.5, 79, .4), (34, 77, .9), (35, 76, .9), (36, 77, .9), (37, 72, .9), (38, 69, 1.5), (40, 79, 1.4), (41.5, 77, .4), (42, 76, .9), (43, 74, .9), (44, 76, .9), (45, 72, .9), (46, 67, 1.5), (48, 78, .9), (49, 74, .4), (49.5, 72, .4), (50, 74, .9), (51, 69, .9),
                            (52, 71, .4), (52.5, 74, .4), (53, 79, .9), (54, 77, .4), (54.5, 74, .4), (55, 71, .4), (55.5, 67, .4), (56, 67, .4), (56.5, 72, .4), (57, 76, .4), (57.5, 79, .4), (58, 77, .4), (58.5, 74, .4), (59, 71, .4), (59.5, 74, .4), (60, 72, .9), (61, 67, .4), (61.5, 71, .4), (62, 72, 1.2)]:
            put(at + r.uniform(0, 0.02), reed(m, held * beat, r), 0.26)
    song("record_crabs", 64, 60 / 104, crabs, 73, 0.18)


gifts()
records()
