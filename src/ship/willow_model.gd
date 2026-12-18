class_name WillowModel
extends RefCounted
## The Willow: a wide, slow houseboat with a round wooden belly. A porch at the bow, a
## raised stern with the captain's high chair and wheel, a paddle wheel behind and a
## chimney that puffs. Zero is the waterline, the bow points to -Z.

const LONG := 3.80                # half the length of the hull
const WIDE := 2.12                # half the width
const DECK_Y := 0.50              # the boards you walk on
const RAIL := 0.74                # top of the gunwale
const KEEL := -0.44
const ALONG := 28
const AROUND := 7
const STERN := 2.95               # where the raised stern starts
const STEP := 3.15                # its top step
const HIGH := DECK_Y + 0.90       # the raised stern deck
const CHAIR := HIGH + 0.95        # the captain's cushion, high enough to see over the roofs
const PORCH := -2.62              # in front of this is the porch
const BENCH_Z := -3.02
const BENCH := DECK_Y + 0.42
const WHEEL := Vector3(0, CHAIR + 0.42, 3.14)
const LAMP := Vector3(0, 1.88, -3.66)
const CHIMNEY := Vector3(-1.38, HIGH, 3.04)
const SMOKE := Vector3(-1.38, 3.96, 3.04)
const PADDLE := Vector3(0, 0.34, 4.05)
const FLAG := Vector3(1.26, HIGH, 3.30)
## Seat 0 steers from the high chair. Two more sit up at the stern, three on the porch bench.
const SEATS := [
	Vector3(0, CHAIR - 0.34, 3.50), Vector3(-0.85, HIGH + 0.42 - 0.34, 3.38), Vector3(0.85, HIGH + 0.42 - 0.34, 3.38),
	Vector3(-0.78, BENCH - 0.34, BENCH_Z), Vector3(0, BENCH - 0.34, BENCH_Z), Vector3(0.78, BENCH - 0.34, BENCH_Z),
]
const SPAN := Vector3(4.4, 3.0, 7.8)  # what the walking flags can hold

const OAK := Color("c08a55")
const HONEY := Color("e3ad6b")
const DARK := Color("8a5a36")
const CREAM := Color("f6e6c4")
const TRIM := Color("5aa39b")      # sage, until somebody paints it
const BERRY := Color("d9705f")
const BRASS := Color("edbb75")
const IRON := Color("5d5552")
const LEAF := Color("8fbf5a")
const BLOOM := [Color("f08a9b"), Color("ffd166"), Color("f6f0e6"), Color("c89cf0")]


static func dress(parent: Node3D) -> Dictionary:
	var fixed := WalnutModel.mesh(parent, WalnutModel._make("willow_fittings", _fittings))
	var shell := WalnutModel.mesh(parent, WalnutModel._make("willow_shell", _shell))
	var trim := WalnutModel.mesh(parent, WalnutModel._make("willow_trim", _trim))
	var rim: Array[Vector3] = []
	for i in ALONG + 1:
		var u := -1.0 + 2.0 * i / ALONG
		rim.append(Vector3(inner(u * LONG) + 0.04, DECK_Y - 0.02, u * LONG))
	Scenery.keep_dry(parent, rim)
	var scratches := WalnutModel.mesh(parent, WalnutModel._make("willow_scuffs", _scuffs))
	scratches.visible = false
	var wheel := WalnutModel.mesh(parent, WalnutModel._make("willow_wheel", _wheel))
	wheel.position = WHEEL
	var paddle := WalnutModel.mesh(parent, WalnutModel._make("willow_paddle", _paddle))
	paddle.position = PADDLE
	var flag := WalnutModel.mesh(parent, WalnutModel._make("willow_flag", _flag), Scenery.moving(Scenery.Motion.CLOTH))
	flag.position = FLAG + Vector3.UP * 1.05
	flag.extra_cull_margin = 0.5
	var flame := WalnutModel.mesh(parent, WalnutModel._make("willow_wick", func(k: MeshKit) -> void:
		k.blob(LAMP, Vector3(0.085, 0.10, 0.085), MeshKit.glow(WalnutModel.GOLD), 4, 8)))
	flame.visible = false
	var label := Label3D.new()
	label.position = Vector3(0, 0.98, 4.53)
	label.font_size = 52
	label.pixel_size = 0.0040
	label.outline_size = 4
	label.modulate = CREAM
	parent.add_child(label)
	var smoke := _smoke()
	smoke.position = SMOKE
	parent.add_child(smoke)
	return {"fixed": fixed, "shell": shell, "paint": [trim], "trim": trim, "glass": null, "fins": [], "wick": flame,
		"label": label, "scuffs": scratches, "wheel": wheel, "paddle": paddle, "smoke": smoke, "flag": flag}


