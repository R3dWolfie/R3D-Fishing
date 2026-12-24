class_name AfloatLooks
extends RefCounted
## How the Willow dresses up as a restaurant: a striped awning over every part of the deck that has
## no roof, a small one under the eaves where there is one, paper lanterns, a bell and a ladder by
## the way in, and the boats guests come in. All built from which cells have a roof.

const EDGE := WillowModel.DECK_Y + 2.12      # how high the awning is at the sides
const RISE := 0.34                           # and how much higher in the middle
const WIDE := 1.93
const BAND := 0.36
const DROP := 0.13
const EAVE := WillowModel.DECK_Y + Cabin.TALL - 0.09
const EAVE_IN := 1.90
const EAVE_OUT := 2.40
const CREAM := Color("fdeccb")
const CORAL := Color("e98a73")
const PAPER := [Color("ffcf8a"), Color("ffb48c"), Color("fff0c6"), Color("a8dccb")]

static var _cache := {}


# ------------------------------------------------------------------ what gets an awning

## A bit for each cell of the little grid that has no roof of its own, row * COLS + column.
static func shade(cabin: Cabin) -> int:
	var bits := 0
	for y in Cabin.ROWS:
		for x in Cabin.COLS:
			if not cabin.slots.has(Vector3i(x, y, 1)):
				bits |= 1 << (y * Cabin.COLS + x)
	return bits


## Rows in one piece: [first, last, side], side 0 for the whole width, -1 left and 1 right of the middle.
static func _runs(bits: int) -> Array:
	var out: Array = []
	for y in Cabin.ROWS:
		var here := bits >> (y * Cabin.COLS) & 3
		if here == 0:
			continue
		var side := 0 if here == 3 else (-1 if here == 1 else 1)
		if not out.is_empty() and out[-1][1] == y - 1 and out[-1][2] == side:
			out[-1][1] = y
		else:
			out.append([y, y, side])
	return out


static func _top(x: float) -> float:
	return EDGE + RISE * cos(clampf(x / WIDE, -1.0, 1.0) * PI * 0.5)


static func _loose(c: Color, much: float) -> Color:
	return Color(c, 1.0 - much)


## The colour a cloth has besides cream: that of the ship's paint, or coral.
static func dye(ship: Ship) -> Color:
	if ship.paint >= 0 and ship.paint < Items.FLOWERS.size():
		return (Items.LIST[Items.FLOWERS[ship.paint]].flower as Color).lerp(CORAL, 0.12)
	return CORAL


# ------------------------------------------------------------------ the cloth

static func awning(bits: int, col: Color) -> ArrayMesh:
	var key := "awning%d%s" % [bits, col.to_html()]
	if not _cache.has(key):
		var k := MeshKit.new()
		for run: Array in _runs(bits):
			_sheet(k, run, col)
		for y in Cabin.ROWS:
			for x in Cabin.COLS:
				if bits >> (y * Cabin.COLS + x) & 1 == 0:
					_under_eave(k, y, -1.0 if x == 0 else 1.0, col)
		_cache[key] = k.commit()
	return _cache[key]


static func _ends(run: Array) -> Vector2:
	return Vector2(Cabin.FRONT + Cabin.CELL * run[0] - (0.17 if run[0] == 0 else -0.02), Cabin.FRONT + Cabin.CELL * (run[1] + 1) + (0.12 if run[1] == Cabin.ROWS - 1 else -0.02))


