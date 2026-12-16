"""The cave network: where it runs, and turning it into rock you can stand on.

Caves are described as halls (big rooms with a floor and their own water line),
bells (small domes of trapped air) and tunnels between them. Everything is
merged into one field, v(p): negative in open space, positive in rock."""
import numpy as np

VOX = 1.25
CHUNK = 16                                  # voxels along one saved block (20 m)
LOW = np.array([-340.0, -215.0, -420.0])    # corner of the voxel world
SIZE = np.array([528, 192, 400])            # voxels: x, y, z


def field3(shape, origin, scale, seed):
    """Smooth 3D noise, about -1..1, fixed in world space."""
    rng = np.random.default_rng(seed)
    n = 48
    g = rng.uniform(-1, 1, (n, n, n))
    ax = [((origin[k] + np.arange(shape[k]) * VOX) / scale) for k in range(3)]
    ix = [np.floor(a).astype(int) for a in ax]
    fr = [a - i for a, i in zip(ax, ix)]
    fr = [f * f * (3 - 2 * f) for f in fr]
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = np.multiply.outer(np.multiply.outer(fr[0] if dx else 1 - fr[0], fr[1] if dy else 1 - fr[1]), fr[2] if dz else 1 - fr[2])
                out = out + g[np.ix_((ix[0] + dx) % n, (ix[1] + dy) % n, (ix[2] + dz) % n)] * w
    return out


