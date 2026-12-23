class_name DeckModels
extends RefCounted
## Round, chubby models for decks and piers. Besides its colour every corner carries four
## numbers for shaders/deck_things.gdshader: a direction or a hinge, and a code that says how
## that part moves. A negative code is cloth: it takes the trim colour of the paint brush.

enum Moves { STILL, CLOTH, HANG, STEM, FOLD, GLOW, FLAG, BELL }

const OAK := Homely.OAK
const HONEY := Homely.HONEY
const BARK := Homely.BARK
const BRASS := Homely.BRASS
const CREAM := Color("fbeed2")
const CORAL := Color("e2715f")
const TEAL := Color("4fa3a5")
const SUN := Color("efc05a")
const ROPE := Color("ead9ae")
const STONE := Color("a49a9e")
const CLAY := Color("c9785a")
const LEAF := Color("6b9a55")
const SEAGLASS := Color("9fd6c8")
const STRAW := Color("e0bd72")
const LIT := Color("ffd287")
const POLE := 0.052


# ------------------------------------------------------------------ how a part moves

static func still(k: MeshKit, cloth := false) -> void:
	k.parts = true
	k.away = Vector3.ZERO
	k.part = -0.5 if cloth else 0.0


static func moves(k: MeshKit, mode: Moves, where := Vector3.ZERO, beat := 0.0, cloth := false) -> void:
	k.parts = true
	k.away = where
	k.part = (float(mode) + fposmod(beat, 1.0) * 0.9 + 0.01) * (-1.0 if cloth else 1.0)


# ------------------------------------------------------------------ small shapes

static func pole(k: MeshKit, from: Vector3, to: Vector3, r0: float, r1: float, col: Color, sides := 8) -> void:
	k.rod(from, to, r0, r1, sides, col, false)


static func knob(k: MeshKit, at: Vector3, r: float, col: Color, tall := 1.0) -> void:
	k.blob(at, Vector3(r, r * tall, r), col, 4, 8)


static func soft(k: MeshKit, at: Vector3, size: Vector3, bevel: float, col: Color, turn := Basis.IDENTITY) -> void:
	Homely._soft(k, at, size, bevel, col, turn)


## A plump cushion from fewer faces than the indoor ones, since decks have many of them.
static func cushion(k: MeshKit, at: Vector3, size: Vector3, col: Color, turn := Basis.IDENTITY, stripe := Color.TRANSPARENT) -> void:
	const AROUND := 12
	const DOWN := 6
	var rows: Array[PackedVector3Array] = []
	for i in DOWN + 1:
		var tilt := PI * i / DOWN
		var row := PackedVector3Array()
		for j in AROUND:
			var a := TAU * (j + 0.5) / AROUND
			var p := Vector3(sin(tilt) * cos(a), cos(tilt), sin(tilt) * sin(a))
			p = Vector3(signf(p.x) * pow(absf(p.x), 0.5), signf(p.y) * pow(absf(p.y), 0.62), signf(p.z) * pow(absf(p.z), 0.5))
			row.append(at + turn * (p * size * 0.5))
		rows.append(row)
	for i in DOWN:
		for j in AROUND:
			var n := (j + 1) % AROUND
			k.quad_out(rows[i][j], rows[i][n], rows[i + 1][n], rows[i + 1][j], col.darkened(0.03 * i), at)
	if stripe.a <= 0.0:
		return
	# Piping round the seam and a button in the middle.
	var seam: PackedVector3Array = rows[DOWN / 2]
	for j in AROUND:
		var a := at + (seam[j] - at) * 1.01
		var b := at + (seam[(j + 1) % AROUND] - at) * 1.01
		k.rod(a, b, 0.017, 0.017, 5, stripe, false)
	for s: float in [-1.0, 1.0]:
		k.blob(at + turn * Vector3(0, s * size.y * 0.5, 0), Vector3(0.045, 0.02, 0.045), stripe, 3, 7)


static func hoop(k: MeshKit, at: Vector3, rad: float, tube: float, col: Color, turn := Basis.IDENTITY, steps := 14, second := Color.TRANSPARENT, sides := 6) -> void:
	for i in steps:
		var a := TAU * i / steps
		var b := TAU * (i + 1) / steps
		var c := second if second.a > 0.0 and (i * 4 / steps) % 2 == 0 and (i * 8 / steps) % 2 == 0 else col
		for j in sides:
			var u := TAU * j / sides
			var v := TAU * (j + 1) / sides
			var p := Vector3(cos(a) * (rad + tube * cos(u)), sin(u) * tube, sin(a) * (rad + tube * cos(u)))
			var q := Vector3(cos(b) * (rad + tube * cos(u)), sin(u) * tube, sin(b) * (rad + tube * cos(u)))
			var r := Vector3(cos(b) * (rad + tube * cos(v)), sin(v) * tube, sin(b) * (rad + tube * cos(v)))
			var s := Vector3(cos(a) * (rad + tube * cos(v)), sin(v) * tube, sin(a) * (rad + tube * cos(v)))
			var mid := Vector3(cos((a + b) * 0.5) * rad, 0, sin((a + b) * 0.5) * rad)
			k.quad_out(at + turn * p, at + turn * q, at + turn * r, at + turn * s, c, at + turn * mid)


## Rope hanging between two points, thick enough to see from the water.
static func rope(k: MeshKit, a: Vector3, b: Vector3, sag: float, r := 0.028, steps := 6, from := 0.0, to := 1.0, col := ROPE) -> void:
	var last := Vector3.INF
	for i in steps + 1:
		var t := lerpf(from, to, float(i) / steps)
		var p := a.lerp(b, float(i) / steps) if from == 0.0 and to == 1.0 else a.lerp(b, inverse_lerp(from, to, t))
		p.y -= sag * (sin(PI * t) - lerpf(sin(PI * from), sin(PI * to), float(i) / steps))
		if last != Vector3.INF:
			k.rod(last, p, r, r, 5, col.darkened(0.07 * (i % 2)), false)
		last = p


## A round post with a cap and a rope tied round its neck.
static func round_post(k: MeshKit, at: Vector3, tall: float, r := 0.085, col := OAK, tie := true) -> void:
	still(k)
	pole(k, at, at + Vector3.UP * (tall - r * 0.6), r, r * 0.86, col)
	k.blob(at + Vector3.UP * (tall - r * 0.5), Vector3(r * 1.2, r * 0.8, r * 1.2), col.lightened(0.13), 4, 8)
	if tie:
		pole(k, at + Vector3.UP * (tall - r * 2.7), at + Vector3.UP * (tall - r * 1.7), r * 1.2, r * 1.2, ROPE, 8)
		k.rod(at + Vector3.UP * (tall - r * 2.7), at + Vector3.UP * (tall - r * 2.55), r * 1.2, r * 0.95, 8, ROPE.darkened(0.12), false)


## A striped float on a string.
static func buoy(k: MeshKit, top: Vector3, drop: float, r: float, a: Color, b := CREAM, beat := 0.0) -> void:
	moves(k, Moves.HANG, top, beat)
	k.rod(top, top + Vector3.DOWN * drop, 0.012, 0.012, 4, ROPE, false)
	var at := top + Vector3.DOWN * (drop + r * 1.1)
	var cuts := [0.0, 0.42, 0.98, 1.36, 1.0, 0.42, 0.0]
	for i in 6:
		var y0 := 1.35 - i * 0.45
		k.rod(at + Vector3.UP * y0 * r, at + Vector3.UP * (y0 - 0.45) * r, cuts[i] * r * 0.74, cuts[i + 1] * r * 0.74, 9, b if i in [2, 3] else a, false)


static func glass_float(k: MeshKit, at: Vector3, r: float, col := SEAGLASS) -> void:
	k.blob(at, Vector3.ONE * r, col, 5, 9)
	k.blob(at + Vector3(-0.3, 0.42, -0.5).normalized() * r * 0.72, Vector3.ONE * r * 0.36, col.lightened(0.5), 3, 6)


static func leaves(k: MeshKit, at: Vector3, r: float, n: int, seed_at: int, col := LEAF) -> void:
	for i in n:
		var a := i * 2.4 + seed_at
		var out := Vector3(cos(a), 0, sin(a)) * r * (0.55 + 0.45 * fposmod(i * 0.618 + seed_at * 0.21, 1.0))
		k.blob(at + out * 0.72 + Vector3.UP * r * 0.24 * (i % 3), Vector3(r * 0.62, r * 0.5, r * 0.62), col.lightened(0.07 * (i % 3)), 4, 7)


static func bloom(k: MeshKit, at: Vector3, r: float, col: Color, petals := 5) -> void:
	for i in petals:
		var a := TAU * i / petals
		k.blob(at + Vector3(cos(a), 0.1, sin(a)) * r * 0.62, Vector3(r * 0.52, r * 0.3, r * 0.52), col, 3, 6)
	k.blob(at + Vector3.UP * r * 0.22, Vector3.ONE * r * 0.34, SUN, 3, 6)


## A long leaf that arches over: grasses, palms and dracaenas in pots.
static func blade(k: MeshKit, at: Vector3, angle: float, long: float, wide: float, rise: float, col: Color) -> void:
	var out := Vector3(cos(angle), 0, sin(angle))
	var side := Vector3(-out.z, 0, out.x) * wide
	var a := at
	for i in 3:
		var t := (i + 1) / 3.0
		var b := at + out * long * t + Vector3.UP * (rise * sin(t * 2.2))
		var w0: Vector3 = side * [0.5, 1.0, 0.7][i]
		var w1: Vector3 = side * [1.0, 0.7, 0.0][i]
		k.fin(a - w0, a + w0, b + w1, col.lightened(0.06 * i))
		if i < 2:
			k.fin(a - w0, b + w1, b - w1, col.lightened(0.06 * i + 0.03))
		a = b


# ------------------------------------------------------------------ all of them

static func looks(kind: String) -> int:
	return DeckData.LOOKS.get(kind, 1)


## For icons and the ghost, one still picture of a piece.
static func sample(kind: String) -> ArrayMesh:
	return mesh("flag_post_whole" if kind == "flag_post" else kind, 0)


static var _meshes := {}


