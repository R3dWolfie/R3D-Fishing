#!/usr/bin/env python3
"""Bakes the one fixed map: sea floor heights, ground tint and docs/map.png.

Bases are saved at real positions, so once people have saves worth keeping,
only change places nobody builds on yet. Needs numpy and Pillow."""
import pathlib
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
HALF, CELL = 500.0, 2.5
N = int(2 * HALF / CELL) + 1                     # 401 points a side
axis = -HALF + np.arange(N) * CELL
X, Z = np.meshgrid(axis, axis)                    # rows are z, columns are x


def noise(scale, seed, octaves=3):
    """Smooth random field, about -1..1. `scale` is metres per bump."""
    total, size, weight = np.zeros_like(X), scale, 1.0
    for o in range(octaves):
        rng = np.random.default_rng(seed * 101 + o)
        n = int(2 * HALF / size) + 4
        g = rng.uniform(-1, 1, (n, n))
        u, v = (X + HALF) / size, (Z + HALF) / size
        i, j = u.astype(int), v.astype(int)
        fu, fv = u - i, v - j
        fu, fv = fu * fu * fu * (fu * (fu * 6 - 15) + 10), fv * fv * fv * (fv * (fv * 6 - 15) + 10)
        top = g[j, i] * (1 - fu) + g[j, i + 1] * fu
        low = g[j + 1, i] * (1 - fu) + g[j + 1, i + 1] * fu
        total += (top * (1 - fv) + low * fv) * weight
        size, weight = size / 2.1, weight * 0.5
    return total


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def oval(cx, cz, rx, rz):
    return np.hypot((X - cx) / rx, (Z - cz) / rz)


def mix(a, b, t):
    return a * (1 - t) + b * t


def island(h, cx, cz, shore, top, rise, wobble, beach=0.24):
    """Land with a beach that slopes into whatever sea floor is already there."""
    d = np.hypot(X - cx, Z - cz) + wobble - shore
    land = np.minimum(-d * 0.22, 2.2) + smooth(14, 14 + rise, -d) * top
    under = -(np.minimum(d, 50) * beach + np.maximum(d - 50, 0) * 0.13)
    w = smooth(0, 1, 1 - np.clip((d - 25) / 70, 0, 1))
    return np.where(d < 0, land, mix(h, np.maximum(under, np.minimum(h, under)), w))


big, mid, fine = noise(120, 1), noise(55, 2), noise(16, 3, 2)
R = np.hypot(X, Z)

# Open floor: about 30 m near home, sliding down to the north.
H = -(30 + 10 * big + 22 * smooth(60, -330, Z) + 18 * smooth(250, 460, R)) + mid * 4

# Kelp Shelf, south: wide, shallow and safe.
t = 1 - smooth(0.6, 1.08, oval(10, 165, 215, 140) + mid * 0.12)
H = mix(H, -(10 + 4 * mid) + fine * 0.8, t)

# Coral Steps, east: five flat ledges going down.
e = oval(215, -15, 125, 165) + mid * 0.1
t = 1 - smooth(0.72, 1.08, e)
run = np.clip((X - 105 + mid * 16) / 205, 0, 0.999) * 5
step = np.floor(run) + smooth(0.62, 1.0, run % 1)
H = mix(H, -(8 + step * 6.2) + fine * 0.7, t)

# Ferry Flats, north west: grey silt around a big wreck.
t = 1 - smooth(0.55, 1.05, oval(-165, -250, 115, 85) + mid * 0.1)
H = mix(H, -58 + fine * 0.8 + mid * 1.5, t)

# Smoker Field, north east: a basin full of vent chimneys.
t = 1 - smooth(0.5, 1.05, oval(245, -285, 120, 100) + mid * 0.12)
H = mix(H, -100 + mid * 5, t)
rng = np.random.default_rng(44)
for _ in range(26):
    a, r = rng.uniform(0, 2 * np.pi), 85 * np.sqrt(rng.uniform())
    d = np.hypot(X - (245 + np.cos(a) * r), Z - (-285 + np.sin(a) * r))
    H += rng.uniform(9, 24) * np.exp(-(d / rng.uniform(4.5, 7.5)) ** 2)

