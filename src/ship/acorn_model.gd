class_name AcornModel
extends RefCounted
## A little boat like an acorn on its side: the nut points ahead, the cap is the stern
## and its stem steers. The sail is a round leaf in front of two bent twigs. Zero is the waterline.

const LONG := 1.72
const WIDE := 0.98
const FLOOR := 0.11
const BENCH := 0.42
const ALONG := 22
const AROUND := 7
const CAP_AT := 0.50
const LAMP := Vector3(0, 1.17, -1.93)
const SAIL_AT := Vector3(0, 3.40, -0.80)      # the mast tip: the leaf hangs and turns from there
const SAIL_TALL := 1.78
const BOOM := 0.20                # how far up the leaf its twig runs
const CUP := 1.12                 # how far the leaf bends round the wind, in radians from the middle

const NUT := Color("b86d35")
const HONEY := Color("e2a860")
const CREAM := Color("f6e6c4")
const CAP := Color("6f4a30")
const TWIG := Color("6a4a35")
const BRASS := Color("edbb75")
const LEAF := Color("9cc25e")
const HEART := Color("b9d873")     # the middle of the leaf, where the light comes through
const RIM := Color("7fae4e")
const VEIN := Color("dcecaa")
const DOTS := Color("d9705f")
## Leaf colours for the sail: the middle, the leaf, its rim and veins. The first is the spring green it is built with.
const TINTS := [
	[HEART, LEAF, RIM, VEIN],
	[Color("8fc15a"), Color("5f9a44"), Color("4a7f39"), Color("c4dc8e")],
	[Color("f3a868"), Color("d9643f"), Color("b5452f"), Color("f8cf94")],
	[Color("f8dc7a"), Color("ecb44a"), Color("cf8f33"), Color("fff0b8")],
	[Color("f1f3ea"), Color("d3dccf"), Color("a9b8ad"), Color("ffffff")],
]

# The choices a mesh is being built with. Only set while building, by the functions below.
static var _shape := 0
static var _tint := 0
static var _cushion := Color(0, 0, 0, 0)
static var _lantern := 0


static func dress(parent: Node3D) -> Dictionary:
	var fixed := WalnutModel.mesh(parent, WalnutModel._make("acorn_fittings", _fittings))
	var shell := WalnutModel.mesh(parent, WalnutModel._make("acorn_shell", _shell))
	var band := WalnutModel.mesh(parent, WalnutModel._make("acorn_band", _band))
	var rim: Array[Vector3] = []
	for i in ALONG + 1:
		var u := -1.0 + 2.0 * i / ALONG
		rim.append(_inside(u, _edge(u), 1.0))
	Scenery.keep_dry(parent, rim)
	var scratches := WalnutModel.mesh(parent, WalnutModel._make("acorn_scuffs", _scuffs))
	scratches.visible = false
	var sail := WalnutModel.mesh(parent, WalnutModel._make("acorn_sail", _sail), Scenery.moving(Scenery.Motion.CLOTH))
	sail.position = SAIL_AT
	sail.extra_cull_margin = 0.6
	var flag := WalnutModel.mesh(parent, WalnutModel._make("acorn_flag", _flag), Scenery.moving(Scenery.Motion.CLOTH))
	flag.position = Vector3(0, 3.50, -0.80)
	flag.extra_cull_margin = 0.5
	var flame := WalnutModel.mesh(parent, WalnutModel._make("acorn_wick", func(k: MeshKit) -> void:
		k.blob(LAMP, Vector3(0.085, 0.10, 0.085), MeshKit.glow(WalnutModel.GOLD), 4, 8)))
	flame.visible = false
	var label := Label3D.new()
	label.position = Vector3(0, 0.36, 1.875)
	label.font_size = 44
	label.pixel_size = 0.0036
	label.outline_size = 4
	label.modulate = CREAM
	parent.add_child(label)
	return {"fixed": fixed, "shell": shell, "paint": [band, sail], "glass": null, "fins": [], "wick": flame,
		"label": label, "scuffs": scratches, "sail": sail, "flag": flag}


## A sail of another leaf or colour. Leaf 0 in tint 0 is the one dress() hangs up.
static func sail_mesh(shape: int, tint: int) -> ArrayMesh:
	_shape = clampi(shape, 0, 5)
	_tint = clampi(tint, 0, TINTS.size() - 1)
	var made := WalnutModel._make("acorn_sail" if _shape == 0 and _tint == 0 else "acorn_sail:%d:%d" % [_shape, _tint], _sail)
	_shape = 0
	_tint = 0
	return made