static func mesh(kind: String, look := 0) -> ArrayMesh:
	var id := "%s:%d" % [kind, look]
	if not _meshes.has(id):
		var k := MeshKit.new()
		still(k)
		if kind == "walkway":
			DeckSkin.walkway_into(k, 1 | 4, 0)
		elif kind == "landing":
			DeckSkin.landing_into(k)
		elif kind == "deck_rug":
			_rug_sample(k)
		elif DeckSets.LIST.has(kind):
			DeckSets.shape(k, kind, look, DeckSets.all_of(kind))
		else:
			build(k, kind, look)
		_meshes[id] = k.commit()
	return _meshes[id]


static func build(k: MeshKit, kind: String, look: int) -> void:
	match kind:
		"rope_rail": _rope_rail(k)
		"buoy_rail": _buoy_rail(k, look)
		"flower_rail": _flower_rail(k, look)
		"flag_post": _flag_post(k)
		"flag_post_whole":
			_flag_post(k)
			_flag(k, look)
		"rod_holder": _rod_holder(k)
		"pier_lamp": _pier_lamp(k)
		"bait_hut": _bait_hut(k, look)
		"drying_rack": _drying_rack(k)
		"pier_bell": _pier_bell(k)
		"cove_chair": _chair(k)
		"cove_stool": _stool(k)
		"cove_table": _table(k)
		"cove_picnic": _picnic(k)
		"deck_bed": _bed(k)
		"floor_cushions": _cushions(k, look)
		"umbrella_shell": _umbrella_shell(k)
		"umbrella_straw": _umbrella_straw(k)
		"umbrella_petal": _umbrella_petal(k)
		"sun_sail": _sun_sail(k)
		"crate_stack": _clutter(k, look)
		"net_rack": _net_rack(k, look)
		"pot_group": _pots(k, look)
		"hanging_pot": _hanging_pot(k, look)
		"surfboard": _surfboard(k, look)
		"post_flag": _flag(k, look)
		"deck_lanterns": _lanterns(k)
		"line_flags": _line_flags(k, look)
		"line_lanterns": _line_lanterns(k, look)
		"line_leaves": _line_leaves(k, look)
		"small_fry": _small_fry(k)


# ------------------------------------------------------------------ along the water

static func _rail_posts(k: MeshKit, tie := true) -> void:
	# The last one is a touch smaller than the first, where the next rail's first one stands too.
	for x: float in [-1.5, 0.0, 1.5]:
		round_post(k, Vector3(x, -0.05, 0), 1.08 if x < 1.0 else 1.072, 0.085 if x < 1.0 else 0.082, OAK, tie)


static func _rope_rail(k: MeshKit) -> void:
	_rail_posts(k)
	for s: float in [-0.75, 0.75]:
		for y: float in [0.87, 0.5]:
			moves(k, Moves.CLOTH, Vector3(0, 0, 0.035), s + y)
			rope(k, Vector3(s - 0.68, y, 0), Vector3(s + 0.68, y, 0), 0.15, 0.03)


static func _top_rail(k: MeshKit, y := 0.96, col := HONEY) -> void:
	soft(k, Vector3(0, y, 0), Vector3(3.0, 0.1, 0.2), 0.045, col)


static func _buoy_rail(k: MeshKit, look: int) -> void:
	_rail_posts(k, false)
	still(k)
	_top_rail(k)
	soft(k, Vector3(0, 0.34, 0), Vector3(2.9, 0.07, 0.08), 0.03, HONEY.darkened(0.1))
	var colors := [CORAL, TEAL, SUN]
	var ring := -0.75 if look in [0, 3] else 0.75
	if look != 1:
		moves(k, Moves.HANG, Vector3(ring, 0.93, 0), 0.3)
		hoop(k, Vector3(ring, 0.62, 0.0), 0.235, 0.075, CREAM, Basis(Vector3.RIGHT, PI * 0.5), 16, CORAL)
	for i in 3:
		var x := -ring + (i - 1) * 0.36 if look != 1 else -1.0 + i * 1.0 + 0.12 * (i % 2)
		for z: float in ([0.0] if i % 2 == 0 else [-0.1, 0.1]):
			buoy(k, Vector3(x, 0.93, z), 0.08 + 0.09 * ((i + look) % 3), 0.115 + 0.018 * (i % 2), colors[(i + look) % 3], CREAM, x * 0.7 + z)
	if look == 3:
		# An old oar leans along the rest of it.
		still(k)
		k.rod(Vector3(0.15, 0.1, 0.12), Vector3(1.32, 0.84, 0.12), 0.026, 0.026, 7, OAK.lightened(0.15), false)
		soft(k, Vector3(0.28, 0.18, 0.12), Vector3(0.44, 0.15, 0.04), 0.018, TEAL, Basis(Vector3.BACK, 0.564))


static func _flower_rail(k: MeshKit, look: int) -> void:
	_rail_posts(k, false)
	still(k)
	soft(k, Vector3(0, 0.36, 0), Vector3(2.9, 0.09, 0.1), 0.04, HONEY)
	for s: float in [-0.75, 0.75]:
		still(k)
		soft(k, Vector3(s, 0.76, 0), Vector3(1.3, 0.3, 0.36), 0.07, HONEY.lightened(0.05))
		soft(k, Vector3(s, 0.9, 0), Vector3(1.36, 0.07, 0.42), 0.03, OAK.lightened(0.1))
		k.blob(Vector3(s, 0.92, 0), Vector3(0.6, 0.05, 0.15), Color("5d4334"), 3, 9)
		moves(k, Moves.STEM, Vector3(0, 0.92, 0), s)
		for i in 5:
			var x := s - 0.5 + i * 0.25
			k.blob(Vector3(x, 0.99 + 0.03 * ((i + look) % 2), 0.03 * (i % 3) - 0.03), Vector3(0.15, 0.1, 0.16), LEAF.lightened(0.05 * ((i + look) % 3)), 3, 7)
		var beds := [["daisy", "tulip", "bluebell"], ["poppy", "daisy", "lavender"], ["tulip", "poppy", "daisy"], ["bluebell", "lavender", "daisy"]]
		for i in 4:
			var id: String = beds[look % 4][(i + int(s > 0.0)) % 3]
			Plants.flower(k, id, Vector3(s - 0.45 + i * 0.3, 0.97, 0.07 * (i % 2 * 2 - 1)), 0.92, i * 2.1 + s)
		for i in 5:
			k.blob(Vector3(s - 0.52 + i * 0.26, 1.08 + 0.02 * (i % 2), 0.1 * (i % 2 * 2 - 1)), Vector3(0.042, 0.034, 0.042), [CORAL, CREAM, SUN, Color("a07fd8")][(i + look) % 4], 3, 6)
		# A few stems trail over the side.
		for i in 3:
			var x := s - 0.42 + i * 0.4 + 0.06 * look
			var z := 0.2 if (i + look) % 2 else -0.2
			moves(k, Moves.HANG, Vector3(x, 0.96, z), x)
			for j in 3:
				k.blob(Vector3(x + 0.02 * j, 0.93 - j * 0.11, z * 1.12), Vector3(0.07 - j * 0.012, 0.065, 0.045), LEAF.lightened(0.08 * j), 3, 6)
			if i == 1:
				k.blob(Vector3(x, 0.8, z * 1.3), Vector3.ONE * 0.05, [CORAL, CREAM, SUN, Color("a07fd8")][look % 4], 3, 6)


static func _flag_post(k: MeshKit) -> void:
	still(k)
	k.rod(Vector3.ZERO, Vector3(0, 0.1, 0), 0.17, 0.13, 10, STONE)
	pole(k, Vector3(0, 0.08, 0), Vector3(0, 2.4, 0), 0.06, 0.048, HONEY)
	for y: float in [0.62, 1.42]:
		pole(k, Vector3(0, y, 0), Vector3(0, y + 0.16, 0), 0.067, 0.066, CREAM, 8)
	knob(k, Vector3(0, 2.44, 0), 0.085, BRASS)
	hoop(k, Vector3(0, 2.26, 0), 0.066, 0.024, ROPE, Basis.IDENTITY, 8, Color.TRANSPARENT, 5)


# ------------------------------------------------------------------ for fishing

static func _rod_holder(k: MeshKit) -> void:
	still(k)
	k.rod(Vector3.ZERO, Vector3(0, 0.07, 0), 0.16, 0.14, 10, BARK)
	pole(k, Vector3(0, 0.05, 0), Vector3(0, 0.66, 0), 0.075, 0.066, OAK)
	knob(k, Vector3(0, 0.68, 0), 0.085, OAK.lightened(0.12), 0.8)
	# The cup leans out over the water, toward +Z.
	var lean := Vector3(0, 0.82, 0.57).normalized()
	k.rod(Vector3(0, 0.58, 0.05), Vector3(0, 0.58, 0.05) + lean * 0.3, 0.05, 0.066, 9, HONEY, false)
	hoop(k, Vector3(0, 0.58, 0.05) + lean * 0.3, 0.062, 0.02, BRASS, Basis(Vector3.RIGHT, atan2(0.57, 0.82)), 10, Color.TRANSPARENT, 5)
	hoop(k, Vector3(0, 0.36, 0), 0.075, 0.022, ROPE, Basis.IDENTITY, 9, Color.TRANSPARENT, 5)
	# The little bell on its bent wire.
	k.rod(Vector3(-0.08, 0.62, 0), Vector3(-0.16, 0.86, 0.0), 0.012, 0.01, 4, BRASS, false)
	moves(k, Moves.BELL, Vector3(-0.16, 0.86, 0.0), 0.2)
	k.rod(Vector3(-0.16, 0.86, 0), Vector3(-0.16, 0.78, 0), 0.018, 0.048, 8, BRASS, false)
	k.blob(Vector3(-0.16, 0.775, 0), Vector3(0.018, 0.022, 0.018), BARK, 3, 5)