static func _sheet(k: MeshKit, run: Array, col: Color) -> void:
	var z := _ends(run)
	var from := -WIDE if run[2] <= 0 else 0.0
	var to := WIDE if run[2] >= 0 else 0.0
	var bands := maxi(2, roundi((z.y - z.x) / BAND))
	var deep := (z.y - z.x) / bands
	var across := 12 if run[2] == 0 else 6
	var at := func(i: int, j: float) -> Vector3:
		var x := lerpf(from, to, float(i) / across)
		# It hangs a little between its poles.
		return Vector3(x, _top(x) - 0.035 * sin(PI * fposmod(j / bands, 1.0)) * absf(x / WIDE), z.x + deep * j)
	for j in bands:
		var c: Color = CREAM if j % 2 else col
		for i in across:
			var soft := 0.12 * sin(PI * (i + 0.5) / across)
			var p: Array = [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			k.quad_out(p[0], p[1], p[2], p[3], _loose(c, soft), Vector3((p[0].x + p[1].x) * 0.5, 0.0, z.x))
			var low := Vector3.DOWN * 0.018
			k.quad_out(p[0] + low, p[1] + low, p[2] + low, p[3] + low, _loose(c.darkened(0.10), soft), Vector3((p[0].x + p[1].x) * 0.5, 9.0, z.x))
		for side: float in ([-1.0, 1.0] if run[2] == 0 else [float(run[2])]):
			_scallop(k, Vector3(side * WIDE, EDGE, z.x + deep * (j + 0.5)), Vector3(0, 0, 1), Vector3(side, 0, 0), deep, c)
	for end: Array in [[z.x, Vector3.FORWARD, run[0] == 0 or true], [z.y, Vector3.BACK, true]]:
		var many := 10 if run[2] == 0 else 5
		for i in many:
			var x := lerpf(from, to, (i + 0.5) / many)
			var wide := (to - from) / many
			var slope := (_top(x + wide * 0.5) - _top(x - wide * 0.5)) / wide
			_scallop(k, Vector3(x, _top(x), end[0]), Vector3(1, slope, 0), end[1], wide, CREAM if i % 2 else col)
	# A fat round hem along the sides.
	for side: float in ([-1.0, 1.0] if run[2] == 0 else [float(run[2])]):
		k.rod(Vector3(side * WIDE, EDGE + 0.004, z.x), Vector3(side * WIDE, EDGE + 0.004, z.y), 0.026, 0.026, 7, CREAM)


## One round tongue of cloth hanging from an edge.
static func _scallop(k: MeshKit, at: Vector3, along: Vector3, out: Vector3, wide: float, c: Color) -> void:
	var half := along * wide * 0.5
	var low: Array[Vector3] = [at - half]
	for i in 9:
		var a := PI * i / 8.0
		low.append(at - half * cos(a) - Vector3.UP * (DROP * 0.55 + DROP * sin(a)) + out * (0.035 + 0.035 * sin(a)))
	low.append(at + half)
	for i in low.size() - 1:
		for face: float in [1.0, -1.0]:
			var shift := out * 0.006 * face
			var tone := c if face > 0.0 else c.darkened(0.10)
			var n := k.verts.size()
			k.tri_out(at + shift, low[i] + shift, low[i + 1] + shift, _loose(tone, 0.55), at - out * face)
			# The foot of it flutters, the hem doesn't.
			for v in range(n, k.verts.size()):
				k.cols[v] = _loose(tone, clampf((at.y - k.verts[v].y) / (DROP * 1.5), 0.0, 1.0))


## Over the side of a cell with a roof: a short slope with scallops, like over a shop window.
static func _under_eave(k: MeshKit, row: int, side: float, col: Color) -> void:
	var from := Cabin.FRONT + Cabin.CELL * row
	var deep := Cabin.CELL / 5.0
	for j in 5:
		var c: Color = CREAM if (j + row * 5) % 2 else col
		var a := from + deep * j
		var p := [Vector3(side * EAVE_IN, EAVE, a), Vector3(side * EAVE_IN, EAVE, a + deep), Vector3(side * EAVE_OUT, EAVE - 0.27, a + deep), Vector3(side * EAVE_OUT, EAVE - 0.27, a)]
		k.quad_out(p[0], p[1], p[2], p[3], _loose(c, 0.10), Vector3(side, 0.0, a))
		var low := Vector3(0, -0.018, 0)
		k.quad_out(p[0] + low, p[1] + low, p[2] + low, p[3] + low, _loose(c.darkened(0.10), 0.10), Vector3(side * 3.0, 9.0, a))
		_scallop(k, Vector3(side * EAVE_OUT, EAVE - 0.27, a + deep * 0.5), Vector3(0, 0, 1), Vector3(side, 0, 0), deep, c)


# ------------------------------------------------------------------ poles, bell, ladder

## The poles and the hems along both sides: [from, to, how thick]. Fairy lights hang on them too.
static func poles(bits: int) -> Array:
	var out: Array = []
	for run: Array in _runs(bits):
		var rows: Array = [run[0], run[1] + 1]
		if run[1] - run[0] >= 2:
			rows.append(run[0] + 1)
			rows.append(run[1])
		var ends := _ends(run)
		for side: float in ([-1.0, 1.0] if run[2] == 0 else [float(run[2])]):
			for row: int in rows:
				var z := clampf(Cabin.FRONT + Cabin.CELL * row, Cabin.FRONT + 0.02, WillowModel.STERN - 0.10)
				out.append([Vector3(side * minf(1.86, WillowModel.inner(z) - 0.05), WillowModel.DECK_Y, z), Vector3(side * 1.88, EDGE - 0.02, z), 0.038])
			out.append([Vector3(side * WIDE, EDGE + 0.004, ends.x), Vector3(side * WIDE, EDGE + 0.004, ends.y), 0.026])
	return out


## Everything of wood, brass and rope. `gates` are the ways over the side, see CafeDeck.
static func frame(bits: int, gates: Array) -> ArrayMesh:
	var k := MeshKit.new()
	for pole: Array in poles(bits):
		var foot: Vector3 = pole[0]
		var top: Vector3 = pole[1]
		if absf(top.y - foot.y) < 0.5:
			continue                                   # the hem, that's part of the cloth
		k.rod(foot, top, 0.042, 0.034, 9, WillowModel.HONEY)
		k.blob(foot + Vector3.UP * 0.03, Vector3(0.075, 0.05, 0.075), WillowModel.DARK, 5, 10)
		k.blob(top + Vector3.UP * 0.065, Vector3(0.062, 0.062, 0.062), WillowModel.BRASS, 6, 10)
	for gate: Dictionary in gates:
		if gate.id != "bow":
			_ladder(k, -1.0 if gate.id == "left" else 1.0, gate.land.z)
	return k.commit()


## Three round rungs on two ropes, over the rail and down to the water.
static func _ladder(k: MeshKit, side: float, z: float) -> void:
	var hull := WillowModel.half(z)
	var top := WillowModel.edge_height(z)
	var down: Array[Vector3] = [Vector3(hull - 0.20, top - 0.02, 0), Vector3(hull - 0.08, top + 0.10, 0), Vector3(hull + 0.05, top + 0.07, 0), Vector3(hull + 0.13, top - 0.12, 0), Vector3(hull + 0.17, 0.30, 0), Vector3(hull + 0.15, -0.02, 0)]
	for edge: float in [-0.22, 0.22]:
		for i in down.size() - 1:
			k.rod(Vector3(side * down[i].x, down[i].y, z + edge), Vector3(side * down[i + 1].x, down[i + 1].y, z + edge), 0.021, 0.021, 6, WillowModel.CREAM, false)
			k.blob(Vector3(side * down[i + 1].x, down[i + 1].y, z + edge), Vector3.ONE * 0.022, WillowModel.CREAM, 3, 6)
	for i in 3:
		var y := 0.56 - 0.23 * i
		var x := side * (hull + 0.165)
		k.rod(Vector3(x, y, z - 0.29), Vector3(x, y, z + 0.29), 0.036, 0.036, 9, WillowModel.HONEY)
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(x, y, z + s * 0.29), Vector3.ONE * 0.043, WillowModel.HONEY.lightened(0.15), 5, 8)