## Half the width of the hull at z, bow rounder than the stern.
static func half(z: float) -> float:
	var u := clampf(z / LONG, -1.0, 1.0)
	var n := 2.6 if u < 0.0 else 3.4
	return WIDE * pow(maxf(0.0, 1.0 - pow(absf(u), n)), 1.0 / n)


## Inside the gunwale, where the boards end.
static func inner(z: float) -> float:
	return maxf(half(z) - 0.13, 0.0)


static func _edge(u: float) -> float:
	return RAIL + 0.16 * pow(absf(u), 2.6) * (1.5 if u < 0.0 else 1.0)


static func _keel(u: float) -> float:
	return KEEL + 0.62 * pow(absf(u), 3.2)


## v runs from the gunwale down to the keel. A round, fat belly.
static func _hull(u: float, v: float, side: float, out := 0.0) -> Vector3:
	var t := v * PI * 0.5
	var wide := half(u * LONG) * pow(maxf(cos(t), 0.0), 0.42)
	var high := lerpf(_edge(u), _keel(u), pow(sin(t), 1.35))
	var at := Vector3(side * wide, high, u * LONG)
	if out != 0.0:
		var from := Vector3(0, lerpf(_edge(u), _keel(u), 0.4), u * LONG * 0.85)
		at += (at - from).normalized() * out
	return at


# ------------------------------------------------------------------ where you can stand

## Height of the boards under a spot in the boat's space.
static func deck_height(at: Vector3) -> float:
	if at.z >= STEP:
		return HIGH
	if at.z >= STERN:
		return DECK_Y + 0.45
	if absf(at.z - BENCH_Z) < 0.22 and absf(at.x) < 1.22:
		return BENCH
	return DECK_Y


static func deck_half(z: float) -> float:
	return inner(clampf(z, -LONG * 0.97, LONG * 0.97))


## How high the side is: a tall rail round the porch, a low gunwale elsewhere.
static func edge_height(z: float) -> float:
	if z < PORCH:
		return DECK_Y + 0.80
	if z >= STEP:
		return HIGH + 0.50
	return _edge(clampf(z / LONG, -1.0, 1.0))


const DECK := Vector2(-3.52, 3.68)


# ------------------------------------------------------------------ the model

static func _shell(k: MeshKit) -> void:
	for side: float in [-1.0, 1.0]:
		for i in ALONG:
			var a := -1.0 + 2.0 * i / ALONG
			var b := -1.0 + 2.0 * (i + 1) / ALONG
			var mid := Vector3(0, 0.1, (a + b) * 0.5 * LONG * 0.8)
			for j in AROUND:
				var top := float(j) / AROUND
				var low := float(j + 1) / AROUND
				if j == 0:
					top = 0.17                # the trim band covers the top strake
				var tone := OAK.lerp(HONEY, 0.36 - 0.05 * j + 0.07 * sin(i * 2.1 + j * 1.3))
				var lap := 0.032
				k.quad_out(_hull(a, top, side), _hull(b, top, side), _hull(b, low, side, lap), _hull(a, low, side, lap), tone, mid)
				k.quad_out(_hull(a, low, side, lap), _hull(b, low, side, lap), _hull(b, low, side), _hull(a, low, side), tone.darkened(0.30), mid + Vector3.UP * 3.0)
	# A soft round keel along the bottom.
	for i in ALONG:
		var a := -1.0 + 2.0 * i / ALONG
		var b := -1.0 + 2.0 * (i + 1) / ALONG
		k.rod(Vector3(0, _keel(a), a * LONG * 0.98), Vector3(0, _keel(b), b * LONG * 0.98), 0.07, 0.07, 6, DARK, false)