# The Well, far north: a hole with no bottom you can see.
w = oval(10, -395, 78, 66) + mid * 0.07
H = mix(H, -82 + mid * 4, 1 - smooth(0.9, 1.9, w))
H = mix(H, -188 + fine * 2, 1 - smooth(0.6, 0.98, w))

# Islands. Home first, with the noise it needs to look lived in.
H = island(H, 0, 0, 34, 3.0, 20, mid * 4.0) + np.where(R < 30, fine * 0.3, 0)
H = island(H, -285, -35, 46, 13.5, 30, mid * 6.0, 0.3) + np.where(np.hypot(X + 285, Z + 35) < 40, fine * 0.5, 0)
for cx, cz, size in [(118, 92, 13), (-96, 118, 16), (30, 268, 18), (205, 150, 12), (-150, 40, 10), (330, -60, 14)]:
    H = island(H, cx, cz, size, 0.9, 8, mid * 2.5)

# A proper hill on home island: the first cave is inside it.
hill = np.hypot(X - 9, Z - 9) + mid * 1.5
H = np.where(R < 34, H + 8.5 * smooth(24, 9, hill), H)

# A flat lane from the home beach to the pier.
lane = smooth(-14, -22, Z) * (1 - smooth(3, 8, np.abs(X))) * (Z > -42)
H = mix(H, np.minimum(H, 0.7), lane)

# Lantern Trench, straight off the end of the pier.
e = np.hypot(X / 95, (Z + 105) / 42) + mid * 0.07 + fine * 0.03
t = 1 - smooth(0.55, 1.08, e)
t = t + np.sin(t * 4 * np.pi) * 0.045
H = mix(H, -60 + mid * 3 + fine * 1.5, np.clip(t, 0, 1.02))

# Past the edge the floor falls away.
H = mix(H, -230.0, smooth(462, 505, R))

# Flat shelf in front of the shop so it never sits in a hillside.
shop = 1 - smooth(5, 10, np.hypot(X + 9.5, Z + 19))
H = mix(H, 2.1, shop)

out = ROOT / "assets" / "map"
out.mkdir(parents=True, exist_ok=True)


def ground(x, z):
    """Height on the exact triangles the game uses."""
    fx, fz = np.clip((x + HALF) / CELL, 0, N - 1.001), np.clip((z + HALF) / CELL, 0, N - 1.001)
    i, j = fx.astype(int), fz.astype(int)
    u, v = fx - i, fz - j
    a, b, c, d = H[j, i], H[j, i + 1], H[j + 1, i], H[j + 1, i + 1]
    return np.where(u + v < 1, a + (b - a) * u + (c - a) * v, d + (c - d) * (1 - u) + (b - d) * (1 - v))


import cave_plan
H = np.round(H * 100) / 100
caves = cave_plan.plan(ground)
CUT, _ = caves.open_at_surface(X, Z)                       # ground points a cave breaks through
cells = np.zeros_like(CUT)
for dj in (0, 1):
    for di in (0, 1):
        cells[:N - 1, :N - 1] |= CUT[dj:N - 1 + dj, di:N - 1 + di]
NEAR_CUT = CUT.copy()
for _ in range(2):
    NEAR_CUT |= np.roll(NEAR_CUT, 1, 0) | np.roll(NEAR_CUT, -1, 0) | np.roll(NEAR_CUT, 1, 1) | np.roll(NEAR_CUT, -1, 1)
cave_plan.save(caves, out, CUT, cells, CELL, HALF)
(out / "heights.bin").write_bytes(np.round(H * 100).astype("<i2").tobytes())

# Ground tint, 101 x 101, multiplied over the normal sand and rock colours.
tint = np.ones((N, N, 3))
def wash(mask, color):
    global tint
    tint = tint * (1 - mask[..., None]) + np.array(color) * mask[..., None]
wash(1 - smooth(0.7, 1.15, oval(10, 165, 215, 140)), (0.86, 1.0, 0.72))
wash(1 - smooth(0.8, 1.15, oval(215, -15, 125, 165)), (1.12, 0.86, 0.84))
wash(1 - smooth(0.7, 1.15, oval(-165, -250, 115, 85)), (0.78, 0.84, 0.9))
wash(1 - smooth(0.6, 1.15, oval(245, -285, 120, 100)), (0.62, 0.48, 0.5))
wash(1 - smooth(0.8, 1.8, w), (0.5, 0.55, 0.85))
wash((1 - smooth(50, 66, np.hypot(X + 285, Z + 35))) * (H > -1), (0.74, 0.86, 0.8))
wash(1 - smooth(34, 44, R), (1.0, 1.0, 1.0))
(out / "tint.bin").write_bytes(np.clip(tint[::4, ::4] * 200, 0, 255).astype(np.uint8).tobytes())