class Caves:
    def __init__(self, height):
        self.height = height                # exact ground height function (arrays ok)
        self.v = np.full(SIZE, 9.0, np.float32)
        self.halls, self.bells, self.runs, self.mouths = [], [], [], []

    def _box(self, lo, hi):
        a = np.clip(np.floor((np.array(lo) - LOW) / VOX).astype(int), 0, SIZE - 1)
        b = np.clip(np.ceil((np.array(hi) - LOW) / VOX).astype(int) + 1, 1, SIZE)
        o = LOW + a * VOX
        g = np.meshgrid(*[o[k] + np.arange(b[k] - a[k]) * VOX for k in range(3)], indexing="ij", sparse=True)
        return tuple(slice(a[k], b[k]) for k in range(3)), g, o, tuple(b - a)

    def _add(self, box, d):
        self.v[box] = np.minimum(self.v[box], d)

    def hall(self, name, x, y, z, rx, ry, rz, floor, water=None, land=False):
        """floor is the height you stand at. water is the line its air stops at."""
        box, (X, Y, Z), o, sh = self._box((x - rx - 5, y - ry - 5, z - rz - 5), (x + rx + 5, y + ry + 5, z + rz + 5))
        q = np.sqrt(((X - x) / rx) ** 2 + ((Y - y) / ry) ** 2 + ((Z - z) / rz) ** 2)
        d = (q - 1) * min(rx, ry, rz)
        d = d + field3(sh, o, 8.0, 5) * 1.1 + field3(sh, o, 3.6, 6) * 0.35
        d = np.maximum(d, floor - Y + field3(sh, o, 6.0, 7) * 0.16)
        self._add(box, d)
        self.halls.append(dict(name=name, at=[x, y, z], r=[rx, ry, rz], floor=floor, water=water, land=land))
        return self

    def bell(self, x, y, z, r, water):
        """A dome of air over a tunnel, open to the water below."""
        box, (X, Y, Z), o, sh = self._box((x - r - 4, y - r - 4, z - r - 4), (x + r + 4, y + r + 4, z + r + 4))
        d = np.sqrt((X - x) ** 2 + ((Y - y) * 1.1) ** 2 + (Z - z) ** 2) - r + field3(sh, o, 5.0, 8) * 0.6
        self._add(box, d)
        self.bells.append(dict(at=[x, y, z], r=r, water=water, **{"pass": (x, water - 4.2, z)}))

    def tunnel(self, points, r=2.7, flat=False, out=False, hidden=False):
        """Runs through points. `flat` gives it a floor to walk on. `out` carries it
        on in the same direction until it breaks through into open water."""
        # Level off under every bell, or the roof of a sloping tunnel would rise
        # past the water line on one side.
        tops = {tuple(np.round(b["pass"], 2)) for b in self.bells}
        full = []
        for i, q in enumerate(points):
            q = np.array(q, float)
            if tuple(np.round(q, 2)) in tops:
                for other, where in ((i - 1, "before"), (i + 1, "after")):
                    if not 0 <= other < len(points):
                        continue
                    way = np.array(points[other], float) - q
                    way[1] = 0
                    far = np.linalg.norm(way)
                    side = q + way / far * min(8.5, far * 0.5) - [0, 0.7, 0]
                    if where == "before":
                        full += [side, q]
                    else:
                        full.append(side)
            else:
                full.append(q)
        p = np.array(full)
        if out:
            step = p[-1] - p[-2]
            step[1] = 0
            step *= 2 / np.linalg.norm(step)
            at = p[-1].copy()
            for n in range(40):
                if at[1] > float(self.height(at[:1], at[2:])[0]) + 2.2:
                    break
                # No cliff to come out of? Then slope up to a pit in the sea floor.
                at = at + step + [0, 1.5 if n > 6 else 0, 0]
            else:
                raise SystemExit(f"a tunnel never gets out near {p[-1]}")
            p[-1] = at
            self.mouths.append(at)
        if not hidden:
            self.runs.append(p)
        for a, b in zip(p[:-1], p[1:]):
            lo, hi = np.minimum(a, b) - r - 4, np.maximum(a, b) + r + 4
            box, (X, Y, Z), o, sh = self._box(lo, hi)
            ab = b - a
            t = np.clip(((X - a[0]) * ab[0] + (Y - a[1]) * ab[1] + (Z - a[2]) * ab[2]) / (ab @ ab), 0, 1)
            cx, cy, cz = a[0] + t * ab[0], a[1] + t * ab[1], a[2] + t * ab[2]
            d = np.sqrt((X - cx) ** 2 + (Y - cy) ** 2 + (Z - cz) ** 2) - r + field3(sh, o, 6.5, 9) * 0.75
            if flat:
                d = np.maximum(d, (cy - r * 0.62) - Y)
            self._add(box, d)

    # ------------------------------------------------------------ queries

    def at(self, p):
        """v at points, nearest voxel."""
        i = np.round((np.atleast_2d(p) - LOW) / VOX).astype(int)
        ok = np.all((i >= 0) & (i < SIZE), axis=1)
        out = np.full(len(i), 9.0)
        j = i[ok]
        out[ok] = self.v[j[:, 0], j[:, 1], j[:, 2]]
        return out

    def open_at_surface(self, X, Z):
        """Which ground points have a cave breaking through them."""
        H = self.height(X, Z)
        return (self.at(np.stack([X.ravel(), H.ravel(), Z.ravel()], 1)) < -0.15).reshape(X.shape), H

    def leaks(self):
        """Every bit of open space you can float to from a room's air has to be
        inside that room. Otherwise there'd be a tunnel that looks dry and isn't."""
        ys = LOW[1] + np.arange(SIZE[1]) * VOX
        out = []
        for r in self.halls + self.bells:
            if r.get("land"):
                continue
            at, size = np.array(r["at"]), np.broadcast_to(np.array(r["r"], float), 3)
            start = tuple(np.round((at + [0, 0.5, 0] - LOW) / VOX).astype(int))
            seen, todo, far = {start}, [start], None
            while todo:
                q = todo.pop()
                p = LOW + np.array(q) * VOX
                d = (p - at) / (size + [2.5, 4, 2.5] if "name" in r else size + 1)
                if np.hypot(d[0], d[2]) >= 1 or abs(d[1]) >= 1:
                    far = p
                    break
                for k in range(3):
                    for s in (1, -1):
                        n = list(q); n[k] += s; n = tuple(n)
                        if n not in seen and self.v[n] < -0.1 and ys[n[1]] > r["water"] + 0.15:
                            seen.add(n)
                            todo.append(n)
            if far is not None:
                out.append(f"{r.get('name', 'bell at')} {np.round(at).tolist()} leaks at {np.round(far, 1).tolist()}")
        return out

    def reachable(self):
        """Flood from every mouth: which halls and bells can you swim or walk to?"""
        H = self.height(*np.meshgrid(*[LOW[k] + np.arange(SIZE[k]) * VOX for k in (0, 2)], indexing="ij"))
        ys = LOW[1] + np.arange(SIZE[1]) * VOX
        free = (self.v < -0.5) | ((ys[None, :, None] > H[:, None, :] + 0.5) & (self.v < 4))
        todo = [tuple(np.round((m - LOW) / VOX).astype(int)) for m in self.mouths]
        seen = set(todo)
        while todo:
            x, y, z = todo.pop()
            for q in ((x + 1, y, z), (x - 1, y, z), (x, y + 1, z), (x, y - 1, z), (x, y, z + 1), (x, y, z - 1)):
                if q not in seen and all(0 <= q[k] < SIZE[k] for k in range(3)) and free[q]:
                    seen.add(q)
                    todo.append(q)
        out = []
        for r in self.halls + self.bells:
            c = np.round((np.array(r["at"]) - LOW) / VOX).astype(int)
            out.append((r.get("name", "bell"), tuple(c) in seen))
        return out

    # ------------------------------------------------------------ rock

    def mesh(self, cut_cells, cell, half):
        """Surface nets over solid = ground and not cave. Returns blocks of verts
        and triangles: every cave wall, plus the ground right around the mouths."""
        xs, ys, zs = [LOW[k] + np.arange(SIZE[k]) * VOX for k in range(3)]
        H = self.height(*np.meshgrid(xs, zs, indexing="ij"))
        t = ys[None, :, None] - H[:, None, :]
        f = np.maximum(t, -self.v).astype(np.float32)          # under 0 is rock
        near = self.v < 3.0
        s = f < 0
        corner = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
        cut = lambda a, c: a[c[0]:SIZE[0] - 1 + c[0], c[1]:SIZE[1] - 1 + c[1], c[2]:SIZE[2] - 1 + c[2]]
        total = sum(cut(s, c).astype(np.int8) for c in corner)
        touched = np.zeros_like(total, bool)
        for c in corner:
            touched |= cut(near, c)
        cells = np.argwhere((total > 0) & (total < 8) & touched)
        # One vertex per cell, in the middle of where its edges cross the surface.
        pos, cnt = np.zeros((len(cells), 3)), np.zeros(len(cells))
        for a in corner:
            for ax in range(3):
                if a[ax]:
                    continue
                b = list(a); b[ax] = 1
                ia, ib = cells + a, cells + b
                fa, fb = f[ia[:, 0], ia[:, 1], ia[:, 2]], f[ib[:, 0], ib[:, 1], ib[:, 2]]
                x = (fa < 0) != (fb < 0)
                u = np.where(x, fa / np.where(x, fa - fb, 1), 0)
                q = ia + 0.0
                q[:, ax] += u
                pos[x] += q[x]; cnt[x] += 1
        verts = LOW + pos / cnt[:, None] * VOX
        index = np.full(SIZE, -1, np.int32)
        index[cells[:, 0], cells[:, 1], cells[:, 2]] = np.arange(len(cells))
        quads = []
        for ax in range(3):
            o1, o2 = [(1, 2), (2, 0), (0, 1)][ax]
            a = np.argwhere(np.diff(s.astype(np.int8), axis=ax) != 0)
            a = a[(a[:, o1] > 0) & (a[:, o2] > 0)]
            up = s[a[:, 0], a[:, 1], a[:, 2]]
            def idx(d1, d2):
                c = a.copy(); c[:, o1] -= d1; c[:, o2] -= d2
                return index[c[:, 0], c[:, 1], c[:, 2]]
            q = np.stack([idx(0, 0), idx(1, 0), idx(1, 1), idx(0, 1)], 1)
            ok = (q >= 0).all(1)
            q, up = q[ok], up[ok]
            q[up] = q[up][:, ::-1]
            quads.append(q)
        q = np.concatenate(quads)
        mid = verts[q].mean(1)
        depth = mid[:, 1] - self.height(mid[:, 0], mid[:, 2])
        ground = depth > -0.22                                  # part of the outside ground
        i = np.clip(((mid[:, 0] + half) / cell), 1, cut_cells.shape[0] - 2).astype(int)
        j = np.clip(((mid[:, 2] + half) / cell), 1, cut_cells.shape[0] - 2).astype(int)
        wide = cut_cells.copy()
        for dj in (-1, 0, 1):
            for di in (-1, 0, 1):
                wide |= np.roll(np.roll(cut_cells, dj, 0), di, 1)
        q = q[~ground | wide[j, i]]
        # Tuck the ground ring just under the real ground so the two don't flicker.
        outside = np.abs(verts[:, 1] - self.height(verts[:, 0], verts[:, 2])) < 0.22
        vi = np.clip((verts[:, 0] + half) / cell, 0, cut_cells.shape[0] - 1).astype(int)
        vj = np.clip((verts[:, 2] + half) / cell, 0, cut_cells.shape[0] - 1).astype(int)
        verts[outside & ~cut_cells[vj, vi], 1] -= 0.05
        tri = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        mid = verts[tri].mean(1)
        block = np.floor((mid - LOW) / (VOX * CHUNK)).astype(int)
        order = np.lexsort(block.T)
        tri, block = tri[order], block[order]
        edges = np.flatnonzero(np.any(np.diff(block, axis=0) != 0, axis=1)) + 1
        out = []
        for part in np.split(tri, edges):
            used, flat = np.unique(part, return_inverse=True)
            out.append((verts[used].astype("<f4"), flat.reshape(-1).astype("<i4")))
        return out

    def blocks(self):
        """The field itself, only where there is something to know."""
        n = (SIZE // CHUNK)
        out = []
        q = np.clip(np.round(self.v * 25), -127, 127).astype(np.int8)
        for i in range(n[0]):
            for j in range(n[1]):
                for k in range(n[2]):
                    b = q[i * CHUNK:(i + 1) * CHUNK, j * CHUNK:(j + 1) * CHUNK, k * CHUNK:(k + 1) * CHUNK]
                    if b.min() < 40:
                        out.append(((i, j, k), b.tobytes()))
        return out
