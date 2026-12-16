"""Where the caves are, what's in them, and the picture of them for the docs."""
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from caves import Caves, VOX, CHUNK, LOW, SIZE

SYSTEMS = [
    ("Smuggler's Hollow", (255, 190, 90)),
    ("Under the Light", (255, 120, 110)),
    ("The Sieve", (255, 140, 210)),
    ("The Long Dark", (130, 210, 255)),
]


def plan(ground):
    g = lambda x, z: float(ground(np.array([float(x)]), np.array([float(z)]))[0])
    c = Caves(ground)
    c.system = []

    def under(x, z, ry, cover=4.0):
        """Middle height of a hall that keeps `cover` metres of rock over it."""
        return g(x, z) - cover - ry

    # 1. Home: walk in from the hillside, dive out into the trench.
    c.system.append(0)
    c.tunnel([(4, 4.4, -19), (6, 3.6, -11), (8, 3.4, -2)], 2.9, flat=True)
    c.mouths.append(np.array([4, 4.4, -19.0]))
    c.hall("Smuggler's Hollow", 9, 3.2, 9, 12.5, 5.6, 11.5, floor=1.0, water=0.0, land=True)
    c.tunnel([(16, 0.5, 14), (18.5, -5, 14), (19, -11, 6), (17, -16, -5)])
    y = -15.0
    c.hall("The Bell Room", 15, y, -15, 11, 6.5, 9.5, floor=y - 1.6, water=y - 2.2)
    c.tunnel([(17, -16, -8), (15, -18.5, -12)], 2.6)
    c.tunnel([(18, y - 3, -20), (21, -23, -30), (24, -28, -44), (26, -33, -58), (27, -38, -76)], out=True)
    n1 = len(c.runs)

    # 2. Lighthouse Isle: a beach cave, a hall under the hill, a way to the ferry.
    c.tunnel([(-238, 3.0, -24), (-250, 3.2, -28), (-262, 3.0, -33)], 2.9, flat=True)
    c.mouths.append(np.array([-238, 3.0, -24.0]))
    c.hall("Keeper's Cellar", -273, 2.8, -38, 12.5, 5.2, 11, floor=0.9, water=0.0, land=True)
    c.tunnel([(-268, 0.4, -46), (-262, -8, -54), (-250, -22, -68)])
    x, z = -240, -84
    y = under(x, z, 6, 5)
    c.hall("Lamp Oil Hall", x, y, z, 11, 6, 10, floor=y - 1.6, water=y - 2.2)
    c.tunnel([(-250, -22, -68), (-246, y - 3, -78)])
    x2, z2 = -214, -140
    y2 = under(x2, z2, 4.5, 6)
    c.tunnel([(-236, y - 3, -90), (-226, (y + y2) / 2 - 2, -114), (x2, y2 - 2, z2), (-200, g(-200, -175) - 9, -175), (-186, g(-186, -202) - 5, -202), (-180, g(-180, -214) + 1, -214)], out=True)
    c.bell(x2, y2, z2)
    n2 = len(c.runs)

    # 3. Coral Steps: short swim-throughs full of holes.
    y = under(196, -20, 5.5, 4)
    c.hall("The Sieve", 196, y, -20, 11, 5.5, 10, floor=y - 1.2, water=y - 1.8)
    for end in [(158, -42), (166, 14), (236, -44), (228, 22)]:
        h = g(*end)
        ux, uz = end[0] - 196, end[1] + 20
        c.tunnel([(196 + ux * 0.15, y - 2.6, -20 + uz * 0.15), (196 + ux * 0.6, min(y - 3, g(196 + ux * 0.6, -20 + uz * 0.6) - 5.5), -20 + uz * 0.6), (end[0], h + 0.5, end[1])], 2.5, out=True)
    n3 = len(c.runs)

    # 4. The Long Dark: from the trench all the way north, with air to carry you.
    c.tunnel([(-8, -60, -164), (-8, -54, -146), (-6, -52, -128)], 3.2, out=True)
    y = under(-8, -184, 7, 6)
    c.hall("First Breath", -8, y, -184, 14, 7, 13, floor=y - 1.8, water=y - 2.4)
    c.tunnel([(-8, -60, -164), (-8, y - 3.4, -175)], 3.0)
    first = y
    # West, to the ferry.
    yw = under(-72, -214, 4.5, 6)
    c.tunnel([(-16, first - 3.2, -188), (-44, (first + yw) / 2 - 3, -204), (-72, yw - 2, -214), (-104, g(-104, -232) - 8, -232), (-128, g(-128, -240) - 4, -240), (-138, g(-138, -242) + 1, -242)], out=True)
    c.bell(-72, yw, -214)
    # East, to the smokers.
    ye = under(62, -214, 4.5, 6)
    c.tunnel([(0, first - 3.2, -188), (30, (first + ye) / 2 - 3, -200), (62, ye - 2, -214), (98, g(98, -232) - 9, -232)])
    c.bell(62, ye, -214)
    x, z = 124, -244
    y = under(x, z, 6.5, 6)
    c.hall("The Boiler", x, y, z, 13, 6.5, 12, floor=y - 1.7, water=y - 2.3)
    c.tunnel([(98, g(98, -232) - 9, -232), (115, y - 3.2, -240)])
    yb = -101
    c.tunnel([(130, y - 3.2, -250), (150, -88, -262), (170, -96, -272), (190, yb, -280), (206, g(206, -284) + 1.5, -284)], out=True)
    c.bell(162, -90, -268, 4.2)
    # North, down beside the Well.
    yn = under(2, -238, 4.5, 6)
    c.tunnel([(-6, first - 3.2, -194), (0, (first + yn) / 2 - 3, -216), (2, yn - 2, -238), (-10, g(-10, -270) - 9, -270)])
    c.bell(2, yn, -238)
    x, z = -22, -292
    y = under(x, z, 7, 7)
    c.hall("Halfway Down", x, y, z, 13, 7, 12, floor=y - 1.8, water=y - 2.4)
    c.tunnel([(-10, g(-10, -270) - 9, -270), (-18, y - 3.4, -284)])
    half = y
    c.tunnel([(-30, half - 3.2, -297), (-52, -110, -312), (-74, -118, -330), (-88, -128, -352), (-92, -140, -374), (-86, -152, -394)])
    c.bell(-58, -110, -318, 4.4)
    c.bell(-90, -129.5, -358, 4.4)
    c.hall("The Last Lamp", -84, -152, -398, 12, 7, 11, floor=-153.8, water=-154.4)
    c.tunnel([(-80, -155.5, -402), (-74, -164, -400), (-62, -173, -398), (-50, -180, -397), (-36, -183, -396)], out=True)
    c.bell(-66, -168, -399, 4.2)
    c.ends = [n1, n2, n3, len(c.runs)]
    return c


