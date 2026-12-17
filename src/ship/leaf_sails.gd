class_name LeafSails
extends RefCounted
## Oak, maple and fern sails. Each is drawn as a flat leaf, outline, midrib and veins, and then laid
## onto the same full curve as the round leaf: it hangs from the mast tip, keeps its wind, turns the
## same way and is held by the twig at the same height, where a gust doesn't move it.

const OAK := 1
const MAPLE := 2
const FERN := 5
const SHAPES := [OAK, MAPLE, FERN]
const TALL := AcornModel.SAIL_TALL
const BOOM := AcornModel.BOOM
## How wide the curve of the sail is under each leaf, so narrow leaves are still round.
const WIDTH := {OAK: 0.86, MAPLE: 1.0, FERN: 0.74}

## Maple lobes spread like a hand from where the stalk meets the blade:
## angle from straight down, length, and how far round each lobe reaches.
const MAPLE_HEART := Vector2(0, -0.30)
const MAPLE_LOBES := [[0.0, 1.46, 0.60], [0.98, 1.30, 0.60], [-0.98, 1.30, 0.60], [1.72, 0.66, 0.50], [-1.72, 0.66, 0.50]]
const OAK_TOP := -0.10
const OAK_LOBES := 4.5
const FERN_PAIRS := 12

static var _now := MAPLE


static func build(k: MeshKit, shape: int, tones: Array) -> void:
	_now = shape
	k.parts = true
	var boom := 0.2
	match shape:
		MAPLE:
			_maple(k, tones)
			boom = _maple_half((BOOM - 1.0) * TALL)
		OAK:
			_oak(k, tones)
			var s := _oak_s((BOOM - 1.0) * TALL)
			boom = minf(absf(_oak_edge(s, -1.0).x), _oak_edge(s, 1.0).x)
		FERN:
			_fern(k, tones)
			boom = 0.20
	# The stalk runs up the middle into the tie at the mast tip.
	var stalk: Color = tones[3].darkened(0.12)
	_vein(k, Vector2(0, _top()), Vector2(0, -0.05), 0.032, 0.028, stalk, 4)
	k.part = -1.0
	k.rod(lift(Vector2(0, -0.05)), Vector3(0, 0.07, -0.02), 0.030, 0.036, 6, stalk, false)
	for n in 2:
		k.rod(Vector3(0, -0.07 + n * 0.045, -0.03), Vector3(0, -0.03 + n * 0.045, -0.03), 0.060, 0.060, 7, AcornModel.CREAM.darkened(0.05 * n), false)
	_twig(k, boom)
	k.part = 0.0


static func _top() -> float:
	match _now:
		MAPLE:
			return MAPLE_HEART.y
		OAK:
			return OAK_TOP
	return -0.06


## Where a point of the flat leaf sits on the full sail. x is across, y runs down from the mast tip.
static func lift(p: Vector2, gust := false) -> Vector3:
	var t := clampf(1.0 + p.y / TALL, 0.0, 1.0)
	var reach := (0.30 + 0.95 * pow(maxf(sin(PI * pow(t, 0.8)), 0.0), 0.55)) * float(WIDTH.get(_now, 1.0))
	var u := minf(absf(p.x) / reach, 1.0)
	var full := pow(maxf(sin(PI * t), 0.0), 0.7)
	var round := 1.0 - u * u
	var forward := 0.40 * (1.0 - pow(t, 2.6)) + 0.52 * full * round + 0.20 * pow(1.0 - t, 7.0)
	if gust:
		var free := sin(PI * clampf((t - BOOM) / (1.0 - BOOM), 0.0, 1.0)) + 0.35 * clampf((BOOM - t) / BOOM, 0.0, 1.0)
		forward += 0.17 * free * round
	return Vector3(p.x, p.y + 0.06 * u * full, -forward)


## One flat triangle of leaf, on both faces. Lift moves veins a hair off the blade.
static func _tri(k: MeshKit, a: Vector2, b: Vector2, c: Vector2, raise: float, tone: Color) -> void:
	k.part = 1.4
	for face: float in [-1.0, 1.0]:
		var off := Vector3(0, 0, face * raise)
		var p: Array[Vector3] = [lift(a) + off, lift(b) + off, lift(c) + off]
		var q: Array[Vector3] = [lift(a, true) + off, lift(b, true) + off, lift(c, true) + off]
		var shade := tone if face > 0.0 else tone.darkened(0.12)
		if (p[2] - p[0]).cross(p[1] - p[0]).z * face < 0.0:
			k.tri_to(p[0], p[2], p[1], q[0], q[2], q[1], shade)
		else:
			k.tri_to(p[0], p[1], p[2], q[0], q[1], q[2], shade)


static func _quad(k: MeshKit, a: Vector2, b: Vector2, c: Vector2, d: Vector2, raise: float, tone: Color) -> void:
	_tri(k, a, b, c, raise, tone)
	_tri(k, a, c, d, raise, tone)