## The fittings with other cushions or another lantern. A cushion colour with no alpha keeps the old ones.
static func fittings_mesh(cushion: Color, lantern: int) -> ArrayMesh:
	_cushion = cushion
	_lantern = lantern
	var made := WalnutModel._make("acorn_fittings" if cushion.a == 0.0 and lantern == 0 else "acorn_fittings:%s:%d" % [cushion.to_html(false) if cushion.a > 0.0 else "-", lantern], _fittings)
	_cushion = Color(0, 0, 0, 0)
	_lantern = 0
	return made


## Along the boat from -1 at the point to 1 at the cap.
static func _half_width(u: float) -> float:
	return WIDE * pow(maxf(0.0, 1.0 - pow(absf(u), 2.1 if u < 0.0 else 3.4)), 0.60 if u < 0.0 else 0.50)


static func _edge(u: float) -> float:
	return 0.50 + (0.42 * pow(-u, 2.4) if u < 0.0 else 0.16 * pow(u, 2.2))


## Where you can stand, from bow to stern.
const DECK := Vector2(-1.30, 1.24)
const BENCH_AT: Array[float] = [0.98, 0.06, -1.02]


static func deck_height(at: Vector3) -> float:
	for z in BENCH_AT:
		if absf(at.z - z) < 0.23:
			return BENCH
	# The basket under the middle bench.
	if Vector2(at.x / 0.36, (at.z - 0.46) / 0.26).length_squared() < 1.0:
		return 0.29
	return FLOOR


static func deck_half(z: float, high: float) -> float:
	var u := clampf(z / LONG, -0.98, 0.98)
	return _inside(u, minf(maxf(high, FLOOR), _edge(u)), 1.0).x


static func edge_height(z: float) -> float:
	return _edge(clampf(z / LONG, -1.0, 1.0))


static func _keel(u: float) -> float:
	return -0.40 + (0.74 * pow(-u, 3.0) if u < 0.0 else 0.50 * pow(u, 3.6))


## v runs from the edge down to the keel.
static func _hull(u: float, v: float, side: float, out := 0.0) -> Vector3:
	var t := v * PI * 0.5
	var wide := _half_width(u) * pow(maxf(cos(t), 0.0), 0.62)
	var high := lerpf(_edge(u), _keel(u), pow(sin(t), 1.12))
	var at := Vector3(side * wide, high, u * LONG)
	if out != 0.0:
		var from := Vector3(0, lerpf(_edge(u), _keel(u), 0.35), u * LONG * 0.86)
		at += (at - from).normalized() * out
	return at


static func _shell(k: MeshKit) -> void:
	for side: float in [-1.0, 1.0]:
		for i in ALONG:
			var a := -1.0 + 2.0 * i / ALONG
			var b := -1.0 + 2.0 * (i + 1) / ALONG
			var mid := Vector3(0, 0.15, (a + b) * 0.5 * LONG * 0.8)
			for j in AROUND:
				var top := float(j) / AROUND
				var low := float(j + 1) / AROUND
				var tone := NUT.lerp(HONEY, 0.30 - 0.065 * j + 0.06 * sin(i * 2.3 + j * 1.7))
				# Every plank sticks out a little over the one below it.
				var lap := 0.028
				k.quad_out(_hull(a, top, side), _hull(b, top, side), _hull(b, low, side, lap), _hull(a, low, side, lap), tone, mid)
				k.quad_out(_hull(a, low, side, lap), _hull(b, low, side, lap), _hull(b, low, side), _hull(a, low, side), tone.darkened(0.33), mid + Vector3.UP * 3.0)


## The stripe under the edge takes the paint, like the sail.
static func _band(k: MeshKit) -> void:
	for side: float in [-1.0, 1.0]:
		for i in ALONG:
			var a := -1.0 + 2.0 * i / ALONG
			var b := -1.0 + 2.0 * (i + 1) / ALONG
			if a > CAP_AT - 0.04:
				continue
			var mid := Vector3(0, 0.15, (a + b) * 0.5 * LONG * 0.8)
			k.quad_out(_hull(a, 0.03, side, 0.030), _hull(b, 0.03, side, 0.030), _hull(b, 0.17, side, 0.040), _hull(a, 0.17, side, 0.040), CREAM if i % 2 else CREAM.darkened(0.04), mid)
			k.quad_out(_hull(a, 0.17, side, 0.040), _hull(b, 0.17, side, 0.040), _hull(b, 0.17, side), _hull(a, 0.17, side), CREAM.darkened(0.28), mid + Vector3.UP * 3.0)