## The bell over the way in, hanging from its own hook. It swings when somebody comes aboard.
static func bell() -> ArrayMesh:
	if not _cache.has("bell"):
		var k := MeshKit.new()
		k.rod(Vector3(0, 0, 0), Vector3(0, -0.20, 0), 0.012, 0.012, 6, WillowModel.CREAM)
		KitchenLooks.profile(k, Vector3(0, -0.34, 0), [Vector2(0.118, -0.075), Vector2(0.104, -0.045), Vector2(0.078, 0.035), Vector2(0.050, 0.095), Vector2(0.001, 0.125)], CafeLooks.GOLD, 1.0, 18)
		Homely._hoop(k, Vector3(0, -0.41, 0), 0.114, 0.012, CafeLooks.GOLD.darkened(0.12), Basis.IDENTITY, 18)
		k.blob(Vector3(0, -0.42, 0), Vector3.ONE * 0.032, WillowModel.DARK, 5, 9)
		k.rod(Vector3(0, -0.44, 0), Vector3(0, -0.58, 0), 0.007, 0.007, 5, WillowModel.CREAM)
		k.blob(Vector3(0, -0.60, 0), Vector3(0.022, 0.035, 0.022), CORAL, 5, 8)
		_cache["bell"] = k.commit()
	return _cache["bell"]


static func bell_at(bits: int, gate: Dictionary) -> Vector3:
	var side := -1.0 if gate.id == "left" else 1.0
	var z: float = gate.land.z + 0.52
	var row := clampi(floori((z - Cabin.FRONT) / Cabin.CELL), 0, Cabin.ROWS - 1)
	var open := bits >> (row * Cabin.COLS + (0 if side < 0.0 else 1)) & 1 == 1
	return Vector3(side * (1.86 if open else EAVE_IN + 0.05), EDGE - 0.03 if open else EAVE - 0.06, z)


# ------------------------------------------------------------------ lanterns