static func lantern(k: MeshKit, hook: Vector3, drop: float, size: float, beat := 0.0) -> void:
	moves(k, Moves.HANG, hook, beat)
	k.rod(hook, hook + Vector3.DOWN * drop, 0.012 * size, 0.012 * size, 4, BARK, false)
	var top := hook + Vector3.DOWN * drop
	k.rod(top, top + Vector3.DOWN * 0.1 * size, 0.03 * size, 0.17 * size, 9, OAK.darkened(0.1), false)
	k.rod(top + Vector3.DOWN * 0.1 * size, top + Vector3.DOWN * 0.13 * size, 0.17 * size, 0.15 * size, 9, OAK.darkened(0.2), false)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var out := Vector3(cos(a), 0, sin(a)) * 0.128 * size
		k.rod(top + out + Vector3.DOWN * 0.12 * size, top + out * 1.06 + Vector3.DOWN * 0.38 * size, 0.013 * size, 0.013 * size, 4, OAK.darkened(0.15), false)
	k.rod(top + Vector3.DOWN * 0.37 * size, top + Vector3.DOWN * 0.42 * size, 0.155 * size, 0.13 * size, 9, OAK.darkened(0.1))
	moves(k, Moves.GLOW, hook, beat)
	k.blob(top + Vector3.DOWN * 0.25 * size, Vector3(0.108, 0.13, 0.108) * size, LIT, 5, 8)


static func _pier_lamp(k: MeshKit) -> void:
	still(k)
	k.rod(Vector3(0, 0, -0.08), Vector3(0, 0.12, -0.08), 0.2, 0.16, 10, STONE)
	pole(k, Vector3(0, 0.1, -0.08), Vector3(0, 1.85, -0.08), 0.085, 0.068, OAK, 9)
	var bend: Array[Vector3] = [Vector3(0, 1.85, -0.08), Vector3(0, 2.18, -0.03), Vector3(0, 2.36, 0.14), Vector3(0, 2.34, 0.34), Vector3(0, 2.22, 0.44)]
	for i in 4:
		pole(k, bend[i], bend[i + 1], 0.066 - i * 0.008, 0.06 - i * 0.008, OAK, 8)
		knob(k, bend[i + 1], 0.06 - i * 0.008, OAK.lightened(0.06))
	hoop(k, Vector3(0, 1.28, -0.08), 0.082, 0.026, ROPE, Basis.IDENTITY, 10, Color.TRANSPARENT, 5)
	hoop(k, Vector3(0, 1.34, -0.08), 0.08, 0.026, ROPE.darkened(0.08), Basis.IDENTITY, 10, Color.TRANSPARENT, 5)
	lantern(k, Vector3(0, 2.2, 0.44), 0.12, 1.25, 0.4)
	buoy(k, Vector3(0.1, 1.24, -0.08), 0.1, 0.1, CORAL, CREAM, 0.7)


## look 1 has bait in it: tails stick out of the tub.
static func _bait_hut(k: MeshKit, look: int) -> void:
	still(k)
	for x: float in [-0.62, 0.62]:
		for z: float in [-0.52, 0.52]:
			pole(k, Vector3(x, 0, z), Vector3(x, 1.55, z), 0.07, 0.062, OAK)
	for i in 4:
		soft(k, Vector3(-0.48 + i * 0.32, 0.44, 0.54), Vector3(0.31, 0.86, 0.07), 0.03, [TEAL, TEAL.lightened(0.1), TEAL.darkened(0.06)][i % 3])
	for s: float in [-1.0, 1.0]:
		for i in 3:
			soft(k, Vector3(s * 0.63, 0.44, -0.33 + i * 0.33), Vector3(0.07, 0.86, 0.32), 0.03, [TEAL.lightened(0.08), TEAL.darkened(0.05)][i % 2])
	soft(k, Vector3(0, 0.44, -0.42), Vector3(1.2, 0.72, 0.07), 0.03, TEAL.lightened(0.16))
	soft(k, Vector3(0, 0.89, -0.44), Vector3(1.44, 0.09, 0.44), 0.04, HONEY)
	# A round straw roof in three thick layers.
	for i in 3:
		var y := 1.5 + i * 0.2
		var r := 1.0 - i * 0.29
		k.rod(Vector3(0, y, 0), Vector3(0, y + 0.3, 0), r, r * 0.5, 12, STRAW.darkened(0.06 * (2 - i)), false)
		k.rod(Vector3(0, y, 0), Vector3(0, y - 0.05, 0), r, r * 0.93, 12, STRAW.darkened(0.25), false)
		k.rod(Vector3(0, y - 0.045, 0), Vector3(0, y - 0.04, 0), r * 0.93, 0.0, 12, OAK.darkened(0.2), false)
	knob(k, Vector3(0, 2.2, 0), 0.1, CORAL)
	# The bait tub on the counter and a fish for a sign.
	k.rod(Vector3(-0.3, 0.93, -0.44), Vector3(-0.3, 1.14, -0.44), 0.15, 0.18, 10, HONEY.darkened(0.12), false)
	hoop(k, Vector3(-0.3, 1.13, -0.44), 0.175, 0.022, OAK, Basis.IDENTITY, 10, Color.TRANSPARENT, 5)
	k.rod(Vector3(-0.3, 1.09, -0.44), Vector3(-0.3, 1.1, -0.44), 0.16, 0.0, 10, Color("5c7f8a"), false)
	if look == 1:
		for i in 5:
			var a := i * 1.3
			var at := Vector3(-0.3 + cos(a) * 0.08, 1.16, -0.44 + sin(a) * 0.08)
			k.blob(at, Vector3(0.035, 0.1, 0.022), Color("7fb6cf").lightened(0.08 * (i % 3)), 4, 6)
			var tip := at + Vector3(cos(a) * 0.03, 0.09, sin(a) * 0.03)
			k.fin(tip, tip + Vector3(-0.055, 0.08, 0), tip + Vector3(0.055, 0.08, 0), Color("4f8fae"))
	moves(k, Moves.HANG, Vector3(0.3, 1.5, -0.62), 0.5)
	for x: float in [0.16, 0.44]:
		k.rod(Vector3(x, 1.46, -0.62), Vector3(x, 1.32, -0.62), 0.01, 0.01, 4, ROPE, false)
	k.blob(Vector3(0.28, 1.2, -0.62), Vector3(0.2, 0.12, 0.04), SUN, 5, 10)
	k.fin(Vector3(0.44, 1.2, -0.62), Vector3(0.6, 1.32, -0.62), Vector3(0.6, 1.08, -0.62), SUN.darkened(0.15))
	k.blob(Vector3(0.17, 1.235, -0.655), Vector3(0.022, 0.022, 0.012), Color("2a2233"), 3, 6)
	buoy(k, Vector3(0.72, 1.36, -0.3), 0.05, 0.11, CORAL, CREAM, 0.1)
	buoy(k, Vector3(0.72, 1.36, 0.06), 0.16, 0.1, SUN, CREAM, 0.6)


static func _drying_rack(k: MeshKit) -> void:
	still(k)
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.28, 0.28]:
			pole(k, Vector3(x * 1.04, 0, z), Vector3(x, 1.68, -z * 0.14), 0.058, 0.048, OAK)
			knob(k, Vector3(x, 1.68, -z * 0.14), 0.056, OAK.lightened(0.12))
		k.rod(Vector3(x * 1.02, 0.5, -0.21), Vector3(x * 1.02, 0.5, 0.21), 0.036, 0.036, 6, HONEY, false)
		hoop(k, Vector3(x, 1.52, 0), 0.075, 0.026, ROPE, Basis.IDENTITY, 9, Color.TRANSPARENT, 5)
	k.rod(Vector3(-1.0, 1.56, 0), Vector3(1.0, 1.56, 0), 0.05, 0.05, 8, HONEY)
	k.rod(Vector3(-0.92, 0.5, 0), Vector3(0.92, 0.5, 0), 0.036, 0.036, 7, HONEY.darkened(0.08), false)
	for i in DeckData.RACK_ROOM:
		var x := rack_spot(i).x
		hoop(k, Vector3(x, 1.56, 0), 0.055, 0.014, ROPE, Basis(Vector3.BACK, PI * 0.5), 8, Color.TRANSPARENT, 4)


static func rack_spot(i: int) -> Vector3:
	return Vector3(-0.7 + i * 0.28, 1.5, 0)


static func _pier_bell(k: MeshKit) -> void:
	still(k)
	k.rod(Vector3(0.14, 0, 0), Vector3(0.14, 0.12, 0), 0.19, 0.15, 10, STONE)
	pole(k, Vector3(0.14, 0.1, 0), Vector3(0.14, 1.66, 0), 0.08, 0.066, OAK, 9)
	knob(k, Vector3(0.14, 1.7, 0), 0.09, OAK.lightened(0.12))
	pole(k, Vector3(0.14, 1.52, 0), Vector3(-0.2, 1.62, 0), 0.05, 0.042, OAK)
	pole(k, Vector3(0.14, 1.2, 0), Vector3(-0.06, 1.56, 0), 0.036, 0.034, HONEY, 7)
	knob(k, Vector3(-0.21, 1.62, 0), 0.055, BRASS)
	var pin := Vector3(-0.17, 1.58, 0)
	moves(k, Moves.BELL, pin, 0.0)
	var rings := [[0.0, 0.035], [0.05, 0.09], [0.13, 0.115], [0.22, 0.135], [0.29, 0.185]]
	for i in rings.size() - 1:
		k.rod(pin + Vector3.DOWN * rings[i][0], pin + Vector3.DOWN * rings[i + 1][0], rings[i][1], rings[i + 1][1], 11, BRASS.lightened(0.05 * (i % 2)), false)
	hoop(k, pin + Vector3.DOWN * 0.29, 0.18, 0.022, BRASS.darkened(0.12), Basis.IDENTITY, 12, Color.TRANSPARENT, 5)
	k.blob(pin + Vector3.DOWN * 0.31, Vector3.ONE * 0.045, BARK, 4, 7)
	k.rod(pin + Vector3.DOWN * 0.33, pin + Vector3.DOWN * 0.72, 0.014, 0.014, 5, ROPE, false)
	k.blob(pin + Vector3.DOWN * 0.75, Vector3(0.036, 0.05, 0.036), CORAL, 4, 7)


# ------------------------------------------------------------------ to sit and lie on