static func _inside(u: float, high: float, side: float) -> Vector3:
	# How wide the hull is at a height, a board's thickness further in.
	var t := clampf((_edge(u) - high) / maxf(_edge(u) - _keel(u), 0.01), 0.0, 1.0)
	var wide := _half_width(u) * pow(maxf(cos(asin(pow(t, 1.0 / 1.12))), 0.0), 0.62)
	return Vector3(side * maxf(0.0, wide - 0.07), high, u * LONG * 0.955)


static func _fittings(k: MeshKit) -> void:
	_inner_hull(k)
	_benches(k)
	_cap(k)
	_twigs(k)
	_bow(k)


static func _inner_hull(k: MeshKit) -> void:
	for side: float in [-1.0, 1.0]:
		for i in ALONG:
			var a := -1.0 + 2.0 * i / ALONG
			var b := -1.0 + 2.0 * (i + 1) / ALONG
			for j in 3:
				var top := j / 3.0
				var low := (j + 1) / 3.0
				var p := _inside(a, lerpf(_edge(a), FLOOR, top), side)
				var q := _inside(b, lerpf(_edge(b), FLOOR, top), side)
				var r := _inside(b, lerpf(_edge(b), FLOOR, low), side)
				var s := _inside(a, lerpf(_edge(a), FLOOR, low), side)
				var mid := (p + r) * 0.5
				k.quad_out(p, q, r, s, HONEY.darkened(0.17 + 0.05 * j), mid + Vector3(side * 4.0, 0, 0))
			# A round rail like rope along the edge.
			var from := _hull(a, 0.0, side).lerp(_inside(a, _edge(a), side), 0.5)
			var to := _hull(b, 0.0, side).lerp(_inside(b, _edge(b), side), 0.5)
			k.rod(from, to, 0.062, 0.062, 7, HONEY.lightened(0.16) if i % 2 else HONEY.lightened(0.06), false)
	# Floorboards follow the round of the hull.
	for x in 6:
		var left := -0.78 + x * 0.26
		for i in 16:
			var z0 := -1.50 + i * 0.1875
			var z1 := z0 + 0.1875
			var w0 := _inside(z0 / LONG, FLOOR, 1.0).x
			var w1 := _inside(z1 / LONG, FLOOR, 1.0).x
			var p := Vector3(clampf(left, -w0, w0), FLOOR, z0)
			var q := Vector3(clampf(left + 0.245, -w0, w0), FLOOR, z0)
			var r := Vector3(clampf(left + 0.245, -w1, w1), FLOOR, z1)
			var s := Vector3(clampf(left, -w1, w1), FLOOR, z1)
			k.quad_out(p, q, r, s, HONEY.darkened(0.24 + 0.05 * (x % 2)), Vector3(0, -5, 0))
	for i in 16:
		var z0 := -1.50 + i * 0.1875
		var z1 := z0 + 0.1875
		var w0 := _inside(z0 / LONG, FLOOR, 1.0).x
		var w1 := _inside(z1 / LONG, FLOOR, 1.0).x
		k.quad_out(Vector3(-w0, FLOOR - 0.012, z0), Vector3(w0, FLOOR - 0.012, z0), Vector3(w1, FLOOR - 0.012, z1), Vector3(-w1, FLOOR - 0.012, z1), NUT.darkened(0.45), Vector3(0, -5, 0))


static func _bench(k: MeshKit, z: float, colour: Color, cushions: Array) -> void:
	var half := _inside(z / LONG, BENCH - 0.05, 1.0).x + 0.03
	for i in 3:
		k.box(Vector3(0, BENCH - 0.045, z - 0.13 + i * 0.13), Vector3(half * 2.0, 0.06, 0.12), HONEY.lightened(0.05 * (i % 2)))
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(s * half * 0.62, FLOOR, z), Vector3(s * half * 0.62, BENCH - 0.06, z), 0.05, 0.065, 7, NUT.darkened(0.1))
	for x: float in cushions:
		k.blob(Vector3(x, BENCH - 0.005, z), Vector3(0.27, 0.055, 0.21), colour, 5, 11)
		k.blob(Vector3(x, BENCH + 0.045, z), Vector3(0.03, 0.013, 0.03), CREAM, 3, 6)