## The band under the gunwale, which takes the paint, with a cream line.
static func _trim(k: MeshKit) -> void:
	for side: float in [-1.0, 1.0]:
		for i in ALONG:
			var a := -1.0 + 2.0 * i / ALONG
			var b := -1.0 + 2.0 * (i + 1) / ALONG
			var mid := Vector3(0, 0.1, (a + b) * 0.5 * LONG * 0.8)
			k.quad_out(_hull(a, 0.0, side, 0.03), _hull(b, 0.0, side, 0.03), _hull(b, 0.15, side, 0.036), _hull(a, 0.15, side, 0.036), TRIM if i % 2 else TRIM.darkened(0.04), mid)
			k.quad_out(_hull(a, 0.15, side, 0.036), _hull(b, 0.15, side, 0.036), _hull(b, 0.17, side, 0.04), _hull(a, 0.17, side, 0.04), CREAM, mid)
			k.quad_out(_hull(a, 0.17, side, 0.04), _hull(b, 0.17, side, 0.04), _hull(b, 0.17, side), _hull(a, 0.17, side), TRIM.darkened(0.3), mid + Vector3.UP * 3.0)
	# The paddle wheel's round cover and the shutters on the stern share it.
	for s: float in [-1.0, 1.0]:
		var last := PADDLE + Vector3(s * 0.86, 0.05, -0.68)
		for n in range(1, 9):
			var t := PI * n / 8.0
			var next := PADDLE + Vector3(s * 0.86, 0.05 + sin(t) * 0.72, -cos(t) * 0.68)
			k.rod(last, next, 0.06, 0.06, 6, TRIM.lightened(0.05), false)
			last = next
	for n in 8:
		var t0 := PI * n / 8.0
		var t1 := PI * (n + 1) / 8.0
		var p0 := Vector3(0, 0.05 + sin(t0) * 0.74, -cos(t0) * 0.70)
		var p1 := Vector3(0, 0.05 + sin(t1) * 0.74, -cos(t1) * 0.70)
		k.quad_out(PADDLE + p0 + Vector3(-0.86, 0, 0), PADDLE + p0 + Vector3(0.86, 0, 0), PADDLE + p1 + Vector3(0.86, 0, 0), PADDLE + p1 + Vector3(-0.86, 0, 0), TRIM if n % 2 else TRIM.lightened(0.06), PADDLE)


static func _fittings(k: MeshKit) -> void:
	_inside(k)
	_deck(k)
	_porch(k)
	_stern(k)
	_fenders(k)
	_chimney(k)


static func _inside(k: MeshKit) -> void:
	for side: float in [-1.0, 1.0]:
		for i in ALONG:
			var a := -1.0 + 2.0 * i / ALONG
			var b := -1.0 + 2.0 * (i + 1) / ALONG
			var za := a * LONG
			var zb := b * LONG
			var p := Vector3(side * inner(za), _edge(a), za * 0.99)
			var q := Vector3(side * inner(zb), _edge(b), zb * 0.99)
			var r := Vector3(side * inner(zb), DECK_Y, zb * 0.99)
			var s := Vector3(side * inner(za), DECK_Y, za * 0.99)
			k.quad_out(p, q, r, s, HONEY.darkened(0.14), Vector3(side * 6.0, 0.6, (za + zb) * 0.5))
			# The gunwale is a fat round rail you'd want to lean on.
			var from := _hull(a, 0.0, side).lerp(p, 0.5) + Vector3.UP * 0.02
			var to := _hull(b, 0.0, side).lerp(q, 0.5) + Vector3.UP * 0.02
			k.rod(from, to, 0.085, 0.085, 7, HONEY.lightened(0.14) if i % 2 else HONEY.lightened(0.05), false)
			k.blob(to, Vector3.ONE * 0.085, HONEY.lightened(0.1), 3, 7)


