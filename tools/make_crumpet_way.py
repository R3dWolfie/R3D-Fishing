#!/usr/bin/env python3
"""Finds Crumpet's way round the map (src/crumpet/crumpet_way.gd) over the frozen heights.
Prints the lists to paste there. Needs numpy. --picture FILE draws it over the chart."""
import heapq, json, sys
from pathlib import Path

import numpy as np

MAP = Path(__file__).resolve().parents[1] / "assets/map"
CELL, HALF, N = 2.5, 500, 401
DEEP = -5.0            # at least this much water
WIDE = 15.0            # all round it, as far from its middle
EDGE = 470 - 45

# Where it rests, and what it looks at from there.
PLACES = [
    ("in sight of the pier", (-46, -92), (0, -61)),
    ("between Threadwind and the lighthouse", (-206, 12), (-285, -35)),
    ("over the Ferry Flats", (-160, -178), (-165, -250)),
    ("off Bobbin Hill", (73, -140), (140, -125)),
    ("off Velvet Brim", (262, -96), (330, -60)),
    ("between the two small islands", (166, 114), (117, 92)),
    ("between Kettle Bank and Wickwater", (2, 180), (30, 268)),
    ("by the Coral Steps, east of home", (92, -10), (0, 0)),
]


def world(c):
    return c[1] * CELL - HALF, c[0] * CELL - HALF


def cell(p):
    return int(round((p[1] + HALF) / CELL)), int(round((p[0] + HALF) / CELL))


def disc(mask, metres):
    out = mask.copy()
    r = int(np.ceil(metres / CELL))
    for dz in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if (dx * dx + dz * dz) * CELL * CELL <= metres * metres:
                out |= np.roll(np.roll(mask, dz, 0), dx, 1)
    return out


heights = np.fromfile(MAP / "heights.bin", "<i2").reshape(N, N) * 0.01
z, x = np.meshgrid(np.arange(N) * CELL - HALF, np.arange(N) * CELL - HALF, indexing="ij")
shut = disc(heights > DEEP, WIDE)
fixed = np.zeros((N, N), bool)
for plan in json.loads((MAP / "isles.json").read_text()):
    for site in plan["sites"]:
        fixed |= np.hypot(x - site[0], z - site[1]) < plan["radius"] + WIDE
fixed |= (np.abs(x) < 9 + WIDE) & (z < -20) & (z > -66 - WIDE)          # the pier and the water its docks take
shut |= fixed | (np.hypot(x, z) > EDGE)
near = disc(shut, 12.0) * 1.2 + disc(shut, 24.0) * 0.6                    # rather a little further out


def way(a, b):
    a, b = cell(a), cell(b)
    assert not shut[a] and not shut[b], (world(a), shut[a], world(b), shut[b])
    seen, back, heap = {a: 0.0}, {}, [(0.0, a)]
    while heap:
        _, c = heapq.heappop(heap)
        if c == b:
            break
        for dz in (-2, -1, 0, 1, 2):
            for dx in (-2, -1, 0, 1, 2):
                if (dx, dz) == (0, 0) or (abs(dx) == 2 and abs(dz) != 1) or (abs(dz) == 2 and abs(dx) != 1):
                    continue
                d = (c[0] + dz, c[1] + dx)
                if shut[d]:
                    continue
                cost = seen[c] + np.hypot(dx, dz) * (1 + near[d])
                if cost < seen.get(d, 1e9):
                    seen[d], back[d] = cost, c
                    heapq.heappush(heap, (cost + np.hypot(d[0] - b[0], d[1] - b[1]), d))
    path = [b]
    while path[-1] != a:
        path.append(back[path[-1]])
    return [world(c) for c in reversed(path)]


def clear(a, b, limit):
    n = max(2, int(np.hypot(b[0] - a[0], b[1] - a[1]) / 2))
    for t in np.linspace(0, 1, n):
        c = cell((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
        if shut[c] or near[c] > limit:
            return False
    return True


def straighten(path):
    """Fewer corners: skip whatever can be skipped without coming closer to anything."""
    out, i = [path[0]], 0
    while i < len(path) - 1:
        j = len(path) - 1
        worst = max(near[cell(p)] for p in path[i:j + 1])
        while j > i + 1 and not clear(path[i], path[j], max(near[cell(p)] for p in path[i:j + 1])):
            j -= 1
        out.append(path[j])
        i = j
    return out


def rounded(path, times=3):
    for _ in range(times):
        out = [path[0]]
        for a, b in zip(path, path[1:]):
            long = np.hypot(b[0] - a[0], b[1] - a[1])
            k = min(0.25, 14.0 / max(long, 0.1))
            out += [(a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k), (a[0] + (b[0] - a[0]) * (1 - k), a[1] + (b[1] - a[1]) * (1 - k))]
        out.append(path[-1])
        path = out
    # Points closer than a few metres say nothing.
    thin = [path[0]]
    for p in path[1:-1]:
        if np.hypot(p[0] - thin[-1][0], p[1] - thin[-1][1]) > 5.0:
            thin.append(p)
    return thin + [path[-1]]


ways = []
for i, (name, at, look) in enumerate(PLACES):
    path = rounded(straighten(way(at, PLACES[(i + 1) % len(PLACES)][1])))
    assert all(not shut[cell(p)] for p in path), name
    long = sum(np.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(path, path[1:]))
    ways.append(path)
    print("# %s: %.0f m deep, %.0f m to the next, %d points" % (name, -heights[cell(at)], long, len(path)), file=sys.stderr)
print("const PLACES := [")
for name, at, look in PLACES:
    print("\t[Vector2(%d, %d), Vector2(%d, %d)],%s" % (*at, *look, "          # " + name))
print("]\nconst WAYS := [")
for path in ways:
    print("\t[%s]," % ", ".join("%d, %d" % (round(p[0]), round(p[1])) for p in path[1:-1]))
print("]")

if "--picture" in sys.argv:
    from PIL import Image, ImageDraw
    img = Image.open(MAP / "chart.png").convert("RGB").resize((1000, 1000))
    over = Image.fromarray((fixed * 90).astype("uint8")).resize((1000, 1000))
    img.paste((255, 80, 80), mask=over)
    d = ImageDraw.Draw(img)
    for path in ways:
        d.line([(p[0] + 500, p[1] + 500) for p in path], fill=(255, 240, 120), width=3)
    for i, (_, at, look) in enumerate(PLACES):
        d.ellipse([at[0] + 492, at[1] + 492, at[0] + 508, at[1] + 508], fill=(120, 220, 120), outline=(0, 0, 0))
        d.text((at[0] + 510, at[1] + 494), str(i), fill=(255, 255, 255))
    img.save(sys.argv[sys.argv.index("--picture") + 1])
