#!/usr/bin/env python3
"""Bakes one head into assets/map/great.bin: a round shape described by distances, turned into a
smooth skin once and for all, as that takes too long to do while playing. Needs numpy.

The file, gzipped: how many points, how many numbers in the fine and in the coarse list of
triangles, then the points, their normals, how much of the sky each one sees (and a 0), and the two
lists. Forward is -Z, one unit is half a head."""
import gzip
import pathlib

import numpy as np

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "map" / "great.bin"
AHEAD, BEHIND = 1.38, 1.12                 # how far it's stretched in front of its middle and behind it
# Six small eyes a side: x, y, z, how big. The same list is in shaders/great.gdshaderinc.
EYES = [(1.205, 1.080, 2.550, .160), (1.280, .980, 1.800, .245), (2.085, .920, .980, .305),
        (2.543, .980, .160, .240), (2.791, 1.120, -.520, .175), (2.626, 1.320, -1.080, .125)]


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def both(a, b, k):
    """Two shapes grown together, `k` is how softly."""
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * .25


def without(a, b, k):
    """`b` taken out of `a`."""
    return -both(-a, b, k)


def egg(p, middle, radii):
    p, r = p - np.array(middle), np.array(radii)
    far = np.linalg.norm(p / r, axis=-1)
    return far * (far - 1) / np.maximum(np.linalg.norm(p / (r * r), axis=-1), 1e-4)


def bow(q, a, b, c, n=26):
    """How far it is to a bent line."""
    t = np.linspace(0, 1, n)[:, None]
    line = (1 - t) ** 2 * np.array(a) + 2 * t * (1 - t) * np.array(b) + t * t * np.array(c)
    d = np.full(q.shape[:-1], 1e9)
    for a, b in zip(line[:-1], line[1:]):
        ab = b - a
        u = np.clip(((q - a) @ ab) / (ab @ ab), 0, 1)
        d = np.minimum(d, np.linalg.norm(q - a - u[..., None] * ab, axis=-1))
    return d


def lips(z):
    """How high the line of the mouth runs."""
    return -.70 - .10 * step(4.6, 3.0, z) + .84 * step(3.6, .3, z) ** 1.6


def shape(q):
    q = q.copy()
    q[..., 0] = np.sqrt(q[..., 0] ** 2 + 1e-4)          # both halves the same, without a crease in the middle
    y, z = q[..., 1], q[..., 2]
    d = egg(q, (0, .72, -1.7), (2.65, 2.0, 3.3))
    d = both(d, egg(q, (0, -.10, 2.3), (1.50, 1.02, 2.7)), 1.5)
    d = both(d, bow(q, (0, .38, 4.6), (0, .85, 2.8), (0, 2.1, .2)) - .50, 1.1)
    d = both(d, egg(q, (.60, -.38, 4.05), (.80, .60, 1.15)), .45)
    d = both(d, egg(q, (1.75, -.25, -.5), (1.3, 1.3, 2.1)), 1.2)
    d = both(d, egg(q, (0, -1.02, 2.40), (1.14, .60, 2.72)), .5)
    d = both(d, egg(q, (0, -.95, -1.4), (2.0, 1.15, 2.6)), 1.2)
    d = both(d, np.linalg.norm(q - np.array((0, .2, -4.6)), axis=-1) - 2.5, 2.6)
    for a, b, c, r, k in (((.62, 1.02, 2.9), (1.65, 1.98, 1.9), (2.58, 1.52, -.5), .36, .40), ((.45, 1.05, 4.), (1.2, 1.75, 2.4), (2.2, 2.35, -.4), .22, .35),
                          ((1.05, 1.42, 2.95), (2.35, 1.62, 1.2), (2.85, 1.72, -1.5), .17, .30), ((1.25, .72, 2.7), (2.45, .40, 1.1), (2.95, .78, -1.2), .15, .32)):
        d = both(d, bow(q, a, b, c) - r, k)
    # Folds round the corner of the mouth, and under the cheek.
    d = both(d, bow(q, (2.05, .72, .35), (2.95, .18, -.25), (2.15, -.72, -.15)) - .17, .22)
    d = without(d, bow(q, (2.35, .62, -.35), (3.15, .10, -.75), (2.30, -.90, -.70)) - .05, .20)
    d = without(d, bow(q, (2.20, .40, -1.0), (3.05, -.20, -1.35), (2.05, -1.15, -1.25)) - .04, .18)
    # A soft nose: a pad, a wing over each nostril, a groove down the middle to the lip.
    d = both(d, egg(q, (0, .36, 4.92), (.56, .38, .44)), .26)
    d = both(d, egg(q, (.34, .40, 4.98), (.26, .24, .30)), .12)
    d = without(d, egg(q, (.31, .33, 5.30), (.105, .070, .20)), .07)
    d = without(d, bow(q, (0, .30, 5.42), (0, -.05, 5.42), (0, -.52, 5.10)) - .035, .10)
    d = d + .11 * np.exp(-((y - lips(z)) / .095) ** 2) * step(-.6, .5, z) * step(5.6, 5.1, z)
    for ex, ey, ez, w in EYES:
        d = without(d, np.linalg.norm(q - np.array((ex + w * .35, ey, ez + w * .1)), axis=-1) - w * 1.05, w * .5)
    for i in range(3):
        zz = -2.9 - i * .55
        d = without(d, bow(q, (2.5, 1.2, zz + .4), (4.1, -.1, zz - .4), (2.3, -1.4, zz + .2)) - .07, .16)
    return d