## Boards running fore and aft, clipped to the round of the hull.
static func _deck(k: MeshKit) -> void:
	var rows := 14
	for x in rows:
		var left := -WIDE + x * (2.0 * WIDE / rows)
		var right := left + 2.0 * WIDE / rows - 0.02
		for i in 20:
			var z0 := -LONG + i * (2.0 * LONG / 20.0)
			var z1 := z0 + 2.0 * LONG / 20.0
			var w0 := inner(z0) + 0.02
			var w1 := inner(z1) + 0.02
			if minf(w0, w1) <= 0.0 and maxf(w0, w1) <= 0.0:
				continue
			var p := Vector3(clampf(left, -w0, w0), DECK_Y, z0)
			var q := Vector3(clampf(right, -w0, w0), DECK_Y, z0)
			var r := Vector3(clampf(right, -w1, w1), DECK_Y, z1)
			var s := Vector3(clampf(left, -w1, w1), DECK_Y, z1)
			k.quad_out(p, q, r, s, HONEY.darkened(0.06 + 0.05 * ((x + i / 5) % 3)), Vector3(0, -5, 0))
	for i in 20:
		var z0 := -LONG + i * (2.0 * LONG / 20.0)
		var z1 := z0 + 2.0 * LONG / 20.0
		var w0 := inner(z0) + 0.03
		var w1 := inner(z1) + 0.03
		k.quad_out(Vector3(-w0, DECK_Y - 0.03, z0), Vector3(w0, DECK_Y - 0.03, z0), Vector3(w1, DECK_Y - 0.03, z1), Vector3(-w1, DECK_Y - 0.03, z1), DARK.darkened(0.3), Vector3(0, 5, 0))


## A round rail with fat posts, a bench to watch the sea from, flower boxes and the lantern.
static func _porch(k: MeshKit) -> void:
	var top := DECK_Y + 0.78
	var posts: Array[Vector3] = []
	for n in 9:
		var t := float(n) / 8.0
		var a := lerpf(-PI * 0.5, PI * 0.5, t)
		var z := lerpf(PORCH, -LONG * 0.955, cos(a))
		var x := sin(a) * inner(z) * 0.96
		posts.append(Vector3(x, DECK_Y, z))
	for i in posts.size():
		var foot := posts[i]
		k.rod(foot, foot + Vector3.UP * (top - DECK_Y), 0.045, 0.04, 6, HONEY.lightened(0.1))
		k.blob(foot + Vector3.UP * (top - DECK_Y + 0.03), Vector3(0.075, 0.06, 0.075), HONEY.lightened(0.18), 4, 7)
		if i > 0:
			var last := posts[i - 1]
			for h: float in [top - DECK_Y, (top - DECK_Y) * 0.55]:
				k.rod(last + Vector3.UP * h, foot + Vector3.UP * h, 0.05 if h > 0.6 else 0.03, 0.05 if h > 0.6 else 0.03, 6, HONEY.lightened(0.06 * (i % 2)), false)
	# The bench, three soft cushions on it.
	for i in 3:
		k.box(Vector3(0, BENCH - 0.04, BENCH_Z - 0.13 + i * 0.13), Vector3(2.40, 0.06, 0.12), HONEY.lightened(0.05 * (i % 2)))
	for s: float in [-1.0, 0.0, 1.0]:
		k.rod(Vector3(s * 1.02, DECK_Y, BENCH_Z), Vector3(s * 1.02, BENCH - 0.06, BENCH_Z), 0.06, 0.07, 7, DARK)
	for i in 3:
		var x := -0.78 + i * 0.78
		k.blob(Vector3(x, BENCH + 0.005, BENCH_Z), Vector3(0.33, 0.06, 0.20), [BERRY, TRIM.lightened(0.1), Color("e7b95c")][i], 5, 11)
		k.blob(Vector3(x, BENCH + 0.06, BENCH_Z), Vector3(0.03, 0.013, 0.03), CREAM, 3, 6)
	# Flower boxes where the rail meets the sides.
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * (inner(PORCH) - 0.26), top - 0.08, PORCH - 0.06)
		k.box(at, Vector3(0.46, 0.20, 0.24), DARK.lightened(0.08))
		k.box(at + Vector3(0, 0.10, 0), Vector3(0.40, 0.04, 0.18), Color("6b4a2f"))
		for n in 4:
			var bud := at + Vector3(-0.15 + n * 0.10, 0.18 + 0.03 * (n % 2), 0.02 * (n % 2))
			k.rod(at + Vector3(-0.15 + n * 0.10, 0.1, 0), bud, 0.012, 0.012, 4, LEAF.darkened(0.2), false)
			k.blob(bud, Vector3(0.05, 0.04, 0.05), BLOOM[(n + int(s > 0.0)) % BLOOM.size()], 3, 6)
			k.blob(bud + Vector3(0.04, -0.05, 0.03), Vector3(0.035, 0.02, 0.03), LEAF, 3, 5)
	# The lantern post at the bow.
	var foot := Vector3(0, DECK_Y, -LONG * 0.93)
	k.rod(foot, LAMP + Vector3.UP * 0.30, 0.055, 0.045, 7, DARK)
	k.rod(LAMP + Vector3.UP * 0.30, LAMP + Vector3(0, 0.30, -0.18), 0.03, 0.03, 5, DARK, false)
	for s: float in [-1.0, 1.0]:
		k.rod(LAMP + Vector3.UP * s * 0.10, LAMP + Vector3.UP * s * 0.135, 0.10, 0.065, 9, BRASS)
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		var off := Vector3(cos(a), 0, sin(a)) * 0.085
		k.rod(LAMP + off - Vector3.UP * 0.10, LAMP + off + Vector3.UP * 0.10, 0.012, 0.012, 4, BRASS)
	k.blob(LAMP, Vector3(0.073, 0.095, 0.073), Color("ecc377"), 4, 8)