## Where the big paper lanterns hang, in the ship's space.
static func lanterns(bits: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for y in Cabin.ROWS:
		for x in Cabin.COLS:
			var side := -1.0 if x == 0 else 1.0
			var open := bits >> (y * Cabin.COLS + x) & 1 == 1
			out.append(Vector3(side * (1.80 if open else EAVE_OUT - 0.05), (EDGE if open else EAVE - 0.27) - 0.33, Cabin.FRONT + Cabin.CELL * (y + 0.5) + (0.0 if open else 0.12)))
	out.append(Vector3(0.0, WillowModel.LAMP.y + 0.28, -3.12))
	return out


## Bulbs on strings between them and the lanterns: [wood and wire, what glows].
static func lamps(bits: int) -> Array:
	var key := "lamps%d" % bits
	if _cache.has(key):
		return _cache[key]
	var wire := Soft.new()
	var glow := Soft.new()
	var hung := lanterns(bits)
	for i in hung.size():
		var at := hung[i]
		var tone: Color = PAPER[i % 4]
		tone.a = fposmod(i * 0.618, 1.0)
		glow.ball(at, Vector3(0.125, 0.112, 0.125), tone, Basis.IDENTITY, 9)
		for y: float in [-0.050, 0.0, 0.050]:
			var r := 0.127 * sqrt(1.0 - pow(y / 0.114, 2.0))
			wire.ring(at + Vector3.UP * y, Vector2(r, r), 0.004, CORAL, Basis.IDENTITY, 1.0)
		wire.limb(at + Vector3.UP * 0.095, at + Vector3.UP * 0.135, 0.046, 0.030, WillowModel.DARK, true, 9)
		wire.limb(at + Vector3.UP * 0.13, at + Vector3.UP * (0.31 if i < hung.size() - 1 else 0.17), 0.007, 0.007, WillowModel.CREAM, false, 5)
		wire.limb(at - Vector3.UP * 0.10, at - Vector3.UP * 0.20, 0.016, 0.028, CORAL, true, 8)
	# Bulbs from the awning to the lantern post at the bow, over the porch.
	var front := bits & 3
	for side: float in [-1.0, 1.0]:
		var from := Vector3(side * 1.72, (EDGE if front >> (0 if side < 0.0 else 1) & 1 else EAVE) - 0.02, Cabin.FRONT - 0.16)
		_string(wire, glow, from, Vector3(side * 0.03, WillowModel.LAMP.y + 0.33, WillowModel.LAMP.z + 0.02))
	_cache[key] = [wire.commit(), glow.commit()]
	return _cache[key]


static func _string(wire: Soft, glow: Soft, from: Vector3, to: Vector3) -> void:
	for part: Array in [[wire, func(s: Soft) -> void: FairyLights.wire(s, to - from)], [glow, func(s: Soft) -> void: FairyLights.lights(s, to - from, 0)]]:
		var s := Soft.new()
		(part[1] as Callable).call(s)
		var into: Soft = part[0]
		for v in s.verts:
			into.verts.append(v + from)
		into.norms.append_array(s.norms)
		into.cols.append_array(s.cols)


# ------------------------------------------------------------------ boats

## A rope one metre long. It's stretched to where it goes and sags by itself.
static func cord() -> ArrayMesh:
	if not _cache.has("cord"):
		var k := MeshKit.new()
		for i in 8:
			k.rod(Vector3.FORWARD * i / 8.0, Vector3.FORWARD * (i + 1) / 8.0, 0.017, 0.017, 5, ShipDock.ROPE, false)
		_cache["cord"] = k.commit()
	return _cache["cord"]


## A lamp on a stick at the stern of a rowing boat, for the way home in the dark.
static func boat_lamp() -> ArrayMesh:
	if not _cache.has("boat_lamp"):
		var s := Soft.new()
		var tone := Color("ffcf87")
		tone.a = 0.4
		s.ball(Vector3(0, 1.12, 1.30), Vector3(0.085, 0.095, 0.085), tone, Basis.IDENTITY, 8)
		_cache["boat_lamp"] = s.commit()
	return _cache["boat_lamp"]


static func boat_lamp_stick() -> ArrayMesh:
	if not _cache.has("boat_stick"):
		var k := MeshKit.new()
		k.rod(Vector3(0, 0.45, 1.42), Vector3(0, 1.32, 1.42), 0.026, 0.020, 7, WillowModel.HONEY)
		k.rod(Vector3(0, 1.31, 1.42), Vector3(0, 1.29, 1.29), 0.017, 0.014, 6, WillowModel.HONEY)
		k.rod(Vector3(0, 1.29, 1.30), Vector3(0, 1.20, 1.30), 0.008, 0.008, 5, WillowModel.DARK)
		k.blob(Vector3(0, 1.215, 1.30), Vector3(0.045, 0.022, 0.045), WillowModel.DARK, 4, 8)
		_cache["boat_stick"] = k.commit()
	return _cache["boat_stick"]