static func _benches(k: MeshKit) -> void:
	var own := _cushion.a > 0.0
	_bench(k, 0.98, _cushion if own else DOTS, [0.0])
	_bench(k, 0.06, _cushion.lightened(0.07) if own else Color("5f9d92"), [-0.40, 0.40])
	_bench(k, -1.02, _cushion.darkened(0.06) if own else Color("e7b95c"), [0.0])
	# The basket under the middle bench.
	k.blob(Vector3(0, FLOOR + 0.13, 0.46), Vector3(0.30, 0.16, 0.20), Color("ba8553"), 5, 12)
	for i in 3:
		k.box(Vector3(0, FLOOR + 0.10 + i * 0.05, 0.648 - 0.012 * i), Vector3(0.32, 0.022, 0.03), BRASS.darkened(0.06))
	k.box(Vector3(0, FLOOR + 0.23, 0.55), Vector3(0.07, 0.06, 0.20), TWIG)
	# A rope fender hangs on each side, three on the cap side of the twigs.
	for s: float in [-1.0, 1.0]:
		for u: float in [-0.12, 0.30]:
			var top := _hull(u, 0.0, s, 0.02)
			var low := _hull(u, 0.30, s, 0.105)
			k.rod(top + Vector3.UP * 0.05, low + Vector3.UP * 0.11, 0.013, 0.013, 4, CREAM, false)
			k.blob(low, Vector3(0.075, 0.125, 0.075), CREAM, 5, 8)
			k.blob(low - Vector3.UP * 0.01, Vector3(0.079, 0.035, 0.079), DOTS, 3, 8)


## The stern: scales like on an acorn's cap, and the stem to steer with.
static func _cap(k: MeshKit) -> void:
	var rows := 5
	for row in rows:
		var u := CAP_AT + 0.02 + row * 0.094
		var count := 9
		for side: float in [-1.0, 1.0]:
			for j in count:
				var v := (j + (0.5 if row % 2 else 0.0)) / count
				if v > 0.94:
					continue
				var at := _hull(minf(u, 0.965), v, side, 0.015)
				var out := (at - Vector3(0, 0.10, u * LONG * 0.72)).normalized()
				var tone := CAP.lightened(0.10 + 0.07 * ((row + j) % 3))
				var turn := Basis.looking_at(out, Vector3.UP if absf(out.y) < 0.95 else Vector3.BACK)
				_scale(k, at, turn, 0.128 - 0.006 * row, tone)
	# The rim of the cap, and a rounded back rest.
	for side: float in [-1.0, 1.0]:
		for j in 9:
			k.rod(_hull(CAP_AT - 0.035, j / 9.0, side, 0.045), _hull(CAP_AT - 0.035, (j + 1) / 9.0, side, 0.045), 0.062, 0.062, 6, CAP.lightened(0.20 if j % 2 else 0.14), false)
	k.blob(Vector3(0, 0.60, 1.43), Vector3(0.54, 0.20, 0.13), CAP.lightened(0.17), 6, 13)
	k.blob(Vector3(0, 0.62, 1.345), Vector3(0.36, 0.13, 0.075), _cushion if _cushion.a > 0.0 else DOTS, 5, 11)
	# A board for the name.
	k.blob(Vector3(0, 0.36, 1.795), Vector3(0.47, 0.135, 0.062), TWIG, 5, 14)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(0.41 * s, 0.36, 1.83), Vector3(0.028, 0.028, 0.028), BRASS, 3, 6)
	# The stem: over the cap, down behind as the rudder.
	var stem := [Vector3(0.0, 0.84, 1.26), Vector3(0.0, 0.90, 1.46), Vector3(0.0, 0.94, 1.66), Vector3(0.0, 1.04, 1.82), Vector3(0.0, 1.19, 1.86), Vector3(0.0, 1.28, 1.78)]
	for i in stem.size() - 1:
		k.rod(stem[i], stem[i + 1], 0.048 + 0.007 * i, 0.055 + 0.007 * i, 7, TWIG.lightened(0.07 * (i % 2)), false)
		k.blob(stem[i], Vector3.ONE * (0.051 + 0.007 * i), TWIG.lightened(0.05), 4, 7)
	k.blob(stem[0], Vector3(0.065, 0.060, 0.085), HONEY, 5, 8)
	k.blob(stem[5], Vector3(0.098, 0.085, 0.098), TWIG.lightened(0.16), 5, 8)
	# The rudder hangs under the name.
	k.rod(Vector3(0, 0.20, 1.80), Vector3(0, -0.30, 1.74), 0.042, 0.042, 7, TWIG)
	k.blob(Vector3(0, -0.12, 1.90), Vector3(0.045, 0.27, 0.19), NUT.darkened(0.12), 5, 9)