static func _chair(k: MeshKit) -> void:
	## Sits facing -Z. The back is a fan of round slats, like a shell.
	still(k)
	for x: float in [-0.3, 0.3]:
		pole(k, Vector3(x * 1.12, 0, -0.33), Vector3(x, 0.42, -0.26), 0.05, 0.056, OAK)
		pole(k, Vector3(x * 1.1, 0, 0.34), Vector3(x, 0.42, 0.24), 0.05, 0.056, OAK)
		k.rod(Vector3(x * 1.12, 0.36, -0.28), Vector3(x * 1.2, 0.66, -0.26), 0.036, 0.034, 6, HONEY, false)
		soft(k, Vector3(x * 1.24, 0.69, -0.04), Vector3(0.13, 0.06, 0.58), 0.028, HONEY)
		knob(k, Vector3(x * 1.24, 0.7, -0.33), 0.068, HONEY.lightened(0.06), 0.55)
	soft(k, Vector3(0, 0.37, 0), Vector3(0.74, 0.09, 0.66), 0.04, HONEY)
	for i in 5:
		var a := (i - 2) * 0.155
		var foot := Vector3(sin(a) * 0.72, 0.4, 0.29)
		var tall := 0.6 - 0.07 * absf(i - 2.0)
		var lean := Basis(Vector3.BACK, -a) * Basis(Vector3.RIGHT, 0.24)
		soft(k, foot + lean * Vector3(0, tall * 0.5, 0), Vector3(0.15, tall, 0.055), 0.026, [HONEY, HONEY.lightened(0.09)][i % 2], lean)
		k.blob(foot + lean * Vector3(0, tall, 0), Vector3(0.075, 0.066, 0.03), [HONEY, HONEY.lightened(0.09)][i % 2], 4, 8)
	still(k, true)
	cushion(k, Vector3(0, 0.45, -0.03), Vector3(0.66, 0.13, 0.58), CORAL, Basis.IDENTITY, CREAM)
	cushion(k, Vector3(0, 0.66, 0.235), Vector3(0.42, 0.3, 0.12), CORAL, Basis(Vector3.RIGHT, 0.24), CREAM)


static func _stool(k: MeshKit) -> void:
	still(k)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var out := Vector3(cos(a), 0, sin(a))
		pole(k, out * 0.21, out * 0.14 + Vector3.UP * 0.38, 0.046, 0.05, OAK)
	hoop(k, Vector3(0, 0.17, 0), 0.165, 0.02, HONEY, Basis.IDENTITY, 9, Color.TRANSPARENT, 5)
	k.rod(Vector3(0, 0.34, 0), Vector3(0, 0.4, 0), 0.215, 0.24, 12, HONEY)
	still(k, true)
	k.blob(Vector3(0, 0.435, 0), Vector3(0.225, 0.062, 0.225), CORAL, 5, 12)
	k.blob(Vector3(0, 0.488, 0), Vector3(0.05, 0.018, 0.05), CREAM, 3, 8)


static func _table(k: MeshKit) -> void:
	still(k)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var out := Vector3(cos(a), 0, sin(a))
		pole(k, out * 0.34, out * 0.1 + Vector3.UP * 0.34, 0.05, 0.05, OAK)
		knob(k, out * 0.34 + Vector3.UP * 0.035, 0.062, OAK.darkened(0.1), 0.6)
	pole(k, Vector3(0, 0.3, 0), Vector3(0, 0.64, 0), 0.085, 0.11, OAK, 9)
	for i in 5:
		var z := (i - 2) * 0.178
		var half := sqrt(maxf(0.04, 0.455 * 0.455 - z * z * 0.9))
		soft(k, Vector3(0, 0.67, z), Vector3(half * 2.0, 0.06, 0.172), 0.025, [HONEY, HONEY.lightened(0.08), HONEY.darkened(0.06)][i % 3])
	hoop(k, Vector3(0, 0.665, 0), 0.455, 0.032, OAK.lightened(0.05), Basis.IDENTITY, 18, Color.TRANSPARENT, 6)


const PICNIC_SEATS := [Vector3(-0.45, 0.46, -0.66), Vector3(0.45, 0.46, -0.66), Vector3(-0.45, 0.46, 0.66), Vector3(0.45, 0.46, 0.66)]


static func _picnic(k: MeshKit) -> void:
	still(k)
	for i in 4:
		soft(k, Vector3(0.015 * (i % 2 * 2 - 1), 0.75, (i - 1.5) * 0.205), Vector3(1.84, 0.075, 0.2), 0.033, [HONEY, HONEY.lightened(0.09), HONEY.darkened(0.05), HONEY.lightened(0.04)][i])
	for z: float in [-0.68, 0.68]:
		for i in 2:
			soft(k, Vector3(0, 0.42, z + (i - 0.5) * 0.17), Vector3(1.8, 0.07, 0.165), 0.032, [HONEY.lightened(0.05), HONEY.darkened(0.04)][i])
	for x: float in [-0.64, 0.64]:
		for z: float in [-1.0, 1.0]:
			pole(k, Vector3(x, 0, z * 0.72), Vector3(x, 0.71, z * 0.24), 0.05, 0.05, OAK)
		k.rod(Vector3(x, 0.36, -0.8), Vector3(x, 0.36, 0.8), 0.044, 0.044, 7, OAK.darkened(0.06))
	# A runner down the middle, its ends hanging over.
	still(k, true)
	for i in 6:
		soft(k, Vector3(-0.78 + i * 0.312, 0.795, 0), Vector3(0.308, 0.02, 0.36), 0.008, CORAL if i % 2 == 0 else CREAM)
	for s: float in [-1.0, 1.0]:
		moves(k, Moves.CLOTH, Vector3(0.02 * s, 0, 0.03), s * 0.4, true)
		k.fin(Vector3(s * 0.936, 0.79, -0.17), Vector3(s * 0.936, 0.79, 0.17), Vector3(s * 0.955, 0.52, 0.0), CREAM)


const BED_SPOTS := [Vector3(-0.4, 0.42, 0), Vector3(0.4, 0.42, 0)]


static func _bed(k: MeshKit) -> void:
	## The pillows are at +Z.
	still(k)
	for x: float in [-0.72, 0.72]:
		for z: float in [-0.92, 0.92]:
			k.blob(Vector3(x, 0.09, z), Vector3(0.1, 0.1, 0.1), OAK.darkened(0.15), 4, 9)
	soft(k, Vector3(0, 0.2, 0), Vector3(1.66, 0.16, 2.06), 0.07, HONEY)
	for i in 5:
		var x := (i - 2) * 0.33
		soft(k, Vector3(x, 0.46, 1.0), Vector3(0.31, 0.5 - 0.05 * absf(i - 2.0), 0.08), 0.036, [HONEY, HONEY.lightened(0.08)][i % 2], Basis(Vector3.RIGHT, 0.16))
	still(k, true)
	# Stripes run the long way.
	for i in 7:
		var x := (i - 3) * 0.222
		soft(k, Vector3(x, 0.335, -0.03), Vector3(0.226, 0.15, 1.94), 0.05 if i in [0, 6] else 0.02, CORAL if i % 2 else CREAM)
	for x: float in [-0.4, 0.4]:
		cushion(k, Vector3(x, 0.47, 0.72), Vector3(0.64, 0.17, 0.4), CREAM if x < 0.0 else CORAL, Basis(Vector3.RIGHT, 0.3))
	still(k)
	k.rod(Vector3(-0.5, 0.45, -0.78), Vector3(0.12, 0.45, -0.72), 0.07, 0.07, 9, TEAL.lightened(0.3))
	for x: float in [-0.36, -0.04]:
		k.rod(Vector3(x - 0.02, 0.45, -0.767), Vector3(x + 0.03, 0.45, -0.762), 0.074, 0.074, 9, CREAM, false)


static func _cushions(k: MeshKit, look: int) -> void:
	still(k, true)
	var tilt := 0.35 * (look - 1)
	k.blob(Vector3(0, 0.11, -0.1), Vector3(0.46, 0.115, 0.46), CORAL, 5, 14)
	k.blob(Vector3(0, 0.222, -0.1), Vector3(0.07, 0.02, 0.07), CREAM, 3, 8)
	cushion(k, Vector3(-0.32, 0.2, 0.36), Vector3(0.52, 0.42, 0.18), CREAM, Basis(Vector3.UP, 0.25 + tilt) * Basis(Vector3.RIGHT, 0.4), CORAL)
	cushion(k, Vector3(0.26, 0.18, 0.4), Vector3(0.46, 0.4, 0.17), CORAL.lightened(0.18), Basis(Vector3.UP, -0.3 + tilt) * Basis(Vector3.RIGHT, 0.45))
	still(k)
	if look == 0:
		cushion(k, Vector3(0.5, 0.1, -0.2), Vector3(0.36, 0.19, 0.36), SUN, Basis(Vector3.UP, 0.5))
	elif look == 1:
		cushion(k, Vector3(-0.52, 0.09, -0.22), Vector3(0.36, 0.17, 0.36), TEAL.lightened(0.15), Basis(Vector3.UP, 0.2))
	else:
		k.blob(Vector3(0.5, 0.11, -0.16), Vector3(0.18, 0.12, 0.18), TEAL.lightened(0.15), 5, 10)


# ------------------------------------------------------------------ shade

static func _umbrella_pole(k: MeshKit, tall: float, col := HONEY) -> void:
	still(k)
	k.rod(Vector3.ZERO, Vector3(0, 0.1, 0), 0.27, 0.22, 12, STONE)
	k.rod(Vector3(0, 0.1, 0), Vector3(0, 0.17, 0), 0.17, 0.11, 12, STONE.lightened(0.1))
	pole(k, Vector3(0, 0.12, 0), Vector3(0, tall, 0), POLE, POLE * 0.86, col)


## One panel of cloth, open and folded against the pole. t runs from the top to the edge.
static func _fold_quad(k: MeshKit, open: Callable, shut: Callable, a0: float, a1: float, t0: float, t1: float, col: Color, cloth := true) -> void:
	var p := [open.call(a0, t0), open.call(a1, t0), open.call(a1, t1), open.call(a0, t1)]
	var q := [shut.call(a0, t0), shut.call(a1, t0), shut.call(a1, t1), shut.call(a0, t1)]
	moves(k, Moves.FOLD, Vector3.ZERO, fposmod(a0 * 0.16, 1.0), cloth)
	for tri: Array in [[0, 1, 2], [0, 2, 3]]:
		k.tri_to(p[tri[0]], p[tri[2]], p[tri[1]], q[tri[0]], q[tri[2]], q[tri[1]], col)
		k.tri_to(p[tri[0]] + Vector3.DOWN * 0.012, p[tri[1]] + Vector3.DOWN * 0.012, p[tri[2]] + Vector3.DOWN * 0.012, q[tri[0]], q[tri[1]], q[tri[2]], col.darkened(0.16))