## A light vein lying on both faces, thinning towards its end.
static func _vein(k: MeshKit, from: Vector2, to: Vector2, w0: float, w1: float, tone: Color, steps := 5, bend := 0.0) -> void:
	var side := (to - from).orthogonal().normalized()
	var last := from
	for i in range(1, steps + 1):
		var f := float(i) / steps
		var next := from.lerp(to, f) + side * bend * sin(PI * f)
		var wa := lerpf(w0, w1, float(i - 1) / steps)
		var wb := lerpf(w0, w1, f)
		_quad(k, last - side * wa, next - side * wb, next + side * wb, last + side * wa, 0.012, tone)
		last = next


# Maple: five pointed lobes, widest across the middle

static func _maple_r(a: float) -> float:
	var r := lerpf(0.40, 0.09, smoothstep(1.95, 2.75, absf(a)))
	for lobe: Array in MAPLE_LOBES:
		var d := absf(a - float(lobe[0])) / float(lobe[2])
		if d < 1.0:
			var reach: float = float(lobe[1]) * pow(1.0 - d, 0.62)
			# A small point on each shoulder of a lobe.
			reach += float(lobe[1]) * 0.10 * maxf(0.0, 1.0 - absf(d - 0.56) / 0.12)
			r = maxf(r, reach)
	return r


static func _maple_at(a: float, f: float) -> Vector2:
	return MAPLE_HEART + Vector2(sin(a), -cos(a)) * _maple_r(a) * f


static func _maple_half(y: float) -> float:
	var x := 0.0
	while x < 1.2:
		var off := Vector2(x + 0.01, y) - MAPLE_HEART
		if off.length() > _maple_r(atan2(off.x, -off.y)):
			break
		x += 0.01
	return x


static func _maple(k: MeshKit, tones: Array) -> void:
	var angles: Array[float] = []
	for i in 92:
		angles.append(-PI + TAU * i / 92.0)
	# Every point and shoulder gets its own spoke, so none is cut off.
	for lobe: Array in MAPLE_LOBES:
		for d: float in [0.0, -0.56, 0.56]:
			angles.append(float(lobe[0]) + d * float(lobe[2]))
	angles.sort()
	var rings: Array[float] = [0.0, 0.2, 0.4, 0.58, 0.74, 0.86, 0.94, 1.0]
	for i in angles.size():
		var a := angles[i]
		var b := angles[(i + 1) % angles.size()] + (TAU if i == angles.size() - 1 else 0.0)
		for j in rings.size() - 1:
			var tone := _tone(tones, rings[j], j == rings.size() - 2)
			_quad(k, _maple_at(a, rings[j]), _maple_at(b, rings[j]), _maple_at(b, rings[j + 1]), _maple_at(a, rings[j + 1]), 0.0, tone)
	var vein: Color = tones[3]
	for lobe: Array in MAPLE_LOBES:
		var a := float(lobe[0])
		_vein(k, MAPLE_HEART, _maple_at(a, 0.93), 0.024, 0.006, vein, 6)
		for d: float in [-0.56, 0.56]:
			var tooth := a + d * float(lobe[2])
			_vein(k, _maple_at(a, 0.42), _maple_at(tooth, 0.86), 0.011, 0.004, vein, 3)


# Oak: a long leaf with round lobes down both sides

static func _oak_s(y: float) -> float:
	return clampf((OAK_TOP - y) / (OAK_TOP + TALL - 0.03), 0.0, 1.0)


static func _oak_edge(s: float, side: float) -> Vector2:
	var outline := 0.84 * pow(maxf(sin(PI * s), 0.0), 0.55)
	# Round lobes with narrow bays between them, the two sides a little out of step, as oak leaves are.
	var bay := fposmod(s * OAK_LOBES + (0.0 if side > 0.0 else 0.32), 1.0) * 2.0 - 1.0
	var lobe := sqrt(maxf(1.0 - bay * bay, 0.0))
	var half := outline * (0.58 + 0.42 * lobe) + 0.008
	return Vector2(side * half, lerpf(OAK_TOP, -TALL + 0.03, s))


static func _oak_at(s: float, across: float) -> Vector2:
	var edge := _oak_edge(s, 1.0 if across > 0.0 else -1.0)
	var middle := lerpf(OAK_TOP, -TALL + 0.03, s)
	return Vector2(edge.x * absf(across), middle + (edge.y - middle) * across * across)