static func _scale(k: MeshKit, at: Vector3, turn: Basis, size: float, tone: Color) -> void:
	# A rounded shingle: thick in the middle, thin at the rim.
	var tip := at + turn * Vector3(0, 0.01, -0.052)
	var ring: Array[Vector3] = []
	for i in 7:
		var a := TAU * i / 7.0
		ring.append(at + turn * Vector3(cos(a) * size, sin(a) * size * 0.92, 0.030))
	for i in 7:
		k.tri_out(tip, ring[i], ring[(i + 1) % 7], tone.darkened(0.07 * (i % 2)), at + turn * Vector3(0, 0, 0.5))


## Two bent twigs meet above the bow, so nothing stands in the middle of the view.
static func _twigs(k: MeshKit) -> void:
	var foot := _inside(-0.80 / LONG, 0.48, 1.0)
	for s: float in [-1.0, 1.0]:
		var last := Vector3(s * foot.x, FLOOR, -0.80)
		for i in range(1, 12):
			var t := i / 11.0
			var next := Vector3(s * _twig_out(foot.x, t), lerpf(FLOOR, 3.47, t), -0.80)
			k.rod(last, next, 0.050 - 0.020 * (i - 1) / 11.0, 0.050 - 0.020 * i / 11.0, 6, TWIG.lightened(0.07 * (i % 3)), false)
			last = next
		# One small leaf still grows on it.
		var bud := Vector3(s * 0.79, 1.52, -0.80)
		for side: float in [-1.0, 1.0]:
			k.fin(bud, bud + Vector3(s * 0.12, 0.10 + side * 0.035, side * 0.05), bud + Vector3(s * 0.23, 0.10, 0), LEAF if side > 0.0 else VEIN)
	k.blob(Vector3(0, 3.46, -0.80), Vector3(0.075, 0.07, 0.075), BRASS, 5, 8)
	# Rope round the frame, where the twigs start to lean in.
	for s: float in [-1.0, 1.0]:
		for n in 3:
			var t := 0.50 + n * 0.022
			var at := Vector3(s * _twig_out(foot.x, t), lerpf(FLOOR, 3.47, t), -0.80)
			k.rod(at, at + Vector3(0, 0.05, 0), 0.050, 0.050, 7, CREAM.darkened(0.04 * n), false)


static func _twig_out(foot: float, t: float) -> float:
	return lerpf(foot, 0.0, pow(t, 2.6)) + 0.13 * sin(PI * t)


static func _bow(k: MeshKit) -> void:
	# The nut's point curls up and carries the lantern.
	var tip := Vector3(0, _edge(-1.0), -LONG)
	var curve := [tip - Vector3(0, 0.16, -0.10), tip + Vector3(0, 0.07, -0.05), tip + Vector3(0, 0.26, -0.11), tip + Vector3(0, 0.42, -0.15), tip + Vector3(0, 0.47, -0.21)]
	for i in curve.size() - 1:
		k.rod(curve[i], curve[i + 1], 0.078 - 0.012 * i, 0.066 - 0.012 * i, 7, TWIG.lightened(0.05 * (i % 2)), false)
		k.blob(curve[i + 1], Vector3.ONE * (0.066 - 0.012 * i), TWIG.lightened(0.05), 4, 7)
	k.rod(LAMP + Vector3.UP * 0.13, curve[4], 0.014, 0.014, 4, BRASS, false)
	if _lantern > 0:
		ShipParts.lantern(k, LAMP, _lantern, false)
	else:
		for s: float in [-1.0, 1.0]:
			k.rod(LAMP + Vector3.UP * s * 0.10, LAMP + Vector3.UP * s * 0.135, 0.10, 0.065, 9, BRASS)
		for i in 4:
			var a := i * TAU / 4.0 + 0.4
			var off := Vector3(cos(a), 0, sin(a)) * 0.085
			k.rod(LAMP + off - Vector3.UP * 0.10, LAMP + off + Vector3.UP * 0.10, 0.012, 0.012, 4, BRASS)
		k.blob(LAMP, Vector3(0.073, 0.095, 0.073), Color("ecc377"), 4, 8)
	# Rope coiled behind the bow.
	for ring in 2:
		for i in 10:
			var a := TAU * i / 10.0
			var b := TAU * (i + 1) / 10.0
			var r := 0.15 - 0.015 * ring
			var at := Vector3(0.0, FLOOR + 0.045 + ring * 0.065, -0.60)
			k.rod(at + Vector3(cos(a), 0, sin(a)) * r, at + Vector3(cos(b), 0, sin(b)) * r, 0.038, 0.038, 5, CREAM.darkened(0.08 + 0.05 * (i % 2)), false)