## The raised stern: two steps up, the captain's high chair, the wheel and two benches.
static func _stern(k: MeshKit) -> void:
	var low := DECK_Y + 0.45
	var wa := inner(STERN) + 0.02
	var wb := inner(STEP) + 0.02
	k.quad_out(Vector3(-wa, low, STERN), Vector3(wa, low, STERN), Vector3(wb, low, STEP), Vector3(-wb, low, STEP), HONEY.lightened(0.04), Vector3(0, -5, 0))
	var deep := LONG * 0.97 - STEP
	for i in 4:
		var z0 := STEP + i * deep / 4.0
		var z1 := z0 + deep / 4.0
		var w0 := inner(z0) + 0.02
		var w1 := inner(minf(z1, LONG * 0.97)) + 0.02
		k.quad_out(Vector3(-w0, HIGH, z0), Vector3(w0, HIGH, z0), Vector3(w1, HIGH, z1), Vector3(-w1, HIGH, z1), HONEY.darkened(0.03 * (i % 2)), Vector3(0, -5, 0))
	# The two risers, with a rounded lip.
	for step: Array in [[STERN, DECK_Y, DECK_Y + 0.45], [STEP, DECK_Y + 0.45, HIGH]]:
		var z: float = step[0]
		var w := inner(z) + 0.02
		k.quad_out(Vector3(-w, step[1], z), Vector3(w, step[1], z), Vector3(w, step[2], z), Vector3(-w, step[2], z), DARK.lightened(0.12), Vector3(0, 0.5, z + 2.0))
		k.rod(Vector3(-w, step[2], z), Vector3(w, step[2], z), 0.04, 0.04, 6, HONEY.lightened(0.15), false)
	# The rail round the stern deck.
	var top := HIGH + 0.50
	var posts: Array[Vector3] = []
	for n in 7:
		var a := lerpf(-PI * 0.5, PI * 0.5, n / 6.0)
		var z := lerpf(STEP + 0.12, LONG * 0.955, cos(a))
		posts.append(Vector3(sin(a) * inner(z) * 0.96, HIGH, z))
	for i in posts.size():
		k.rod(posts[i], posts[i] + Vector3.UP * 0.50, 0.04, 0.035, 6, HONEY.lightened(0.1))
		k.blob(posts[i] + Vector3.UP * 0.53, Vector3(0.065, 0.05, 0.065), HONEY.lightened(0.18), 4, 7)
		if i > 0:
			k.rod(posts[i - 1] + Vector3.UP * 0.5, posts[i] + Vector3.UP * 0.5, 0.045, 0.045, 6, HONEY.lightened(0.06 * (i % 2)), false)
	for s: float in [-1.0, 1.0]:
		var z := STEP + 0.12
		k.rod(Vector3(s * inner(z) * 0.96, DECK_Y + 0.45, STERN), Vector3(s * inner(z) * 0.96, top, z), 0.04, 0.04, 6, HONEY.lightened(0.1), false)
	# Benches to the sides of the chair.
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * 0.85, HIGH + 0.42, 3.38)
		k.box(at - Vector3(0, 0.04, 0), Vector3(0.50, 0.06, 0.36), HONEY)
		k.rod(Vector3(at.x, HIGH, at.z), at - Vector3(0, 0.07, 0), 0.07, 0.08, 7, DARK)
		k.blob(at + Vector3(0, 0.01, 0), Vector3(0.22, 0.055, 0.15), TRIM.lightened(0.15) if s < 0.0 else BERRY, 5, 10)
	# The captain's seat: a fat barrel with hoops, a step up, a cushion and a round back.
	var seat := Vector3(0, CHAIR, 3.50)
	var rings := 7
	for i in rings:
		var y0 := lerpf(HIGH, CHAIR - 0.07, float(i) / rings)
		var y1 := lerpf(HIGH, CHAIR - 0.07, float(i + 1) / rings)
		var r0 := 0.27 + 0.06 * sin(PI * float(i) / rings)
		var r1 := 0.27 + 0.06 * sin(PI * float(i + 1) / rings)
		k.rod(Vector3(0, y0, 3.50), Vector3(0, y1, 3.50), r0, r1, 12, OAK.lerp(HONEY, 0.2 + 0.12 * (i % 2)), false)
	for y: float in [0.16, 0.5, 0.84]:
		var at := lerpf(HIGH, CHAIR - 0.07, y)
		var r := 0.275 + 0.06 * sin(PI * y) + 0.012
		k.rod(Vector3(0, at - 0.025, 3.50), Vector3(0, at + 0.025, 3.50), r, r, 12, IRON.lightened(0.15), false)
	k.rod(Vector3(0, CHAIR - 0.08, 3.50), Vector3(0, CHAIR - 0.06, 3.50), 0.27, 0.27, 12, HONEY.darkened(0.1))
	k.blob(Vector3(0.40, HIGH + 0.44, 3.50), Vector3(0.12, 0.07, 0.19), HONEY.lightened(0.08), 4, 9)
	k.rod(Vector3(0.40, HIGH, 3.50), Vector3(0.40, HIGH + 0.40, 3.50), 0.05, 0.05, 6, DARK)
	k.blob(seat + Vector3(0, 0.0, 0), Vector3(0.28, 0.08, 0.26), BERRY, 5, 12)
	k.blob(seat + Vector3(0, 0.07, 0), Vector3(0.035, 0.016, 0.035), CREAM, 3, 6)
	for i in 5:
		var a := lerpf(-1.1, 1.1, i / 4.0)
		k.rod(seat + Vector3(sin(a) * 0.24, -0.02, cos(a) * 0.21), seat + Vector3(sin(a) * 0.25, 0.40, cos(a) * 0.22), 0.024, 0.022, 5, DARK)
	for i in 6:
		var a0 := lerpf(-1.15, 1.15, i / 6.0)
		var a1 := lerpf(-1.15, 1.15, (i + 1) / 6.0)
		k.rod(seat + Vector3(sin(a0) * 0.25, 0.42, cos(a0) * 0.22), seat + Vector3(sin(a1) * 0.25, 0.42, cos(a1) * 0.22), 0.05, 0.05, 6, HONEY.lightened(0.08), false)
	# The tall pedestal the wheel turns on.
	var foot := Vector3(0, HIGH, WHEEL.z + 0.10)
	k.rod(foot, WHEEL + Vector3(0, -0.10, 0.10), 0.09, 0.06, 8, DARK)
	k.blob(foot + Vector3.UP * 0.6, Vector3(0.10, 0.05, 0.10), HONEY, 4, 8)
	k.rod(foot, foot + Vector3.UP * 0.10, 0.15, 0.13, 8, DARK.darkened(0.1))
	k.blob(WHEEL + Vector3(0, 0, 0.10), Vector3(0.08, 0.08, 0.10), BRASS, 4, 8)
	# The flag pole.
	k.rod(FLAG, FLAG + Vector3.UP * 1.40, 0.032, 0.022, 6, DARK)
	k.blob(FLAG + Vector3.UP * 1.42, Vector3.ONE * 0.05, BRASS, 4, 7)
	# The paddle wheel's axle and its two bearings.
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(s * 0.92, PADDLE.y, PADDLE.z), Vector3(s * 0.84, PADDLE.y, PADDLE.z), 0.10, 0.10, 8, IRON)
		k.rod(Vector3(s * 0.9, PADDLE.y, PADDLE.z), Vector3(s * 0.9, 0.62, LONG * 0.93), 0.05, 0.05, 6, DARK, false)
	# The name board on the back of the cover.
	k.blob(Vector3(0, 0.98, 4.48), Vector3(0.64, 0.17, 0.06), DARK, 5, 14)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(0.56 * s, 0.98, 4.52), Vector3.ONE * 0.03, BRASS, 3, 6)