def main():
    around = 144
    a = np.linspace(0, 2 * np.pi, around, endpoint=False) + .5 * np.pi
    middle = lambda z: np.interp(z, (-6.5, -1, 2, 4.0, 5.4), (.2, .25, -.15, -.05, .02))
    # The front is a cap seen from inside the snout, the rest rings along it.
    turn_at = 4.0
    cap = np.linspace(0, np.pi / 2, 41)[:-1]
    rings = np.concatenate([np.linspace(turn_at, -1.4, 85), -1.4 - 5.15 * np.linspace(0, 1, 26)[1:] ** 1.25])
    from_, way = [], []
    for t in cap:
        from_.append(np.tile((0, middle(turn_at), turn_at), (around, 1)))
        way.append(np.stack([np.cos(a) * np.sin(t), np.sin(a) * np.sin(t), np.full(around, np.cos(t))], -1))
    for z in rings:
        from_.append(np.tile((0, middle(z), z), (around, 1)))
        way.append(np.stack([np.cos(a), np.sin(a), 0 * a], -1))
    from_, way = np.array(from_), np.array(way)
    r = np.full(from_.shape[:2], 5.0)
    for _ in range(90):
        r = np.maximum(r - np.clip(shape(from_ + way * r[..., None]), -.2, 1) * .7, 0)
    # Where the upper lip hangs over the lower one the rays jump: even that out.
    for _ in range(5):
        r[1:-1] = r[1:-1] * .5 + (r[:-2] + r[2:]) * .125 + (np.roll(r, 1, 1) + np.roll(r, -1, 1))[1:-1] * .125
    q = from_ + way * r[..., None]
    e = .045
    n = np.stack([shape(q + np.eye(3)[i] * e) - shape(q - np.eye(3)[i] * e) for i in range(3)], -1)
    # How much of the sky it sees: less in folds, under the brow, along the lips.
    m = n / (np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9)
    dark = np.zeros(q.shape[:-1])
    for far, much in ((.10, .9), (.25, .8), (.55, .6), (1.1, .35)):
        dark += much * np.clip(1 - shape(q + m * far) / far, 0, 1)
    sky = np.round(np.clip(1 - .75 * dark, .06, 1) * 255) / 255
    ahead = q[..., 2:] > 0
    points = q * np.concatenate([np.ones_like(q[..., :2]), np.where(ahead, -AHEAD, -BEHIND)], -1)
    n = n * np.concatenate([np.ones_like(q[..., :2]), np.where(ahead, -1 / AHEAD, -1 / BEHIND)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9
    high = len(points)

    def triangles(every):
        i, j = np.meshgrid(np.arange(0, high - every, every), np.arange(0, around, every), indexing="ij")
        a, b = i * around + j, i * around + (j + every) % around
        c, d = a + every * around, b + every * around
        f = np.concatenate([np.stack([a, b, c], -1).reshape(-1, 3), np.stack([b, d, c], -1).reshape(-1, 3)])
        p = points.reshape(-1, 3)[f]
        area = np.cross(p[:, 2] - p[:, 0], p[:, 1] - p[:, 0])          # Godot's front is clockwise
        f = f[np.linalg.norm(area, axis=1) > 1e-7]
        p, m = points.reshape(-1, 3)[f], n.reshape(-1, 3)[f].sum(1)
        wrong = (np.cross(p[:, 2] - p[:, 0], p[:, 1] - p[:, 0]) * m).sum(1) < 0
        f[wrong] = f[wrong][:, [0, 2, 1]]
        return f.astype("<i4")

    fine, coarse = triangles(1), triangles(2)
    points = np.round(points * 2048) / 2048
    n = np.round(n * 512) / 512
    raw = np.array([points.shape[0] * around, fine.size, coarse.size], "<i4").tobytes() + points.astype("<f4").tobytes() + n.astype("<f4").tobytes() + np.stack([sky, 0 * sky], -1).astype("<f4").tobytes() + fine.tobytes() + coarse.tobytes()
    OUT.write_bytes(gzip.compress(raw, 9, mtime=0))
    print(OUT.name, "%d points, %d and %d triangles, %d KB" % (high * around, len(fine), len(coarse), OUT.stat().st_size // 1024))


if __name__ == "__main__":
    main()