static func _umbrella_shell(k: MeshKit) -> void:
	_umbrella_pole(k, 2.3)
	var top := 2.32
	var open := func(a: float, t: float) -> Vector3:
		var r := 1.32 * sin(t * 1.28) / sin(1.28) * (1.0 - 0.05 * t * (0.5 + 0.5 * cos(a * 10.0)))
		return Vector3(cos(a) * r, top - 0.62 * t * t - 0.05 * t, sin(a) * r)
	var shut := func(a: float, t: float) -> Vector3:
		var r := 0.06 + 0.1 * sin(t * PI * 0.9) * (1.0 + 0.35 * cos(a * 10.0))
		return Vector3(cos(a) * r, top - 1.3 * t, sin(a) * r)
	for i in 20:
		var a0 := TAU * i / 20.0
		var a1 := TAU * (i + 1) / 20.0
		var col := CREAM if (i / 2) % 2 else CORAL
		for j in 4:
			_fold_quad(k, open, shut, a0, a1, j / 4.0, (j + 1) / 4.0, col.lightened(0.04 * (3 - j)))
		# One round scallop hangs from every stripe.
		if i % 2 == 1:
			continue
		var a2 := TAU * (i + 2) / 20.0
		moves(k, Moves.FOLD, Vector3.ZERO, a0 * 0.16, true)
		for n in 6:
			var u0 := n / 6.0
			var u1 := (n + 1) / 6.0
			var corners := [[u0, 0.0], [u1, 0.0], [u1, 1.0], [u0, 1.0]]
			var p: Array[Vector3] = []
			var q: Array[Vector3] = []
			for corner: Array in corners:
				var a := lerpf(a0, a2, corner[0])
				var drop: Vector3 = Vector3.DOWN * corner[1] * 0.17 * pow(sin(PI * corner[0]), 0.6)
				# Along the edge the cloth itself runs straight from rib to rib.
				var from: Vector3 = open.call(a0, 1.0).lerp(open.call(a1, 1.0), corner[0] * 2.0) if corner[0] <= 0.5 else open.call(a1, 1.0).lerp(open.call(a2, 1.0), corner[0] * 2.0 - 1.0)
				p.append(from + drop)
				q.append(shut.call(a, 1.0) + drop * 0.7)
			for tri: Array in [[0, 1, 2], [0, 2, 3]]:
				k.tri_to(p[tri[0]], p[tri[2]], p[tri[1]], q[tri[0]], q[tri[2]], q[tri[1]], col.darkened(0.05))
				k.tri_to(p[tri[0]], p[tri[1]], p[tri[2]], q[tri[0]], q[tri[1]], q[tri[2]], col.darkened(0.12))
	still(k)
	knob(k, Vector3(0, 2.4, 0), 0.085, BRASS)
	_ribs(k, 5, 1.05, top - 0.42)


static func _ribs(k: MeshKit, n: int, reach: float, at_y: float) -> void:
	for i in n:
		var a := TAU * i / n + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		var tip := out * reach + Vector3.UP * at_y
		var tip_shut := out * 0.1 + Vector3.UP * (at_y - 0.55)
		var foot := Vector3.UP * (at_y - 0.3) + out * 0.04
		var foot_shut := Vector3.UP * (at_y - 0.85) + out * 0.05
		var side := Vector3(-out.z, 0, out.x) * 0.016
		moves(k, Moves.FOLD, Vector3.ZERO, 0.0)
		k.tri_to(foot - side, tip, foot + side, foot_shut - side, tip_shut, foot_shut + side, OAK)
		k.tri_to(foot - side, foot + side, tip, foot_shut - side, foot_shut + side, tip_shut, OAK)


static func _umbrella_straw(k: MeshKit) -> void:
	_umbrella_pole(k, 2.4, OAK)
	for layer in 3:
		var top := 2.46 - layer * 0.2
		var from := 0.05 + layer * 0.3
		var to := 0.66 + layer * 0.34
		for i in 18:
			var a0 := TAU * (i + 0.5 * (layer % 2)) / 18.0
			var a1 := a0 + TAU / 18.0
			var ragged := 0.05 * float((i * 7 + layer * 3) % 5) / 4.0
			var open := func(a: float, t: float) -> Vector3:
				var r := lerpf(from, to, t)
				return Vector3(cos(a) * r, top - 0.1 - 0.42 * t * (0.6 + 0.4 * t) - ragged * t, sin(a) * r)
			var shut := func(a: float, t: float) -> Vector3:
				var r := 0.07 + (0.05 + 0.02 * layer) * t
				return Vector3(cos(a) * r, top - 0.1 - (0.62 + 0.04 * layer) * t - ragged * t, sin(a) * r)
			var tone := STRAW.darkened(0.09 * ((i + layer) % 3)).lightened(0.05 * (2 - layer))
			_fold_quad(k, open, shut, a0, a1, 0.0, 0.55, tone, false)
			_fold_quad(k, open, shut, a0, a1, 0.55, 1.0, tone.darkened(0.06), false)
	still(k)
	k.blob(Vector3(0, 2.4, 0), Vector3(0.11, 0.13, 0.11), STRAW.darkened(0.15), 4, 9)
	hoop(k, Vector3(0, 2.36, 0), 0.1, 0.024, ROPE, Basis.IDENTITY, 10, Color.TRANSPARENT, 5)
	_ribs(k, 4, 0.95, 1.98)


static func _umbrella_petal(k: MeshKit) -> void:
	_umbrella_pole(k, 2.28, Color("8fae74"))
	var petals := 8
	for i in petals:
		var a := TAU * i / petals
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var lift := 0.05 * (i % 2)
		var col := CORAL if i % 2 else CORAL.lightened(0.22)
		# Four steps out from the middle, wide in the middle and round at the tip.
		var line := [[0.08, 0.05, 0.0], [0.45, 0.27, 0.05], [0.85, 0.42, -0.03], [1.16, 0.35, -0.2], [1.33, 0.12, -0.36]]
		for j in 4:
			var p: Array[Vector3] = []
			var q: Array[Vector3] = []
			for corner: Array in [[j, -1.0], [j, 0.0], [j, 1.0], [j + 1, -1.0], [j + 1, 0.0], [j + 1, 1.0]]:
				var row: Array = line[corner[0]]
				p.append(out * row[0] + side * row[1] * corner[1] + Vector3.UP * (2.22 + lift + row[2] - 0.06 * absf(corner[1]) * row[1] * 2.0))
				q.append(out * (0.07 + 0.1 * sin(corner[0] * 0.75)) + side * row[1] * corner[1] * 0.24 + Vector3.UP * (2.2 + 0.02 * lift - float(corner[0]) * 0.29))
			moves(k, Moves.FOLD, Vector3.ZERO, a * 0.16, true)
			for tri: Array in [[0, 3, 1], [1, 3, 4], [1, 4, 2], [2, 4, 5]]:
				k.tri_to(p[tri[0]], p[tri[2]], p[tri[1]], q[tri[0]], q[tri[2]], q[tri[1]], col.lightened(0.05 * (3 - j)))
				var d := Vector3.DOWN * 0.012
				k.tri_to(p[tri[0]] + d, p[tri[1]] + d, p[tri[2]] + d, q[tri[0]], q[tri[1]], q[tri[2]], col.darkened(0.16))
	still(k)
	k.blob(Vector3(0, 2.3, 0), Vector3(0.2, 0.1, 0.2), SUN, 5, 12)
	for i in 6:
		var a := TAU * i / 6.0
		k.blob(Vector3(cos(a) * 0.12, 2.38, sin(a) * 0.12), Vector3.ONE * 0.03, SUN.lightened(0.3), 3, 6)
	_ribs(k, 4, 0.8, 2.0)


const SAIL := [Vector3(-1.45, 2.5, -1.4), Vector3(1.45, 2.32, -1.4), Vector3(0.0, 2.05, 1.45)]


static func _sun_sail(k: MeshKit) -> void:
	still(k)
	for at: Vector3 in SAIL:
		var foot := Vector3(at.x, 0, at.z)
		k.rod(foot, foot + Vector3.UP * 0.1, 0.16, 0.13, 10, STONE)
		pole(k, foot + Vector3.UP * 0.06, at + Vector3.UP * 0.08, 0.066, 0.052, OAK)
		knob(k, at + Vector3.UP * 0.1, 0.075, BRASS)
		hoop(k, at + Vector3.DOWN * 0.04, 0.068, 0.022, ROPE, Basis.IDENTITY, 8, Color.TRANSPARENT, 5)
	var middle: Vector3 = (SAIL[0] + SAIL[1] + SAIL[2]) / 3.0
	var inner: Array[Vector3] = []
	for at: Vector3 in SAIL:
		inner.append(at.lerp(middle, 0.11) + Vector3.DOWN * 0.03)
		k.rod(at + Vector3.DOWN * 0.03, inner.back(), 0.014, 0.014, 5, ROPE, false)
	# A triangle of cloth hung by its corners: the middle and the edges sag, the wind lifts them.
	const N := 8
	var spot := func(i: int, j: int) -> Vector3:
		var u := float(i) / N
		var v := float(j) / N
		var w := 1.0 - u - v
		var p := inner[0] * w + inner[1] * u + inner[2] * v
		var pull := u * v + v * w + w * u
		var edge := 27.0 * u * v * w
		return p.lerp(middle, 0.34 * (pull - edge / 27.0 * 3.0) * (1.0 - edge)) + Vector3.DOWN * (0.42 * pull + 0.12 * edge)
	var push := func(i: int, j: int) -> Vector3:
		var u := float(i) / N
		var v := float(j) / N
		return Vector3(0.05, 0.42, 0.05) * (u * v + v * (1.0 - u - v) + (1.0 - u - v) * u)
	for i in N:
		for j in N - i:
			var col := CREAM if j % 2 else CORAL
			var tris := [[[i, j], [i + 1, j], [i, j + 1]]]
			if i + j + 1 < N:
				tris.append([[i + 1, j], [i + 1, j + 1], [i, j + 1]])
			for tri: Array in tris:
				var p: Array[Vector3] = []
				var q: Array[Vector3] = []
				for c: Array in tri:
					p.append(spot.call(c[0], c[1]))
					q.append(p.back() + push.call(c[0], c[1]))
				moves(k, Moves.CLOTH, Vector3.ZERO, 0.3, true)
				k.tri_to(p[0], p[1], p[2], q[0], q[1], q[2], col)
				k.tri_to(p[0], p[2], p[1], q[0], q[2], q[1], col.darkened(0.14))