## Fat cream fenders on ropes, banded in the trim colour.
static func _fenders(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		for u: float in [-0.52, -0.05, 0.42]:
			var top := _hull(u, 0.0, s, 0.03)
			var low := _hull(u, 0.42, s, 0.16)
			k.rod(top + Vector3.UP * 0.06, low + Vector3.UP * 0.16, 0.014, 0.014, 4, CREAM, false)
			k.blob(low, Vector3(0.11, 0.18, 0.11), CREAM, 5, 9)
			k.blob(low - Vector3.UP * 0.01, Vector3(0.117, 0.05, 0.117), TRIM, 3, 9)


## A stove pipe up out of the stern deck, with a little hat on.
static func _chimney(k: MeshKit) -> void:
	var foot := CHIMNEY
	k.rod(foot, foot + Vector3.UP * 0.12, 0.17, 0.15, 9, IRON.darkened(0.1))
	var top := SMOKE - Vector3.UP * 0.16
	k.rod(foot + Vector3.UP * 0.10, top, 0.085, 0.085, 9, IRON)
	for y: float in [0.8, 1.6]:
		k.rod(foot + Vector3.UP * y, foot + Vector3.UP * (y + 0.06), 0.10, 0.10, 9, BRASS.darkened(0.08))
	k.rod(top, top + Vector3.UP * 0.06, 0.11, 0.11, 9, IRON.lightened(0.1))
	k.rod(top + Vector3.UP * 0.14, top + Vector3.UP * 0.30, 0.20, 0.02, 9, IRON.lightened(0.05))
	for i in 3:
		var a := TAU * i / 3.0
		k.rod(top + Vector3(cos(a) * 0.08, 0.04, sin(a) * 0.08), top + Vector3(cos(a) * 0.12, 0.16, sin(a) * 0.12), 0.012, 0.012, 4, IRON)


static func _wheel(k: MeshKit) -> void:
	for i in 14:
		var a := TAU * i / 14.0
		var b := TAU * (i + 1) / 14.0
		k.rod(Vector3(cos(a), sin(a), 0) * 0.30, Vector3(cos(b), sin(b), 0) * 0.30, 0.03, 0.03, 6, HONEY.darkened(0.05), false)
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector3(cos(a), sin(a), 0)
		k.rod(d * 0.04, d * 0.40, 0.018, 0.022, 5, HONEY.darkened(0.1))
		k.blob(d * 0.42, Vector3(0.032, 0.032, 0.032), HONEY.lightened(0.1), 3, 6)
	k.rod(Vector3(0, 0, -0.05), Vector3(0, 0, 0.05), 0.07, 0.07, 8, BRASS)


static func _paddle(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		for i in 12:
			var a := TAU * i / 12.0
			var b := TAU * (i + 1) / 12.0
			k.rod(Vector3(s * 0.72, cos(a) * 0.56, sin(a) * 0.56), Vector3(s * 0.72, cos(b) * 0.56, sin(b) * 0.56), 0.03, 0.03, 5, BERRY.darkened(0.15), false)
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector3(0, cos(a), sin(a))
		k.box(d * 0.40, Vector3(1.40, 0.30, 0.05), HONEY.lightened(0.04 * (i % 2)), Basis(Vector3.RIGHT, -a))
		for s: float in [-1.0, 1.0]:
			k.rod(Vector3(s * 0.72, 0, 0), Vector3(s * 0.72, d.y * 0.56, d.z * 0.56), 0.022, 0.022, 4, BERRY.darkened(0.2), false)
	k.rod(Vector3(-0.86, 0, 0), Vector3(0.86, 0, 0), 0.06, 0.06, 7, IRON)


static func _flag(k: MeshKit) -> void:
	k.parts = true
	k.part = -1.0
	for s: float in [-1.0, 1.0]:
		k.cloth(Vector3(0, 0.30, 0), Vector3(0.42, 0.21, 0.02 * s), Vector3(0, 0.12, 0), Vector3(0.0, 0.03, 0.22 * s), 2.0 + s * 0.2, TRIM.lightened(0.2))
		k.cloth(Vector3(0, 0.12, 0), Vector3(0.36, 0.05, 0.02 * s), Vector3(0, -0.02, 0), Vector3(0.0, 0.02, 0.18 * s), 2.4 + s * 0.2, CREAM)


static func _scuffs(k: MeshKit) -> void:
	for side: float in [-1.0, 1.0]:
		for i in 6:
			var u := -0.75 + i * 0.28
			var v := 0.28 + 0.12 * (i % 3)
			k.rod(_hull(u, v, side, 0.05), _hull(u + 0.07, v + 0.05, side, 0.05), 0.016, 0.008, 4, HONEY.lightened(0.25))


## Soft round puffs from the pipe, slow and warm.
static func _smoke() -> GPUParticles3D:
	var puff := GPUParticles3D.new()
	puff.amount = 10
	puff.lifetime = 3.4
	puff.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 7, 6))
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flow := ParticleProcessMaterial.new()
	flow.direction = Vector3.UP
	flow.spread = 12.0
	flow.gravity = Vector3(0, 0.18, 0)
	flow.initial_velocity_min = 0.30
	flow.initial_velocity_max = 0.48
	flow.damping_min = 0.1
	flow.damping_max = 0.2
	flow.scale_min = 0.7
	flow.scale_max = 1.1
	var size := Curve.new()
	size.add_point(Vector2(0.0, 0.25))
	size.add_point(Vector2(0.4, 0.85))
	size.add_point(Vector2(1.0, 1.35))
	var sizes := CurveTexture.new()
	sizes.curve = size
	flow.scale_curve = sizes
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.55))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var fades := GradientTexture1D.new()
	fades.gradient = fade
	flow.color_ramp = fades
	puff.process_material = flow
	var ball := SphereMesh.new()
	ball.radius = 0.13
	ball.height = 0.24
	ball.radial_segments = 8
	ball.rings = 4
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.93, 0.91, 0.88)
	skin.vertex_color_use_as_albedo = true
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.roughness = 1.0
	ball.material = skin
	puff.draw_pass_1 = ball
	return puff


