#!/usr/bin/env python3
"""Bake optional terrain patches over the original map, in centimetres."""
import json
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
MAP = ROOT / "assets/map"
CELL, HALF, N = 2.5, 500, 401

# x, z, in order of preference. All sites in a row use the same local layout.
PLANS = [
    ("thread", 40, 19.5, [(-150, 40), (-178, 108), (-225, 109)]),
    ("kettle", 41, 21, [(-65, 130), (-116, 213), (-169, 187)]),
    ("wick", 43, 24, [(30, 268), (95, 325), (-44, 310)]),
    ("brim", 40, 20, [(330, -60), (339, 12), (325, 84)]),
    ("bobbin", 40, 20, [(140, -125), (130, -160), (205, -124)]),
]


def ease(lo, hi, values):
    t = np.clip((values - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def island(key, x, z, shore, old, radius):
    r = np.hypot(x, z)
    a = np.arctan2(z, x)
    coast = shore + np.sin(3 * a + 0.6) * 1.6 + np.sin(5 * a) * 0.65
    # Broad sandy landing at the south end.
    coast += 2.0 * ease(0.3, 0.93, np.sin(a))
    rim = coast - r
    shelf = np.clip(rim * 0.29, -10.0, 2.7)
    surface = shelf + (1 - ease(3, 15, np.hypot(x + 9, z + 7))) * (
        {"thread": 3.2, "kettle": 3.7, "wick": 0.8, "brim": 3.0, "bobbin": 4.3}[key]
    )
    surface += np.sin(x * 0.23 + 0.4) * np.cos(z * 0.23) * ease(1.0, 4.0, rim) * 0.27
    # Wick has a tidal cut and a shallow lagoon inside the crescent.
    if key == "wick":
        pool = 1 - ease(6.5, 11.5, np.hypot(x + 2.0, (z + 4.5) * 0.89))
        inlet = (1 - ease(1.6, 5.5, np.abs(z + 4))) * ease(3, 14, -x)
        surface = surface * (1 - np.maximum(pool, inlet)) - 2.8 * np.maximum(pool, inlet)
    if key == "kettle":
        pool = 1 - ease(2.4, 5.7, np.hypot(x + 7.0, z + 1.0))
        surface = surface * (1 - pool) + 0.2 * pool
    # An untouched row of triangles surrounds every patch, including diagonals.
    blend = 1 - ease(shore + 4.5, radius - CELL * 2 ** 0.5, r)
    return np.rint(surface * 100 * blend + old * (1 - blend)).astype("<i2")


def bake():
    old = np.fromfile(MAP / "heights.bin", "<i2").reshape(N, N)
    metadata, output = [], bytearray()
    for key, radius, shore, candidates in PLANS:
        sites = []
        for cx, cz in candidates:
            start = np.ceil((np.array([cx, cz]) - radius + HALF) / CELL).astype(int)
            end = np.floor((np.array([cx, cz]) + radius + HALF) / CELL).astype(int) + 1
            i, j = start
            w, h = end - start
            x, z = np.meshgrid(np.arange(i, i + w) * CELL - HALF - cx,
                               np.arange(j, j + h) * CELL - HALF - cz)
            data = island(key, x, z, shore, old[j:j + h, i:i + w], radius)
            sites.append([cx, cz, int(i), int(j), int(w), int(h), len(output)])
            output.extend(data.tobytes())
        metadata.append({"id": key, "radius": radius, "shore": shore, "sites": sites})
    (MAP / "isles.json").write_text(json.dumps(metadata, indent=2) + "\n")
    (MAP / "isles.bin").write_bytes(output)


if __name__ == "__main__":
    bake()