# ------------------------------------------------------------------ things about

static func _crate(k: MeshKit, at: Vector3, size: Vector3, turn: float, col: Color, filled := "") -> void:
	var b := Basis(Vector3.UP, turn)
	var h := size.y
	k.box(at + Vector3.UP * 0.065, Vector3(size.x * 0.92, 0.05, size.z * 0.92), col.darkened(0.25), b)
	for side: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		var wide := size.x if side.x == 0.0 else size.z
		var deep := size.z if side.x == 0.0 else size.x
		var face := b * Basis(Vector3.UP, atan2(side.x, side.z))
		for i in 2:
			var mid := at + face * Vector3(0, h * (0.27 + 0.47 * i), deep * 0.5 - 0.02)
			DeckSkin._bar(k, mid - face.x * wide * 0.5, mid + face.x * wide * 0.5, 0.05, h * 0.42, col.darkened(0.05 * i))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			pole(k, at + b * Vector3(x * (size.x * 0.5 - 0.045), 0, z * (size.z * 0.5 - 0.045)), at + b * Vector3(x * (size.x * 0.5 - 0.045), h * 0.98, z * (size.z * 0.5 - 0.045)), 0.034, 0.034, col.darkened(0.2), 6)
	match filled:
		"lid":
			for i in 3:
				var mid := at + b * Vector3(0, h + 0.01, (i - 1) * size.z * 0.33)
				DeckSkin._bar(k, mid - b.x * size.x * 0.52, mid + b.x * size.x * 0.52, size.z * 0.32, 0.05, col.lightened(0.06 * (i % 2 + 1)))
		"lemons", "apples":
			for i in 7:
				var a := i * 2.4
				var r := 0.0 if i == 0 else size.x * 0.27
				k.blob(at + b * Vector3(cos(a) * r, h * 0.84 + (0.06 if i == 0 else 0.0), sin(a) * r), Vector3.ONE * size.x * 0.17, (Color("f6d34a") if filled == "lemons" else Color("d8574a")).lightened(0.05 * (i % 3)), 4, 7)
		"floats":
			for i in 4:
				var a := i * 1.6 + 0.4
				glass_float(k, at + b * Vector3(cos(a) * size.x * 0.2, h * 0.9, sin(a) * size.z * 0.2), size.x * 0.2, [SEAGLASS, Color("8fc3dd"), CREAM, Color("7fb6a0")][i])
		"straw":
			k.blob(at + Vector3.UP * h * 0.86, Vector3(size.x * 0.42, 0.09, size.z * 0.42), STRAW, 4, 9)


static func _keg(k: MeshKit, at: Vector3, r: float, h: float, top := HONEY) -> void:
	var line := [0.8, 0.97, 1.0, 0.97, 0.8]
	for i in 4:
		k.rod(at + Vector3.UP * h * i / 4.0, at + Vector3.UP * h * (i + 1) / 4.0, r * line[i], r * line[i + 1], 12, [OAK, OAK.lightened(0.06)][i % 2], false)
	for y: float in [0.2, 0.8]:
		hoop(k, at + Vector3.UP * h * y, r * 0.94, 0.022, Color("7d8790"), Basis.IDENTITY, 12, Color.TRANSPARENT, 4)
	k.rod(at + Vector3.UP * (h - 0.05), at + Vector3.UP * (h - 0.01), r * 0.78, r * 0.78, 12, top)


static func _coil(k: MeshKit, at: Vector3, r: float, rounds: int, col := ROPE) -> void:
	for i in rounds:
		hoop(k, at + Vector3(0.01 * (i % 2), 0.035 + i * 0.058, 0.012 * (i % 3)), r - 0.012 * (i % 2) - 0.02 * int(i == rounds - 1), 0.036, col.darkened(0.07 * (i % 2)), Basis(Vector3.RIGHT, 0.03 * (i % 3 - 1)), 13, Color.TRANSPARENT, 5)


static func _clutter(k: MeshKit, look: int) -> void:
	still(k)
	var pale := Color("cf9f6c")
	match look:
		0:
			_crate(k, Vector3(-0.3, 0, 0.1), Vector3(0.62, 0.46, 0.56), 0.1, pale, "lid")
			_crate(k, Vector3(-0.26, 0.5, 0.12), Vector3(0.46, 0.36, 0.44), -0.24, OAK.lightened(0.12), "lemons")
			_keg(k, Vector3(0.38, 0, 0.18), 0.27, 0.72)
			_coil(k, Vector3(0.3, 0, -0.34), 0.17, 3)
		1:
			_keg(k, Vector3(-0.36, 0, 0.14), 0.28, 0.76, CORAL)
			_crate(k, Vector3(0.28, 0, 0.12), Vector3(0.64, 0.42, 0.54), -0.12, pale, "floats")
			_coil(k, Vector3(-0.36, 0.74, 0.14), 0.16, 2)
			buoy(k, Vector3(0.02, 0.62, -0.34), 0.02, 0.17, CORAL)
		2:
			_crate(k, Vector3(0.0, 0, 0.16), Vector3(0.7, 0.44, 0.52), 0.05, OAK.lightened(0.1), "lid")
			_crate(k, Vector3(0.18, 0.48, 0.16), Vector3(0.44, 0.34, 0.42), 0.4, pale, "straw")
			_coil(k, Vector3(-0.44, 0, -0.24), 0.2, 4)
			glass_float(k, Vector3(0.44, 0.13, -0.3), 0.13)
			glass_float(k, Vector3(0.22, 0.09, -0.4), 0.09, Color("8fc3dd"))
		3:
			_keg(k, Vector3(0.34, 0, 0.2), 0.27, 0.72)
			_keg(k, Vector3(-0.26, 0, 0.22), 0.25, 0.62, TEAL)
			_crate(k, Vector3(0.0, 0, -0.32), Vector3(0.5, 0.32, 0.4), 0.2, pale, "apples")
		4:
			_crate(k, Vector3(-0.34, 0, 0.14), Vector3(0.58, 0.44, 0.52), -0.1, pale, "floats")
			_crate(k, Vector3(0.32, 0, 0.1), Vector3(0.56, 0.5, 0.5), 0.16, OAK.lightened(0.1), "lid")
			hoop(k, Vector3(0.3, 0.6, 0.1), 0.2, 0.06, CREAM, Basis(Vector3.UP, 0.5), 16, CORAL)
			_coil(k, Vector3(-0.02, 0, -0.36), 0.15, 3)
		5:
			_keg(k, Vector3(-0.34, 0, 0.1), 0.29, 0.78)
			_coil(k, Vector3(0.28, 0, 0.12), 0.25, 5)
			buoy(k, Vector3(0.28, 0.6, 0.12), 0.0, 0.15, SUN)
			still(k)
			glass_float(k, Vector3(-0.05, 0.12, -0.36), 0.12, Color("7fb6a0"))
			glass_float(k, Vector3(0.2, 0.08, -0.38), 0.08)
		6:
			_crate(k, Vector3(-0.22, 0, 0.12), Vector3(0.74, 0.4, 0.54), 0.0, pale, "apples")
			_keg(k, Vector3(0.44, 0, 0.16), 0.22, 0.56, SUN)
			k.rod(Vector3(-0.52, 0.03, -0.36), Vector3(0.44, 0.03, -0.3), 0.03, 0.03, 7, OAK.lightened(0.15))
			soft(k, Vector3(0.52, 0.035, -0.29), Vector3(0.36, 0.045, 0.16), 0.02, CORAL, Basis(Vector3.UP, -0.06))
		_:
			_crate(k, Vector3(0.0, 0, 0.18), Vector3(0.6, 0.46, 0.5), 0.3, OAK.lightened(0.12), "straw")
			_keg(k, Vector3(-0.44, 0, -0.02), 0.22, 0.6, TEAL)
			_coil(k, Vector3(0.42, 0, -0.26), 0.18, 3)
			_coil(k, Vector3(0.42, 0.17, -0.26), 0.13, 2, Color("8fc3b8"))


static func _net_rack(k: MeshKit, look: int) -> void:
	still(k)
	for x: float in [-0.86, 0.86]:
		pole(k, Vector3(x, 0, 0), Vector3(x, 1.5, 0), 0.06, 0.05, OAK)
		knob(k, Vector3(x, 1.53, 0), 0.066, OAK.lightened(0.12))
		pole(k, Vector3(x, 0.05, -0.2), Vector3(x, 0.05, 0.2), 0.05, 0.05, OAK.darkened(0.1))
		for z: float in [-0.2, 0.2]:
			knob(k, Vector3(x, 0.05, z), 0.052, OAK.darkened(0.05))
	k.rod(Vector3(-0.94, 1.42, 0), Vector3(0.94, 1.42, 0), 0.042, 0.042, 8, HONEY)
	# A net that sags in two scallops, knotted in diamonds.
	const ACROSS := 14
	const DOWN := 6
	var tone := Color("7fa79a") if look == 0 else Color("d9b98a")
	var spot := func(i: int, j: int) -> Vector3:
		var u := float(i) / ACROSS
		var v := float(j) / DOWN
		var swag := absf(sin(u * TAU))
		return Vector3(-0.8 + 1.6 * u, 1.4 - v * (0.52 + 0.44 * swag), 0.05 + 0.13 * v * (0.4 + swag) * (1.0 if look == 0 else 0.7))
	for j in DOWN:
		for i in ACROSS:
			var a: Vector3 = spot.call(i, j) if (i + j) % 2 == 0 else spot.call(i + 1, j)
			var c: Vector3 = spot.call(i + 1, j + 1) if (i + j) % 2 == 0 else spot.call(i, j + 1)
			var wide := (c - a).cross(Vector3.BACK).normalized() * 0.011
			moves(k, Moves.CLOTH, Vector3(0, 0, 0.09 * float(j + 1) / DOWN), 0.2)
			k.fin(a - wide, a + wide, c + wide, tone)
			k.fin(a - wide, c + wide, c - wide, tone)
	for i in 5:
		var at: Vector3 = spot.call(1 + i * 3, DOWN)
		moves(k, Moves.HANG, Vector3(at.x, 1.42, 0), i * 0.23)
		if look == 0:
			glass_float(k, at + Vector3(0, -0.03, 0.02), 0.085 + 0.02 * (i % 2), [SEAGLASS, Color("8fc3dd"), CREAM][i % 3])
		else:
			k.blob(at + Vector3(0, -0.03, 0.02), Vector3(0.1, 0.065, 0.065), [CORAL, CREAM, SUN][i % 3], 4, 8)
	still(k)
	if look == 1:
		_coil(k, Vector3(-0.4, 0, 0.04), 0.15, 3)