## Leans with the waves, the wheel turns with the helm, the paddle with the speed.
static func looks(ship: Ship, model: Dictionary, body: Node3D, delta: float, near: bool, going: float) -> void:
	var smoke: GPUParticles3D = model.smoke
	smoke.emitting = near and ship.berth != Ship.Berth.BUILDING
	ship.cabin.helm_view(delta)
	if not near or ship.berth == Ship.Berth.BUILDING:
		return
	var at := ship.global_position
	var bow := ship.basis * Vector3.FORWARD * 3.0
	var side := ship.basis * Vector3.RIGHT * 1.8
	# A wide, heavy hull: it only follows the long swell, and slowly.
	var pitch := atan2(Ocean.height(at.x + bow.x, at.z + bow.z) - Ocean.height(at.x - bow.x, at.z - bow.z), 6.0)
	var roll := atan2(Ocean.height(at.x + side.x, at.z + side.z) - Ocean.height(at.x - side.x, at.z - side.z), 3.6)
	var ease_in := 1.0 - exp(-2.5 * delta)
	body.rotation.x = lerpf(body.rotation.x, pitch * 0.55 + 0.02 * going, ease_in)
	body.rotation.z = lerpf(body.rotation.z, roll * 0.5 + sin(Ocean.clock * 0.9 + ship.id) * 0.012 + ship.spin * 0.06, ease_in)
	var wheel: MeshInstance3D = model.wheel
	wheel.rotation.z = lerpf(wheel.rotation.z, -ship.spin * 2.2, 1.0 - exp(-4.0 * delta))
	var paddle: MeshInstance3D = model.paddle
	var ahead := (ship.basis.inverse() * ship.motion).z
	paddle.rotation.x = wrapf(paddle.rotation.x + ahead / 0.56 * delta, -PI, PI)