# Picture for the docs.
stops = [(-230, (4, 6, 18)), (-188, (10, 10, 40)), (-100, (16, 34, 84)), (-60, (22, 66, 122)), (-30, (38, 120, 160)), (-12, (88, 184, 190)), (-0.01, (170, 226, 208)), (0, (240, 222, 170)), (1.6, (236, 214, 150)), (1.7, (134, 186, 88)), (14, (84, 138, 74))]
img = np.stack([np.interp(H, [s[0] for s in stops], [s[1][c] for s in stops]) for c in range(3)], -1)
gx, gz = np.gradient(H)
img = np.clip(img * (1 + np.clip((gx + gz) * 0.12, -0.3, 0.3))[..., None], 0, 255).astype(np.uint8)
im = Image.fromarray(img).resize((1203, 1203), Image.NEAREST)
im.save(ROOT / "assets" / "map" / "chart.png")             # no names on this one: the game writes them, as large as they have to be (src/book/map_page.gd)
d = ImageDraw.Draw(im)
font = ImageFont.truetype(str(ROOT / "assets/fonts/Jersey15.ttf"), 30)
for name, x, z in [("Home", 0, 4), ("Lantern Trench", 0, -105), ("Kelp Shelf", 10, 175), ("Coral Steps", 215, -10), ("Lighthouse", -285, -35), ("Ferry Flats", -165, -250), ("Smoker Field", 245, -285), ("The Well", 10, -395)]:
    d.text(((x + HALF) / (2 * HALF) * 1203, (z + HALF) / (2 * HALF) * 1203), name, font=font, fill="white", stroke_width=3, stroke_fill="#0d2b45", anchor="mm")
im.save(ROOT / "docs" / "map.png")


def at(x, z): return round(float(H[int(round((z + HALF) / CELL)), int(round((x + HALF) / CELL))]), 1)
for name, x, z in [("pier end", 0, -60), ("10 out", 0, -70), ("22 out", 0, -82), ("trench", 0, -105), ("shop", -9.5, -19), ("home top", 0, 0), ("south beach", 0, 40), ("kelp", 10, 165), ("coral top", 130, 0), ("coral low", 300, 0), ("light isle", -285, -35), ("ferry", -165, -250), ("smokers", 245, -285), ("well", 10, -395), ("rim", 10, -320)]:
    print(f"{name:12s} {at(x, z)}")
print("land share", round(float((H > 0).mean()) * 100, 2), "%")

# ---------------------------------------------------------------- resources
# Baked rather than rolled at run time: node numbers go into saves and over the
# network, so they have to be the same on every computer.
import json
SLOPE = np.hypot(*np.gradient(H, CELL))
rng = np.random.default_rng(9)
taken = []


def scatter(kind, count, zone, low, high, max_slope, apart, size=(0.85, 1.2)):
    cx, cz, rx, rz = zone
    ok = (np.hypot((X - cx) / rx, (Z - cz) / rz) < 1) & (H > low) & (H < high) & (SLOPE < max_slope)
    ok &= ~((np.abs(X) < 5) & (Z < -12) & (Z > -66))                       # the pier
    ok &= ~NEAR_CUT                                                       # cave mouths
    ok &= np.hypot(X + 9.5, Z + 19) > 8                                     # the shop
    ok &= np.hypot(X + 289, Z + 30) > 11                                    # the lighthouse
    spots = np.argwhere(ok)
    rng.shuffle(spots)
    got = []
    for j, i in spots:
        x, z = axis[i] + rng.uniform(-1, 1), axis[j] + rng.uniform(-1, 1)
        if all((x - a) ** 2 + (z - b) ** 2 > max(apart, c) ** 2 for a, b, c in taken if abs(x - a) < 12):
            taken.append((x, z, apart * 0.6))
            got.append([round(float(x), 2), round(float(z), 2), round(float(rng.uniform(0, 6.28)), 2), round(float(rng.uniform(*size)), 2)])
            if len(got) == count:
                break
    if len(got) < count:
        print(f"  only {len(got)} of {count} {kind} fit in {zone}")
    nodes.extend([kind, *g] for g in got)