static func _oak(k: MeshKit, tones: Array) -> void:
	var rows := 46
	var cols: Array[float] = [-1.0, -0.92, -0.72, -0.48, -0.24, 0.0, 0.24, 0.48, 0.72, 0.92, 1.0]
	for i in rows:
		var s0 := float(i) / rows
		var s1 := float(i + 1) / rows
		for j in cols.size() - 1:
			var out := maxf(absf(cols[j]), absf(cols[j + 1]))
			var tone := _tone(tones, out, out > 0.99)
			_quad(k, _oak_at(s0, cols[j]), _oak_at(s0, cols[j + 1]), _oak_at(s1, cols[j + 1]), _oak_at(s1, cols[j]), 0.0, tone)
	var vein: Color = tones[3]
	_vein(k, Vector2(0, OAK_TOP), Vector2(0, -TALL + 0.12), 0.026, 0.008, vein, 8)
	# A vein out to every lobe, leaning towards the tip.
	for side: float in [-1.0, 1.0]:
		for n in 6:
			var s := (n + 0.5 - (0.0 if side > 0.0 else 0.32)) / OAK_LOBES
			if s < 0.08 or s > 0.93:
				continue
			var edge := _oak_edge(s, side)
			_vein(k, Vector2(0, lerpf(OAK_TOP, -TALL, maxf(s - 0.07, 0.0))), Vector2(edge.x * 0.86, edge.y + 0.01), 0.013, 0.004, vein, 4)


# Fern: one long frond, small round leaflets on both sides of its stem

static func _fern(k: MeshKit, tones: Array) -> void:
	var top := -0.10
	var tip := -TALL + 0.03
	for side: float in [-1.0, 1.0]:
		for i in FERN_PAIRS:
			var s := (i + (0.3 if side < 0.0 else 0.8)) / FERN_PAIRS
			var length := 0.68 * pow(1.0 - s, 0.8) * (0.78 + 0.22 * minf(s * 4.0, 1.0)) + 0.04
			var out := Vector2(side * cos(0.30), -sin(0.30))
			_leaflet(k, Vector2(side * 0.01, lerpf(top, tip + 0.12, s)), out, length, 0.06 + 0.21 * length, tones)
	_leaflet(k, Vector2(0, tip + 0.13), Vector2.DOWN, 0.12, 0.075, tones)
	_vein(k, Vector2(0, top + 0.04), Vector2(0, tip + 0.06), 0.022, 0.008, tones[2].darkened(0.2), 10)


static func _leaflet(k: MeshKit, base: Vector2, out: Vector2, length: float, wide: float, tones: Array) -> void:
	var across := out.orthogonal()
	var spot := func(u: float, a: float) -> Vector2:
		var half := wide * 0.5 * pow(maxf(sin(PI * (0.14 + 0.86 * u)), 0.0), 0.55)
		# Leaflets curl gently towards the tip of the frond.
		return base + out * (u * length) + across * (a * half) + Vector2(0, -0.10 * length * u * u)
	var cols: Array[float] = [-1.0, -0.8, 0.0, 0.8, 1.0]
	for i in 5:
		var u0 := i / 5.0
		var u1 := (i + 1) / 5.0
		for j in cols.size() - 1:
			var edge := absf(cols[j]) > 0.99 or absf(cols[j + 1]) > 0.99
			_quad(k, spot.call(u0, cols[j]), spot.call(u0, cols[j + 1]), spot.call(u1, cols[j + 1]), spot.call(u1, cols[j]), 0.0, _tone(tones, u0 * 0.8, edge))
	_vein(k, base, base + out * length * 0.82 + Vector2(0, -0.07 * length), 0.007, 0.003, tones[3], 3)


static func _tone(tones: Array, out: float, rim: bool) -> Color:
	if rim:
		return tones[2]
	return (tones[0] as Color).lerp(tones[1], smoothstep(0.1, 0.8, out))


## The twig that keeps it open, across the leaf where a gust doesn't reach, with a rope and bead at each end.
static func _twig(k: MeshKit, half: float) -> void:
	var y := (BOOM - 1.0) * TALL
	var twig := AcornModel.TWIG
	var last := lift(Vector2(-half, y)) + Vector3(-0.13, 0.05, 0.03)
	for i in 9:
		var next := lift(Vector2(-half + 2.0 * half * i / 8.0, y)) + Vector3(0, 0, 0.045)
		k.rod(last, next, 0.036, 0.036, 6, twig.lightened(0.05 * (i % 3)), false)
		last = next
	k.rod(last, lift(Vector2(half, y)) + Vector3(0.13, 0.05, 0.03), 0.036, 0.026, 6, twig, true)
	for side: float in [-1.0, 1.0]:
		var end := lift(Vector2(side * half, y)) + Vector3(side * 0.06, 0.01, 0.04)
		for n in 2:
			k.rod(end + Vector3(side * 0.03 * n, -0.045, 0), end + Vector3(side * 0.03 * n, 0.045, 0), 0.046, 0.046, 7, AcornModel.CREAM.darkened(0.14 + 0.06 * n), false)
		k.rod(end, end - Vector3(0, 0.20, 0), 0.011, 0.011, 4, AcornModel.CREAM, false)
		k.blob(end - Vector3(0, 0.23, 0), Vector3.ONE * 0.045, AcornModel.DOTS, 5, 8)