static func _pot(k: MeshKit, at: Vector3, r: float, h: float, col: Color) -> void:
	k.rod(at, at + Vector3.UP * h * 0.82, r * 0.68, r * 0.98, 11, col, false)
	k.rod(at + Vector3.UP * h * 0.8, at + Vector3.UP * h, r * 1.12, r * 1.08, 11, col.lightened(0.08), false)
	k.rod(at + Vector3.UP * h * 0.8, at + Vector3.UP * h * 0.81, r * 1.12, r * 0.9, 11, col.darkened(0.15), false)
	k.rod(at + Vector3.UP * h * 0.93, at + Vector3.UP * h * 0.95, r * 1.07, 0.0, 11, Color("5d4334"), false)


static func _plant(k: MeshKit, what: String, at: Vector3, r: float) -> void:
	moves(k, Moves.STEM, at, at.x + at.z)
	match what:
		"palm":
			k.rod(at, at + Vector3.UP * r * 1.5, r * 0.2, r * 0.14, 6, Color("9a7450"), false)
			for i in 9:
				blade(k, at + Vector3.UP * r * 1.5, i * 0.7, r * 2.1, r * 0.3, r * 1.1, Color("5f9f5e").lightened(0.06 * (i % 3)))
		"grass":
			for i in 12:
				blade(k, at + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * r * 0.3, i * 2.4, r * (0.9 + 0.12 * (i % 4)), r * 0.13, r * 2.0, Color("8fb05e").lightened(0.07 * (i % 3)))
		"bush":
			leaves(k, at + Vector3.UP * r * 0.4, r * 1.05, 6, 1)
			k.blob(at + Vector3.UP * r * 0.95, Vector3(r * 0.7, r * 0.6, r * 0.7), LEAF.lightened(0.12), 4, 8)
		"lemon":
			k.rod(at, at + Vector3.UP * r * 1.3, r * 0.12, r * 0.1, 6, OAK.darkened(0.1), false)
			leaves(k, at + Vector3.UP * r * 1.9, r * 1.05, 6, 2, Color("4f8a50"))
			for i in 5:
				var a := i * 1.3
				k.blob(at + Vector3(cos(a) * r * 1.0, r * (1.6 + 0.3 * (i % 3)), sin(a) * r * 1.0), Vector3(r * 0.2, r * 0.25, r * 0.2), Color("f6d34a"), 4, 6)
		"cactus":
			k.blob(at + Vector3.UP * r * 0.8, Vector3(r * 0.5, r * 1.0, r * 0.5), Color("6fa57a"), 6, 9)
			for s: float in [-1.0, 1.0]:
				k.blob(at + Vector3(s * r * 0.55, r * (0.9 + 0.2 * s), 0), Vector3(r * 0.24, r * 0.42, r * 0.24), Color("7fb588"), 5, 7)
			bloom(k, at + Vector3.UP * r * 1.82, r * 0.34, Color("f58fb0"))
		_:
			leaves(k, at + Vector3.UP * r * 0.2, r * 0.9, 5, 3)
			for i in 5:
				Plants.flower(k, what, at + Vector3(cos(i * 1.26), 0.0, sin(i * 1.26)) * r * 0.5, r * 4.6, i * 1.7)


static func _pots(k: MeshKit, look: int) -> void:
	still(k)
	var sets := [["palm", "daisy", "cactus"], ["lemon", "grass", "tulip"], ["grass", "bush", "poppy"],
		["bush", "lavender", "cactus"], ["palm", "grass", "bluebell"], ["lemon", "daisy", "bush"]]
	var clay := [CLAY, TEAL.lightened(0.12), CREAM.darkened(0.06)]
	var spots := [Vector3(-0.24, 0, 0.16), Vector3(0.3, 0, 0.12), Vector3(0.02, 0, -0.24)]
	for i in 3:
		still(k)
		var r: float = [0.23, 0.18, 0.15][i]
		var h: float = [0.38, 0.3, 0.22][i]
		_pot(k, spots[i], r, h, clay[(i + look) % 3])
		_plant(k, sets[look % 6][i], spots[i] + Vector3.UP * h * 0.94, r)


static func _hanging_pot(k: MeshKit, look: int) -> void:
	still(k)
	k.rod(Vector3(-0.2, 0, 0), Vector3(-0.2, 0.1, 0), 0.17, 0.13, 10, STONE)
	pole(k, Vector3(-0.2, 0.08, 0), Vector3(-0.2, 1.68, 0), 0.052, 0.042, OAK)
	var bend: Array[Vector3] = [Vector3(-0.2, 1.68, 0), Vector3(-0.15, 1.86, 0), Vector3(0.0, 1.93, 0), Vector3(0.12, 1.88, 0)]
	for i in 3:
		pole(k, bend[i], bend[i + 1], 0.042 - i * 0.005, 0.038 - i * 0.005, OAK, 7)
		knob(k, bend[i + 1], 0.038 - i * 0.005, OAK.lightened(0.06))
	var hook := Vector3(0.12, 1.86, 0)
	moves(k, Moves.HANG, hook, 0.15 * look)
	for i in 3:
		var a := TAU * i / 3.0
		k.rod(hook, Vector3(hook.x + cos(a) * 0.2, 1.42, sin(a) * 0.2), 0.009, 0.009, 4, ROPE, false)
	k.blob(Vector3(hook.x, 1.38, 0), Vector3(0.22, 0.17, 0.22), STRAW.darkened(0.12), 5, 11)
	hoop(k, Vector3(hook.x, 1.44, 0), 0.215, 0.028, OAK.lightened(0.1), Basis.IDENTITY, 12, Color.TRANSPARENT, 5)
	leaves(k, Vector3(hook.x, 1.5, 0), 0.19, 6, look)
	var bright: Color = [Color("f58fb0"), Color("fbf6ea"), Color("a07fd8"), Color("f7c23a")][look % 4]
	for i in 6:
		var a := i * 1.05
		bloom(k, Vector3(hook.x + cos(a) * 0.19, 1.56 + 0.03 * (i % 2), sin(a) * 0.19), 0.07, bright.lightened(0.1 * (i % 2)))
	for i in 5:
		var a := i * 1.26 + 0.5
		for j in 3:
			k.blob(Vector3(hook.x + cos(a) * (0.23 + 0.012 * j), 1.36 - j * 0.12, sin(a) * (0.23 + 0.012 * j)), Vector3(0.05, 0.06, 0.05) * (1.0 - j * 0.16), LEAF.lightened(0.07 * j), 3, 6)
		if i % 2 == 0:
			k.blob(Vector3(hook.x + cos(a) * 0.27, 1.12, sin(a) * 0.27), Vector3.ONE * 0.036, bright, 3, 6)


static func _surfboard(k: MeshKit, look: int) -> void:
	still(k)
	for x: float in [-0.2, 0.2]:
		pole(k, Vector3(x, 0.05, -0.2), Vector3(x, 0.05, 0.2), 0.04, 0.04, OAK)
		pole(k, Vector3(x, 0.05, 0.16), Vector3(x, 0.72, 0.1), 0.036, 0.034, OAK, 7)
		knob(k, Vector3(x, 0.05, -0.2), 0.052, OAK.lightened(0.1))
	k.rod(Vector3(-0.27, 0.68, 0.1), Vector3(0.27, 0.68, 0.1), 0.034, 0.034, 7, HONEY)
	var colors: Array = [[CREAM, CORAL, TEAL], [TEAL.lightened(0.15), CREAM, SUN], [SUN, CREAM, CORAL], [Color("f3b3b8"), CREAM, TEAL]][look % 4]
	var turn := Basis(Vector3.RIGHT, 0.1)
	var at := Vector3(0, 0.08, -0.05)
	const STEPS := 12
	var half := func(t: float) -> float: return 0.27 * pow(sin(PI * clampf(0.06 + t * 0.94, 0.0, 1.0)), 0.62) * (1.0 - 0.18 * t)
	for i in STEPS:
		var t0 := float(i) / STEPS
		var t1 := float(i + 1) / STEPS
		for s in 6:
			var u0 := -1.0 + s / 3.0
			var u1 := u0 + 1.0 / 3.0
			var p := func(t: float, u: float, side: float) -> Vector3:
				return at + turn * Vector3(half.call(t) * u, t * 1.96, side * 0.035 * sqrt(maxf(0.0, 1.0 - u * u)))
			var stripe := s in [2, 3]
			var band := t0 > 0.6 and t0 < 0.8
			var col: Color = colors[1] if stripe else (colors[2] if band else colors[0])
			still(k, not stripe and not band)
			for side: float in [-1.0, 1.0]:
				k.quad_out(p.call(t0, u0, side), p.call(t0, u1, side), p.call(t1, u1, side), p.call(t1, u0, side), col, at + turn * Vector3(0, (t0 + t1) * 0.98, 0))
	still(k)