def save(c, out, cut, cells, cell, half):
    blocks = c.mesh(cells, cell, half)
    head, body = [], b""
    for v, i in blocks:
        head.append([len(body), len(v), len(i)])
        body += v.tobytes() + i.tobytes()
    (out / "cave_rock.bin").write_bytes(body)
    field = c.blocks()
    (out / "cave_field.bin").write_bytes(b"".join(b for _, b in field))
    data = {
        "low": LOW.tolist(), "voxel": VOX, "block": CHUNK,
        "rock": head, "field": [list(map(int, k)) for k, _ in field],
        "cut": [int(j) * cut.shape[1] + int(i) for j, i in np.argwhere(cut)],
        "halls": [{k: (np.round(v, 2).tolist() if isinstance(v, list) else (round(v, 2) if isinstance(v, float) else v)) for k, v in h.items()} for h in c.halls],
        "runs": [np.round(r, 2).tolist() for r in c.runs],
        "bells": [{"at": np.round(b["at"], 2).tolist(), "r": b["r"], "water": b["water"]} for b in c.bells],
    }
    (out / "caves.json").write_text(json.dumps(data))
    c.stats = (len(blocks), sum(len(i) for _, i in blocks) // 3, len(field))


def things(c):
    """Crystals, glowcaps, ore and rock formations on cave floors and roofs."""
    rng = np.random.default_rng(31)
    s = c.v < -0.2
    xs, ys, zs = [LOW[k] + np.arange(SIZE[k]) * VOX for k in range(3)]
    H = c.height(*np.meshgrid(xs, zs, indexing="ij"))
    deep = (ys[None, :, None] - H[:, None, :]) < -2.5
    floor = np.argwhere(s[:, 1:, :] & ~s[:, :-1, :] & deep[:, 1:, :]) + [0, 1, 0]
    roof = np.argwhere(s[:, :-1, :] & ~s[:, 1:, :] & deep[:, :-1, :])
    used, nodes, decor, fish = [], [], [], []

    def exact(i, way):
        """Slide along a column to where the rock really starts."""
        a, b = c.v[i[0], i[1], i[2]], c.v[i[0], i[1] + way, i[2]]
        return LOW[1] + (i[1] + way * float(np.clip(a / (a - b), 0, 1))) * VOX

    def take(spots, way, count, apart, keep=lambda p: True):
        got = []
        for i in rng.permutation(spots)[:60000]:
            y = exact(i, way)
            p = np.array([xs[i[0]], y, zs[i[2]]])
            if not keep(p) or any(np.abs(p - q).max() < apart and np.linalg.norm(p - q) < apart for q in used[-400:]):
                continue
            used.append(p)
            got.append([round(float(v), 2) for v in p])
            if len(got) == count:
                break
        return got

    def flat(p):
        around = [c.at(np.array([[p[0] + dx, p[1] - 0.9, p[2] + dz], [p[0] + dx, p[1] + 0.9, p[2] + dz]])) for dx, dz in ((1.3, 0), (-1.3, 0), (0, 1.3), (0, -1.3))]
        return all(a[0] > 0 and a[1] < 0 for a in around)

    def in_hall(p):
        return any(abs(p[0] - h["at"][0]) < h["r"][0] and abs(p[2] - h["at"][2]) < h["r"][2] and abs(p[1] - h["floor"]) < 1.2 for h in c.halls)

    spin = lambda: round(float(rng.uniform(0, 6.28)), 2)
    grow = lambda a, b: round(float(rng.uniform(a, b)), 2)
    for kind, count, apart, keep in [("crystal", 64, 5.0, lambda p: p[1] < -8 and flat(p)), ("copper", 34, 5.0, flat), ("glowcap", 60, 3.0, lambda p: in_hall(p) and flat(p)), ("pebble", 16, 4.0, lambda p: p[1] > 0.4 and flat(p))]:
        nodes += [[kind, p[0], p[2], spin(), grow(0.8, 1.25), p[1]] for p in take(floor, -1, count, apart, keep)]
    decor += [["stub", *p, spin(), grow(0.5, 1.5)] for p in take(floor, -1, 170, 2.2, lambda p: not in_hall(p))]
    decor += [["spike", *p, spin(), grow(0.5, 1.7)] for p in take(roof, 1, 330, 1.8)]
    decor += [["shroom", *p, spin(), grow(0.6, 1.6)] for p in take(floor, -1, 150, 2.0)]
    wet = np.argwhere((c.v < -1.6) & (ys[None, :, None] < -3) & (ys[None, :, None] < H[:, None, :] - 3))
    for i in rng.permutation(wet)[:4000]:
        p = LOW + i * VOX
        if not any(np.hypot(p[0] - h["at"][0], p[2] - h["at"][2]) < max(h["r"][0], h["r"][2]) and p[1] > h["water"] - 1 for h in c.halls) and all(np.linalg.norm(p - q) > 9 for q in fish):
            fish.append(p)
    path = __import__("pathlib").Path(__file__).resolve().parent.parent / "assets" / "map" / "caves.json"
    data = json.loads(path.read_text())
    data["decor"] = decor
    data["fish"] = [[round(float(v), 2) for v in p] for p in fish]
    path.write_text(json.dumps(data))
    c.counts = {k: sum(n[0] == k for n in nodes) for k in ("crystal", "copper", "glowcap")}, len(decor), len(fish)
    return nodes


def report(c, ground):
    print("caves: %d blocks, %d triangles, %d field blocks" % c.stats, c.counts)
    lost = [n for n, ok in c.reachable() if not ok]
    if lost:
        raise SystemExit(f"cut off from the outside: {lost}")
    print(f"  every hall and bell can be reached, {len(c.mouths)} ways in")
    for h in c.halls:
        x, y, z = h["at"]
        top = y + h["r"][1]
        over = min(float(ground(np.array([x + dx]), np.array([z + dz]))[0]) - top * 1.0 for dx in (-4, 0, 4) for dz in (-4, 0, 4))
        print(f"  {h['name']:18s} floor {h['floor']:7.1f}  rock over it {over:5.1f} m")


def picture(c, ground, map_image, root):
    """The map seen from above with the caves drawn through the rock, and the
    long way north from the side."""
    W = 1203
    k = W / 1000.0
    font = lambda n: ImageFont.truetype(str(root / "assets/fonts/Jersey15.ttf"), n)
    top = Image.blend(map_image, Image.new("RGB", map_image.size, (8, 14, 30)), 0.45)
    d = ImageDraw.Draw(top)
    at = lambda x, z: ((x + 500) * k, (z + 500) * k)
    start = 0
    for n, (name, color) in zip(c.ends, SYSTEMS):
        for run in c.runs[start:n]:
            d.line([at(p[0], p[2]) for p in run], fill=color, width=7, joint="curve")
        start = n
    for h in c.halls:
        x, z = at(h["at"][0], h["at"][2])
        r = h["r"][0] * k
        d.ellipse([x - r, z - r, x + r, z + r], fill=(255, 244, 214), outline="#0d2b45", width=3)
    for b in c.bells:
        x, z = at(b["at"][0], b["at"][2])
        d.ellipse([x - 5, z - 5, x + 5, z + 5], fill="white", outline="#0d2b45", width=2)
    for m in c.mouths:
        x, z = at(m[0], m[2])
        d.polygon([(x, z - 11), (x + 10, z + 8), (x - 10, z + 8)], fill="#ffcf5c", outline="#0d2b45")
    for name, x, z, color in [("Smuggler's Hollow", 70, 26, 0), ("Under the Light", -285, 22, 1), ("The Sieve", 200, 12, 2), ("The Long Dark", 58, -176, 3)]:
        d.text(at(x, z), name, font=font(26), fill=SYSTEMS[color][1], stroke_width=3, stroke_fill="#0d2b45", anchor="mm")
    d.polygon([(40, 1140), (50, 1159), (30, 1159)], fill="#ffcf5c", outline="#0d2b45")
    d.text((62, 1150), "way in", font=font(24), fill="white", anchor="lm")
    d.ellipse([160, 1140, 180, 1160], fill=(255, 244, 214), outline="#0d2b45", width=3)
    d.text((190, 1150), "hall with air", font=font(24), fill="white", anchor="lm")
    d.ellipse([335, 1145, 345, 1155], fill="white", outline="#0d2b45", width=2)
    d.text((354, 1150), "small pocket of air", font=font(24), fill="white", anchor="lm")
    top.save(root / "docs" / "caves_top.png")

    # Side view: one path through rock, distance along the bottom, depth down the side.
    routes = [("Home to the trench", [(4, 4.4, -19), (9, 3, 9), (17, 0, 14), (19, -11, 6), (15, -16, -15), (21, -23, -30), (26, -33, -58), (27, -38, -76), (10, -50, -104), (-6, -52, -128), (-8, -60, -164)]),
              ("then north to the bottom of the Well", None)]
    path = list(routes[0][1])
    for p in [(-8, c.halls[5]["at"][1] - 2, -184)]:
        path.append(p)
    for run in c.runs[-4:]:
        path += [tuple(p) for p in run]
    path.append((10, -186, -395))
    P = np.array(path, float)
    seg = np.hypot(np.diff(P[:, 0]), np.diff(P[:, 2]))
    keep = np.r_[True, seg > 0.5]
    P = P[keep]
    s = np.r_[0, np.cumsum(np.hypot(np.diff(P[:, 0]), np.diff(P[:, 2])))]
    w, hgt = 1800, 720
    S = np.linspace(0, s[-1], w)
    px, pz = np.interp(S, s, P[:, 0]), np.interp(S, s, P[:, 2])
    Y = np.linspace(22, -205, hgt)
    H = ground(px, pz)
    pts = np.stack(np.broadcast_arrays(px[None, :], Y[:, None], pz[None, :]), -1).reshape(-1, 3)
    v = c.at(pts).reshape(hgt, w)
    rock = Y[:, None] < H[None, :]
    img = np.zeros((hgt, w, 3), float)
    depth = np.clip(-Y[:, None] / 200, 0, 1)[..., None]
    img[:] = np.where(Y[:, None, None] > 0, np.array([170, 214, 232]), np.array([44, 140, 170]) * (1 - depth) + np.array([6, 14, 44]) * depth)
    stone = np.array([96, 88, 96]) * (1 - depth * 0.55)
    img = np.where(rock[..., None], stone + ((np.arange(w)[None, :] // 9 + np.arange(hgt)[:, None] // 7) % 2)[..., None] * 4, img)
    hole = rock & (v < 0)
    air = np.zeros_like(hole)
    for h in c.halls:
        near = (np.hypot(px - h["at"][0], pz - h["at"][2]) < max(h["r"][0], h["r"][2]) + 3)[None, :] & (np.abs(Y - h["at"][1]) < h["r"][1] + 4)[:, None]
        air |= near & (Y[:, None] > h["water"])
    for b in c.bells:
        near = (np.hypot(px - b["at"][0], pz - b["at"][2]) < b["r"] + 2)[None, :] & (np.abs(Y - b["at"][1]) < b["r"] + 2)[:, None]
        air |= near & (Y[:, None] > b["water"])
    air |= (Y > 0)[:, None]
    img = np.where((hole & ~air)[..., None], np.array([40, 120, 170]) * (1 - depth * 0.45), img)
    img = np.where((hole & air)[..., None], np.array([255, 226, 160]), img)
    side = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(side)
    yy = lambda y: (22 - y) / 227 * hgt
    for m in (0, 50, 100, 150, 200):
        d.line([(0, yy(-m)), (14, yy(-m))], fill="white", width=3)
        d.text((20, yy(-m)), f"{m} m", font=font(24), fill="white", stroke_width=3, stroke_fill="#0d2b45", anchor="lm")
    for h in [c.halls[i] for i in (0, 1, 5, 7, 8)]:
        i = int(np.argmin(np.hypot(px - h["at"][0], pz - h["at"][2])))
        d.text((i, yy(h["at"][1] + h["r"][1]) - 16), h["name"], font=font(27), fill="#ffe9b0", stroke_width=3, stroke_fill="#0d2b45", anchor="mb")
    d.text((w - 12, yy(-186) - 30), "Lens 4", font=font(27), fill="#fff0b8", stroke_width=3, stroke_fill="#0d2b45", anchor="rb")
    side.save(root / "docs" / "caves_side.png")