nodes = []
HOME, ISLE = (0, 0, 46, 46), (-285, -35, 60, 60)
ISLETS = [(118, 92, 24, 24), (-96, 118, 26, 26), (30, 268, 28, 28), (205, 150, 24, 24), (-150, 40, 22, 22), (330, -60, 24, 24)]
KELP, CORAL, FERRY = (10, 165, 205, 130), (215, -15, 120, 160), (-165, -250, 100, 75)
BAY, TRENCH = (0, -10, 75, 75), (0, -100, 95, 50)

scatter("palm", 18, HOME, 1.3, 14, 0.6, 5.0, (0.9, 1.25))
scatter("pine", 42, ISLE, 1.7, 14, 0.7, 4.5, (0.85, 1.35))
scatter("boulder", 9, HOME, -1.0, 9, 0.8, 5.0)
scatter("boulder", 16, ISLE, -1.0, 14, 1.0, 5.0)
scatter("pebble", 30, HOME, 0.2, 4, 0.8, 2.2)
scatter("driftwood", 26, HOME, 0.15, 1.6, 0.6, 2.6)
scatter("driftwood", 18, ISLE, 0.15, 1.6, 0.8, 2.6)
scatter("tuft", 44, HOME, 1.6, 14, 0.8, 1.8)
scatter("tuft", 44, ISLE, 1.6, 14, 0.9, 2.2)
for islet in ISLETS:
    scatter("palm", 3, islet, 0.9, 5, 0.6, 3.4, (0.8, 1.1))
    scatter("driftwood", 4, islet, 0.1, 1.4, 0.8, 2.4)
    scatter("pebble", 3, islet, 0.1, 3, 0.8, 2.0)
scatter("sandpile", 22, BAY, -9, -1.6, 0.6, 3.5)
scatter("sandpile", 40, KELP, -12, -2, 0.6, 5.0)
scatter("kelp", 26, BAY, -12, -4.5, 0.7, 3.0)
scatter("kelp", 130, KELP, -17, -5, 0.7, 4.0)
scatter("copper", 10, BAY, -13, -5.5, 2.5, 5.0)
scatter("copper", 18, TRENCH, -34, -11, 4.0, 5.0)
scatter("copper", 60, CORAL, -34, -7, 4.0, 6.0)
scatter("scrap", 8, (24, -100, 26, 18), -64, -45, 2.0, 4.0)
scatter("scrap", 34, FERRY, -64, -50, 1.2, 5.0)
cave_nodes = cave_plan.things(caves)
nodes.extend(cave_nodes)
baits = len(nodes)
scatter("bait", 6, (0, -72, 26, 16), -25, -11, 4.0, 5.5)
scatter("bait", 10, (0, -95, 60, 50), -43, -25, 4.0, 6.0)
scatter("bait", 14, TRENCH, -64, -43, 2.5, 6.0)
beds, nodes = [n[1:3] for n in nodes[baits:]], nodes[:baits]
# Added later, so it has to stay at the end.
FIELDS = [("daisy", 12, 12), ("poppy", 9, 9), ("tulip", 8, 8), ("bluebell", 6, 12), ("lavender", 5, 12), ("sunflower", 5, 8)]
for kind, home, isle in FIELDS:
    scatter(kind, home, HOME, 1.7, 14, 0.8, 1.6, (1.0, 1.5))
    scatter(kind, isle, ISLE, 1.7, 17, 0.9, 1.8, (1.0, 1.6))
for islet, kind in zip(ISLETS, ["tulip", "daisy", "lavender", "poppy", "bluebell", "sunflower"]):
    scatter(kind, 4, islet, 0.9, 5, 0.8, 1.2, (1.0, 1.4))
(out / "places.json").write_text("{\"nodes\": [\n" + ",\n".join(json.dumps(n) for n in nodes) + "\n],\n\"bait\": " + json.dumps(beds) + "}\n")
from collections import Counter
cave_plan.report(caves, ground)
cave_plan.picture(caves, ground, im, ROOT)
print(len(nodes), "nodes", dict(Counter(n[0] for n in nodes)), len(beds), "bait beds")

# Optional later islands are separate from the original map and its node IDs.
import make_isles
make_isles.bake()