## A round linden leaf, upside down: the tip hangs low, the stalk is tied to the mast tip.
static func _leaf_half(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	match _shape:
		3:
			# Ginkgo: a fan, wide at the bottom and narrow at the stalk.
			var fan := pow(maxf(sin(PI * 0.5 * minf(t / 0.15, 1.0)), 0.0), 0.55) * pow(maxf(1.0 - t, 0.0), 0.62)
			return 1.10 * fan * (0.97 + 0.03 * cos(t * TAU * 8.0)) + 0.012
		4:
			# A lotus pad: round, with a frilled edge.
			return 1.02 * pow(maxf(sin(PI * t), 0.0), 0.52) * (0.975 + 0.025 * cos(t * TAU * 9.0)) + 0.012
	var body := pow(maxf(sin(PI * pow(t, 0.74)), 0.0), 0.60)
	return 1.04 * body * (0.965 + 0.035 * cos(t * TAU * 6.0)) + 0.012


## Always round with wind, so it's a sail from the side as well.
static func _leaf(t: float, across: float) -> Vector3:
	var full := pow(maxf(sin(PI * clampf(t, 0.0, 1.0)), 0.0), 0.7)
	var round := (cos(across * CUP) - cos(CUP)) / (1.0 - cos(CUP))
	var forward := 0.40 * (1.0 - pow(t, 2.6)) + 0.52 * full * round
	# The leaf puffs up a little between its veins, and the tip curls.
	forward += 0.032 * absf(sin((t - 0.10) / 0.17 * PI)) * (1.0 - across * across) * full
	forward += 0.20 * pow(1.0 - t, 7.0)
	return Vector3(sin(across * CUP) / sin(CUP) * _leaf_half(t), (t - 1.0) * SAIL_TALL + 0.06 * absf(across) * full, -forward)


## The same leaf in a gust. The edges and the twig hold, the middle gives.
static func _blown(t: float, across: float) -> Vector3:
	var free := sin(PI * clampf((t - BOOM) / (1.0 - BOOM), 0.0, 1.0)) + 0.35 * clampf((BOOM - t) / BOOM, 0.0, 1.0)
	return _leaf(t, across) + Vector3(0, 0, -0.17 * free * (1.0 - across * across))


static func _sail(k: MeshKit) -> void:
	if _shape in LeafSails.SHAPES:
		LeafSails.build(k, _shape, TINTS[_tint])
		return
	k.parts = true
	var tones: Array = TINTS[_tint]
	var heart: Color = tones[0]
	var leaf: Color = tones[1]
	var rim: Color = tones[2]
	var vein: Color = tones[3]
	# Lobes and points need more rows to keep their shape.
	var rows := 40 if _shape == 3 else 30
	for i in rows:
		var t0 := float(i) / rows
		var t1 := float(i + 1) / rows
		for j in 12:
			var x0 := -1.0 + j / 6.0
			var x1 := x0 + 1.0 / 6.0
			var out := absf(x0 + 1.0 / 12.0)
			_patch(k, [[t0, x0], [t0, x1], [t1, x1], [t1, x0]], 0.0, heart.lerp(leaf, smoothstep(0.1, 0.75, out)).lerp(rim, smoothstep(0.75, 1.0, out)))
	# Light veins lie on both faces: one up the middle, pairs that curve out to the edge.
	for i in rows:
		var t0 := float(i) / rows
		var t1 := float(i + 1) / rows
		var w0 := lerpf(0.020, 0.044, t0) / (_leaf_half(t0) + 0.05)
		var w1 := lerpf(0.020, 0.044, t1) / (_leaf_half(t1) + 0.05)
		_patch(k, [[t0, -w0], [t0, w0], [t1, w1], [t1, -w1]], 0.016, vein)
	for pair in 5:
		var from := 0.88 - pair * 0.17
		for side: float in [-1.0, 1.0]:
			for n in 5:
				var a := n / 5.0
				var b := (n + 1) / 5.0
				var thin := 0.013 - 0.0021 * n
				var ta := from - 0.13 * a * (1.6 - 0.6 * a)
				var tb := from - 0.13 * b * (1.6 - 0.6 * b)
				if tb > 0.02:
					_patch(k, [[ta - thin, side * a * 0.88], [tb - thin, side * b * 0.88], [tb + thin, side * b * 0.88], [ta + thin, side * a * 0.88]], 0.014, vein)
	k.part = -1.0
	# A soft rolled edge all the way round.
	for side: float in [-1.0, 1.0]:
		for i in rows:
			k.rod(_leaf(float(i) / rows, side), _leaf(float(i + 1) / rows, side), 0.026, 0.026, 5, rim, false)
	# The twig that keeps it open, with a rope and a bead at each end.
	var last := _leaf(BOOM, -1.0) + Vector3(-0.13, 0.05, 0.03)
	for i in 13:
		var across := -1.0 + i / 6.0
		var next := _leaf(BOOM, across) + Vector3(0, 0, 0.045)
		k.rod(last, next, 0.036, 0.036, 6, TWIG.lightened(0.05 * (i % 3)), false)
		last = next
	k.rod(last, _leaf(BOOM, 1.0) + Vector3(0.13, 0.05, 0.03), 0.036, 0.026, 6, TWIG, true)
	for side: float in [-1.0, 1.0]:
		var end := _leaf(BOOM, side) + Vector3(side * 0.06, 0.01, 0.04)
		for n in 2:
			k.rod(end + Vector3(side * 0.03 * n, -0.045, 0), end + Vector3(side * 0.03 * n, 0.045, 0), 0.046, 0.046, 7, CREAM.darkened(0.14 + 0.06 * n), false)
		k.rod(end, end - Vector3(0, 0.20, 0), 0.011, 0.011, 4, CREAM, false)
		k.blob(end - Vector3(0, 0.23, 0), Vector3.ONE * 0.045, DOTS, 5, 8)
	# The stalk, tied on.
	k.rod(_leaf(0.96, 0.0), Vector3(0, 0.07, -0.02), 0.030, 0.038, 6, vein.darkened(0.12), false)
	for n in 2:
		k.rod(Vector3(0, -0.07 + n * 0.045, -0.03), Vector3(0, -0.03 + n * 0.045, -0.03), 0.060, 0.060, 7, CREAM.darkened(0.05 * n), false)
	k.part = 0.0


static func _patch(k: MeshKit, corners: Array, lift: float, tone: Color) -> void:
	for face: float in [-1.0, 1.0]:
		var p: Array[Vector3] = []
		var q: Array[Vector3] = []
		for c: Array in corners:
			var off := Vector3(0, 0, face * lift)
			p.append(_leaf(c[0], c[1]) + off)
			q.append(_blown(c[0], c[1]) + off)
		k.part = 1.4
		var shade := tone if face > 0.0 else tone.darkened(0.12)
		for c: Array in [[0, 1, 2], [0, 2, 3]]:
			var a: int = c[0]
			var b: int = c[1]
			var d: int = c[2]
			var normal := (p[d] - p[a]).cross(p[b] - p[a])
			if normal.z * face < 0.0:
				var swap := b
				b = d
				d = swap
			k.tri_to(p[a], p[b], p[d], q[a], q[b], q[d], shade)


static func _flag(k: MeshKit) -> void:
	k.parts = true
	k.part = -1.0
	k.rod(Vector3.ZERO, Vector3(0, 0.34, 0), 0.014, 0.010, 5, TWIG)
	for s: float in [-1.0, 1.0]:
		k.cloth(Vector3(0, 0.33, 0), Vector3(0.33, 0.25, 0.02 * s), Vector3(0, 0.17, 0), Vector3(0.0, 0.03, 0.20 * s), 2.0 + s * 0.2, DOTS)


static func _scuffs(k: MeshKit) -> void:
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var u := -0.72 + i * 0.22
			var v := 0.25 + 0.13 * (i % 3)
			k.rod(_hull(u, v, side, 0.045), _hull(u + 0.09, v + 0.05, side, 0.045), 0.013, 0.006, 4, HONEY.lightened(0.2))