static func _flag(k: MeshKit, look: int) -> void:
	# The cloth of a post that stands alone: columns out from the pole. Its picture is painted on.
	const CELL := 0.056
	const HIGH := 2.36
	const COLS := 15
	const ROWS := 10
	var art: Array = FLAGS[look % FLAGS.size()]
	var ground: Color = [CORAL, TEAL, SUN, Color("f3b3b8"), Color("6f8fc9")][look % 5]
	for x in COLS:
		for y in ROWS:
			var mark: String = art[y][x]
			var col := ground if mark == "." else (CREAM if mark == "o" else Color("4a3a4a"))
			var a := Vector3(0.05 + x * CELL, HIGH - y * CELL, 0)
			var b := a + Vector3(CELL, 0, 0)
			var c := b + Vector3(0, -CELL, 0)
			var d := a + Vector3(0, -CELL, 0)
			# The batch shader draws the picture smoothly from where each corner is on the cloth.
			# The squares are for icons and the ghost.
			for tri: Array in [[a, b, c], [a, c, d], [a, c, b], [a, d, c]]:
				var from := k.verts.size()
				moves(k, Moves.FLAG, Vector3.ZERO, 0.0, true)
				k.tri(tri[0], tri[1], tri[2], col)
				for i in 3:
					var spot: Vector3 = k.verts[from + i]
					k._moves[(from + i) * 4] = (spot.x - 0.05) / (COLS * CELL)
					k._moves[(from + i) * 4 + 1] = (HIGH - spot.y) / (ROWS * CELL)
					k._moves[(from + i) * 4 + 2] = look


## A fish, a shell, an anchor, a heart and a star.
const FLAGS := [
	["...............", "...............", "....ooooo...o..", "...ooooooo.oo..", "..oxoooooooo...", "..oooooooooo...", "...ooooooo.oo..", "....ooooo...o..", "...............", "..............."],
	["...............", ".....ooooo.....", "...ooxoooxoo...", "..oooxoooxooo..", "..ooooxoxoooo..", "...oooxoxooo...", "....ooooooo....", ".....ooooo.....", "......ooo......", "..............."],
	["...............", "......ooo......", "......o.o......", "......ooo......", "....ooooooo....", ".......o.......", "..o....o....o..", "..oo...o...oo..", "....ooooooo....", "..............."],
	["...............", "...ooo...ooo...", "..ooooo.ooooo..", "..ooooooooooo..", "..ooooooooooo..", "...ooooooooo...", "....ooooooo....", ".....ooooo.....", "......ooo......", "..............."],
	["...............", ".......o.......", "......ooo......", "......ooo......", "..ooooooooooo..", "...ooooooooo...", "....ooooooo....", "....ooo.ooo....", "...oo.....oo...", "..............."],
]


static func _lanterns(k: MeshKit) -> void:
	for one: Array in [[Vector3(-0.22, 0, 0.08), 0.62, 0.17], [Vector3(0.2, 0, 0.1), 0.44, 0.15], [Vector3(0.02, 0, -0.19), 0.3, 0.13]]:
		var at: Vector3 = one[0]
		var h: float = one[1]
		var r: float = one[2]
		still(k)
		k.rod(at, at + Vector3.UP * 0.05, r, r * 1.02, 10, OAK)
		for i in 5:
			var a := TAU * i / 5.0 + h
			var out := Vector3(cos(a), 0, sin(a)) * r * 0.86
			k.rod(at + out + Vector3.UP * 0.04, at + out + Vector3.UP * (h - 0.1), 0.014, 0.014, 5, OAK.lightened(0.05), false)
		k.rod(at + Vector3.UP * (h - 0.11), at + Vector3.UP * (h - 0.05), r * 1.02, r * 0.9, 10, OAK)
		k.rod(at + Vector3.UP * (h - 0.05), at + Vector3.UP * h, r * 0.7, r * 0.3, 10, OAK.lightened(0.12))
		hoop(k, at + Vector3.UP * (h + 0.04), r * 0.4, 0.013, ROPE, Basis(Vector3.RIGHT, PI * 0.5), 9, Color.TRANSPARENT, 4)
		moves(k, Moves.GLOW, at + Vector3.UP * h, 0.0)
		k.blob(at + Vector3.UP * (h * 0.44), Vector3(r * 0.62, h * 0.3, r * 0.62), LIT, 5, 8)


## Two golden halves of a fish tied together at the tail, for the pack and the paw.
static func dried_fish() -> ArrayMesh:
	var k := MeshKit.new()
	for s: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.BACK, 0.2 * s)
		var tone := DeckLife.FISH_TONE.lightened(0.1 if s > 0.0 else 0.0)
		k.blob(turn * Vector3(s * 0.12, -0.1, 0.05 * s), Vector3(0.15, 0.36, 0.07), tone, 6, 10)
		for i in 3:
			k.blob(turn * Vector3(s * 0.12, 0.06 - i * 0.14, 0.05 * s + 0.055), Vector3(0.1, 0.018, 0.02), tone.darkened(0.25), 3, 7)
		k.fin(turn * Vector3(s * 0.12, 0.22, 0.05 * s), turn * Vector3(s * 0.12 - 0.13, 0.44, 0.05 * s), turn * Vector3(s * 0.12 + 0.13, 0.44, 0.05 * s), tone.darkened(0.12))
	hoop(k, Vector3(0, 0.27, 0), 0.075, 0.026, ROPE, Basis(Vector3.RIGHT, PI * 0.5), 10, Color.TRANSPARENT, 5)
	k.rod(Vector3(0, 0.33, 0), Vector3(0, 0.5, 0), 0.016, 0.016, 5, ROPE, false)
	return k.commit()


static func _rug_sample(k: MeshKit) -> void:
	still(k)
	for i in 6:
		soft(k, Vector3(-0.85 + i * 0.34, 0.02, 0), Vector3(0.345, 0.035, 1.4), 0.014, [CORAL, CREAM, TEAL.lightened(0.15)][i % 3])


# ------------------------------------------------------------------ lines between posts

## A line is one metre long along -Z and is stretched to fit, with its sag already in it.
const SAG := 0.2


static func _line_y(t: float) -> float:
	return -sin(PI * t) * SAG


static func _line_rope(k: MeshKit, r := 0.032, col := ROPE) -> void:
	const STEPS := 10
	for i in STEPS:
		var a := float(i) / STEPS
		var b := float(i + 1) / STEPS
		moves(k, Moves.CLOTH, Vector3(0.05, 0, 0) * sin(PI * (a + b) * 0.5), 0.4)
		k.rod(Vector3(0, _line_y(a), -a), Vector3(0, _line_y(b), -b), r, r, 5, col.darkened(0.07 * (i % 2)), false)


## n is how many hang on it, so they keep their shape whatever the length.
static func _line_flags(k: MeshKit, n: int) -> void:
	_line_rope(k, 0.014)
	n = maxi(n, 3)
	var tones := [CORAL, CREAM, TEAL, SUN]
	for i in n:
		var a := (i + 0.08) / n
		var b := (i + 0.92) / n
		var m := (a + b) * 0.5
		var tip := Vector3(0, _line_y(m) - 0.29, -m)
		moves(k, Moves.CLOTH, Vector3.ZERO, i * 0.37, i % 2 == 0)
		var p := Vector3(0, _line_y(a) - 0.01, -a)
		var q := Vector3(0, _line_y(b) - 0.01, -b)
		var flap := Vector3(0.24, 0.05, 0)
		k.tri_to(p, tip, q, p, tip + flap, q, tones[i % 4])
		k.tri_to(p, q, tip, p, q, tip + flap, tones[i % 4].darkened(0.06))


static func _line_lanterns(k: MeshKit, n: int) -> void:
	_line_rope(k, 0.014, BARK.lightened(0.2))
	n = maxi(n, 2)
	for i in n:
		var t := (i + 0.5) / n
		var hook := Vector3(0, _line_y(t), -t)
		var shape := 1.0 / maxf(1.0, n * 0.62)       # the line is stretched: squeeze them back
		moves(k, Moves.HANG, hook, i * 0.31)
		_ball(k, hook + Vector3.DOWN * 0.07, 0.05, 0.03, shape, OAK)
		_ball(k, hook + Vector3.DOWN * 0.31, 0.06, 0.025, shape, OAK)
		moves(k, Moves.GLOW, hook, i * 0.31, i % 2 == 0)
		_ball(k, hook + Vector3.DOWN * 0.19, 0.115, 0.115, shape, [Color("ffc98a"), Color("fff0c8"), Color("ff9f7f")][i % 3])


static func _ball(k: MeshKit, at: Vector3, r: float, tall: float, squeeze: float, col: Color) -> void:
	k.blob(at, Vector3(r, tall, r * squeeze), col, 5, 9)


static func _line_leaves(k: MeshKit, n: int) -> void:
	_line_rope(k, 0.02, LEAF.darkened(0.2))
	n = maxi(n * 2, 6)
	for i in n:
		var t := (i + 0.5) / n
		var at := Vector3(0, _line_y(t), -t)
		var squeeze := 1.0 / maxf(1.0, n * 0.3)
		moves(k, Moves.HANG, at, i * 0.29)
		k.blob(at + Vector3(0.05 * (i % 3 - 1), -0.03 - 0.05 * (i % 2), 0), Vector3(0.1, 0.07, 0.1 * squeeze), LEAF.lightened(0.06 * (i % 3)), 3, 7)
		if i % 3 == 1:
			_ball(k, at + Vector3(0.07, -0.1, 0), 0.055, 0.055, squeeze, [Color("fbf6ea"), CORAL, SUN][i / 3 % 3])


## Little fish that circle under a stocked bait hut.
static func _small_fry(k: MeshKit) -> void:
	for i in 9:
		var a := TAU * i / 9.0
		var r := 1.0 + 0.45 * float((i * 5) % 4) / 3.0
		var at := Vector3(cos(a) * r, -0.35 - 0.22 * (i % 3), sin(a) * r)
		var way := Vector3(-sin(a), 0, cos(a))
		k.parts = true
		k.away = Vector3(0, 0, 0)
		k.part = float(Moves.BELL) + 1.0 + 0.09 * i
		k.blob(at, Vector3(0.05 + absf(way.x) * 0.09, 0.05, 0.05 + absf(way.z) * 0.09), Color("8fc6dd").lightened(0.06 * (i % 3)), 4, 6)
		var tail := at - way * 0.13
		k.fin(tail, tail - way * 0.09 + Vector3.UP * 0.05, tail - way * 0.09 + Vector3.DOWN * 0.05, Color("5b9fc0"))
