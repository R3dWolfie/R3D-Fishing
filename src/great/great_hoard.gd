class_name GreatHoard
## What people have lost at sea and she has carried home: laid out in a row, all the same way round, with the same
## gap between them, and one place left free. Each is in there once in a world.

const WOOD := Color("9a6a45")
const DARK := Color("4a3b34")
const IRON := Color("3f4a52")
const CREAM := Color("efe3c8")
const RED := Color("c8452f")
const TEAL := Color("4f8f97")
const GOLD := Color("d9a441")
const WEED := Color("5e8a3c")
const PINK := Color("e7a0a0")

## In the order they lie there, biggest last.
const ALL := ["shoe", "umbrellas", "tub", "clock", "piano", "door", "lamp", "buoy", "boots"]

## So wide each of them is in the row, in metres.
const WIDE := {"shoe": 0.5, "umbrellas": 2.5, "tub": 1.4, "clock": 0.8, "piano": 1.8, "door": 1.7, "lamp": 1.3, "buoy": 2.5, "boots": 1.9}
const SOLID := {
	"tub": [[Vector3(0, 0.45, 0), Vector3(1.1, 0.9, 2.0)]],
	"clock": [[Vector3(0, 1.2, 0), Vector3(0.7, 2.4, 0.45)]],
	"piano": [[Vector3(0, 0.72, 0.1), Vector3(1.6, 1.44, 0.7)]],
	"door": [[Vector3(0, 1.15, 0), Vector3(1.3, 2.3, 0.2)]],
	"lamp": [[Vector3(0, 1.6, 0), Vector3(0.35, 3.2, 0.35)]],
	"buoy": [[Vector3(0, 0.62, 0), Vector3(2.0, 1.24, 2.0)]],
	"boots": [[Vector3(0, 0.5, 0), Vector3(1.6, 1.0, 3.9)]],
	"umbrellas": [],
}
const PIECE := "lost_"               # what they're called once they're ours: lost_tub
## Put up at home: what they're called, how big they are, and what to say about them.
const PIECES := {
	"shoe": {"name": "One small shoe", "size": Vector3(0.3, 0.25, 0.4), "small": true, "about": "Only the left one"},
	"umbrellas": {"name": "Three umbrellas", "size": Vector3(2.4, 1.2, 1.9), "about": "The wrong way up. Somebody lives in the yellow one"},
	"tub": {"name": "Bathtub", "size": Vector3(1.3, 1.2, 2.3), "seat": 0.62, "about": "Still full. The duck comes with it"},
	"clock": {"name": "Tall old clock", "size": Vector3(0.8, 2.6, 0.55), "about": "Right twice a day. A fish has moved in"},
	"piano": {"name": "Piano", "size": Vector3(1.75, 1.7, 1.1), "about": "Four keys are missing, and it's better for it"},
	"door": {"name": "A door", "size": Vector3(2.0, 2.4, 1.2), "about": "There's light under it. Nobody answers"},
	"lamp": {"name": "Street lamp", "size": Vector3(1.6, 4.0, 0.8), "about": "From some town. The sock isn't dry yet"},
	"boots": {"name": "Boat full of boots", "size": Vector3(2.0, 1.4, 4.2), "about": "Twenty-six, and no two of them match"},
}

static var _made := {}


static func ours(kind: String) -> bool:
	return kind.begins_with(PIECE) and PIECES.has(kind.trim_prefix(PIECE))


static func pieces() -> Dictionary:
	var out := {}
	for what: String in PIECES:
		var row: Dictionary = PIECES[what].duplicate()
		row.merge({"slot": "free", "cost": {PIECE + what: 1}})
		out[PIECE + what] = row
	return out


## For Items: whoever has one in the paw can put it up.
static func install(list: Dictionary) -> void:
	for what: String in PIECES:
		list[PIECE + what] = {"name": PIECES[what].name, "place": PIECE + what, "about": PIECES[what].about}


static func build(k: MeshKit, kind: String) -> bool:
	if not ours(kind):
		return false
	model(kind.trim_prefix(PIECE)).free()
	var s: Soft = _shapes[kind.trim_prefix(PIECE)]
	k.verts.append_array(s.verts)
	k.norms.append_array(s.norms)
	k.cols.append_array(s.cols)
	return true


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var what := p.kind.trim_prefix(PIECE)
	for part: Array in SOLID.get(what, []):
		base._block(body, part[0], part[1])
	if not Net.dedicated:
		var mi := model(what)
		Settings.draw_until(mi, 200.0)
		root.add_child(mi)


static var _shapes := {}


static func model(what: String) -> Node3D:
	if what == "buoy":
		var b := GreatThings.model(GreatThings.BUOY)
		return b
	if not _made.has(what):
		var k := Soft.new()
		match what:
			"shoe": _shoe(k)
			"umbrellas": _umbrellas(k)
			"tub": _tub(k)
			"clock": _clock(k)
			"piano": _piano(k)
			"door": _door(k)
			"lamp": _lamp(k)
			"boots": _boots(k)
		_shapes[what] = k
		_made[what] = k.commit()
	var mi := MeshInstance3D.new()
	mi.name = what.capitalize()
	mi.mesh = _made[what]
	mi.material_override = Critter.felt()
	for row: Array in _glows(what):
		var glow := Soft.new()
		glow.ball(row[0], row[1], row[2])
		var g := MeshInstance3D.new()
		g.mesh = glow.commit()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = (row[2] as Color) * 1.5
		g.material_override = mat
		mi.add_child(g)
		if row.size() > 3:
			var l := OmniLight3D.new()
			l.light_color = row[2]
			l.light_energy = row[3]
			l.omni_range = 7.0
			l.position = row[0]
			mi.add_child(l)
	return mi


static func _glows(what: String) -> Array:
	match what:
		"lamp": return [[Vector3(0.98, 3.36, 0), Vector3(0.17, 0.20, 0.17), Color("ffdf9a"), 2.6]]
		"door": return [[Vector3(0, 0.055, -0.02), Vector3(0.42, 0.012, 0.03), Color("ffc46a")], [Vector3(-0.30, 1.08, -0.075), Vector3(0.020, 0.030, 0.012), Color("ffc46a")]]
		"piano": return [[Vector3(-0.62, 1.62, 0.02), Vector3(0.022, 0.042, 0.022), Color("ffd28a"), 0.7]]
	return []


static func _profile(k: Soft, at: Vector3, cuts: Array, paint: Callable, sides := 22) -> void:
	var rows: Array = []
	for cut: Array in cuts:
		var line: Array[Vector3] = []
		for i in sides:
			line.append(at + Vector3(cos(TAU * i / sides) * float(cut[1]), cut[0], sin(TAU * i / sides) * float(cut[1])))
		rows.append(line)
	k.sheet(rows, paint, at + Vector3(0, float(cuts[0][0]) * 0.5 + float(cuts[-1][0]) * 0.5, 0))


## One single small shoe. It lies there like all the rest.
static func _shoe(k: Soft) -> void:
	k.ball(Vector3(0, 0.055, -0.07), Vector3(0.062, 0.055, 0.105), RED)
	k.ball(Vector3(0, 0.080, 0.045), Vector3(0.056, 0.080, 0.070), RED)
	k.ball(Vector3(0, 0.012, -0.02), Vector3(0.072, 0.016, 0.165), CREAM)
	k.ring(Vector3(0, 0.150, 0.045), Vector2(0.045, 0.055), 0.014, CREAM)
	for i in 3:
		k.limb(Vector3(-0.035, 0.105 - 0.012 * i, -0.02 - 0.035 * i), Vector3(0.035, 0.105 - 0.012 * i, -0.02 - 0.035 * i), 0.007, 0.007, CREAM)


## Three of them, open, the wrong way up. One has kept some water, and somebody lives in it.
static func _umbrellas(k: Soft) -> void:
	var cols := [[RED, CREAM], [TEAL, TEAL.lightened(0.25)], [GOLD, GOLD.lightened(0.2)]]
	for u in 3:
		var at := Vector3([-0.75, 0.55, -0.05][u], 0, [0.15, 0.32, -0.62][u])
		var lean := Basis(Vector3(0.6, 0, [1.0, -0.5, 0.2][u]).normalized(), [0.30, 0.24, 0.10][u])
		var rows: Array = []
		for j in 7:
			var r := j / 6.0
			var line: Array[Vector3] = []
			for i in 32:
				var a := TAU * i / 32.0
				var far := r * 0.62 * (1.0 - 0.07 * r * (0.5 - 0.5 * cos(a * 8.0)))
				line.append(at + lean * Vector3(cos(a) * far, 0.05 + 0.30 * r * r, sin(a) * far))
			rows.append(line)
		k.sheet(rows, func(_i: int, j: int) -> Color: return cols[u][(j / 4) % 2], at + lean * Vector3(0, 0.6, 0), true, true)
		k.limb(at + lean * Vector3(0, 0.03, 0), at + lean * Vector3(0, 0.98, 0), 0.014, 0.014, DARK)
		k.chain([at + lean * Vector3(0, 0.98, 0), at + lean * Vector3(0.02, 1.06, 0), at + lean * Vector3(0.09, 1.08, 0), at + lean * Vector3(0.12, 1.01, 0)], [0.020, 0.022, 0.022, 0.020], func(_i: int) -> Color: return WOOD)
		k.limb(at + lean * Vector3(0, 0.04, 0), at + lean * Vector3(0, -0.06, 0), 0.012, 0.006, DARK)
	# In the yellow one there's water, and a small crab with its claws on the rim.
	k.ball(Vector3(-0.05, 0.205, -0.62), Vector3(0.44, 0.020, 0.44), Color("79b9c4"))
	k.ball(Vector3(0.22, 0.33, -0.50), Vector3(0.085, 0.060, 0.070), Color("e2713f"))
	for s: float in [-1.0, 1.0]:
		k.ball(Vector3(0.22 + s * 0.045, 0.415, -0.47), Vector3(0.017, 0.022, 0.017), DARK.darkened(0.4))
		k.ball(Vector3(0.22 + s * 0.13, 0.36, -0.44), Vector3(0.042, 0.032, 0.036), Color("e2713f").lightened(0.1))


## Still full, with a duck in it.
static func _tub(k: Soft) -> void:
	var rows: Array = []
	for cut: Array in [[0.18, 0.30, 0.62], [0.22, 0.42, 0.80], [0.45, 0.50, 0.92], [0.78, 0.56, 1.02], [0.80, 0.60, 1.06], [0.77, 0.52, 0.98], [0.70, 0.49, 0.94]]:
		var line: Array[Vector3] = []
		for i in 30:
			var a := TAU * i / 30.0
			line.append(Vector3(cos(a) * float(cut[1]), float(cut[0]) + 0.07 * maxf(sin(a), 0.0) * float(cut[0]), sin(a) * float(cut[2])))
		rows.append(line)
	k.sheet(rows, func(i: int, j: int) -> Color: return (CREAM if i > 2 else CREAM.darkened(0.05)).lerp(Color("a8643f"), 0.35 * float((i * 5 + j * 3) % 19 == 0)), Vector3(0, 0.5, 0), true, true)
	k.ring(Vector3(0, 0.80, 0), Vector2(0.585, 1.045), 0.040, CREAM.lightened(0.05))
	k.ball(Vector3(0, 0.665, 0), Vector3(0.51, 0.030, 0.95), Color("86c3cf"))
	for x: float in [-0.36, 0.36]:
		for z: float in [-0.62, 0.62]:
			k.chain([Vector3(x, 0.26, z), Vector3(x * 1.22, 0.14, z * 1.05), Vector3(x * 1.12, 0.03, z * 1.10)], [0.055, 0.045, 0.060], func(_i: int) -> Color: return GOLD)
	k.chain([Vector3(0, 0.80, 1.06), Vector3(0, 1.08, 1.06), Vector3(0, 1.14, 0.94), Vector3(0, 1.06, 0.84)], [0.034, 0.030, 0.030, 0.026], func(_i: int) -> Color: return GOLD)
	for x: float in [-0.13, 0.13]:
		k.limb(Vector3(x, 0.84, 1.06), Vector3(x, 0.95, 1.06), 0.020, 0.020, GOLD)
		k.ball(Vector3(x, 0.96, 1.06), Vector3(0.050, 0.018, 0.018), CREAM)
	# The duck
	k.ball(Vector3(0.08, 0.745, -0.18), Vector3(0.115, 0.080, 0.145), Color("f4c63a"))
	k.ball(Vector3(0.08, 0.875, -0.27), Vector3(0.080, 0.078, 0.080), Color("f4c63a"))
	k.ball(Vector3(0.08, 0.862, -0.355), Vector3(0.036, 0.016, 0.036), Color("e8802f"))
	for s: float in [-1.0, 1.0]:
		k.ball(Vector3(0.08 + s * 0.042, 0.892, -0.330), Vector3(0.013, 0.016, 0.012), DARK.darkened(0.4))
	# And a line of bubbles that never went away
	for i in 11:
		var a := i * 2.4
		k.ball(Vector3(cos(a) * 0.30 - 0.08, 0.70, 0.42 + sin(a) * 0.30), Vector3.ONE * (0.045 + 0.03 * (i % 3)), Color("f6f2ea"))


## A grandfather clock. It's right twice a day, and a fish has moved in where the pendulum was.
static func _clock(k: Soft) -> void:
	k.box(Vector3(0, 0.16, 0), Vector3(0.70, 0.32, 0.44), WOOD.darkened(0.15))
	k.box(Vector3(0, 1.02, 0), Vector3(0.52, 1.42, 0.34), WOOD)
	k.box(Vector3(0, 1.98, 0), Vector3(0.68, 0.62, 0.42), WOOD.darkened(0.08))
	k.box(Vector3(0, 0.36, 0), Vector3(0.76, 0.07, 0.50), WOOD.lightened(0.08))
	k.box(Vector3(0, 1.70, 0), Vector3(0.74, 0.07, 0.48), WOOD.lightened(0.08))
	k.ball(Vector3(0, 2.30, 0), Vector3(0.36, 0.16, 0.20), WOOD.darkened(0.08))
	k.ball(Vector3(0, 2.50, 0), Vector3(0.06, 0.08, 0.06), GOLD)
	k.box(Vector3(0, 1.02, -0.165), Vector3(0.34, 1.12, 0.03), Color("2d4d5a"))
	k.ring(Vector3(0, 1.98, -0.215), Vector2(0.225, 0.225), 0.028, GOLD, Basis(Vector3.RIGHT, PI / 2))
	k.ball(Vector3(0, 1.98, -0.205), Vector3(0.215, 0.215, 0.020), CREAM)
	for i in 12:
		var a := TAU * i / 12.0
		k.ball(Vector3(sin(a) * 0.175, 1.98 + cos(a) * 0.175, -0.226), Vector3(0.012, 0.012, 0.006), DARK)
	k.limb(Vector3(0, 1.98, -0.232), Vector3(0.10, 2.05, -0.232), 0.012, 0.006, DARK)
	k.limb(Vector3(0, 1.98, -0.236), Vector3(-0.03, 1.83, -0.236), 0.009, 0.005, DARK)
	# Whoever lives there: round, orange, and looking out.
	k.ball(Vector3(0.02, 1.05, -0.195), Vector3(0.110, 0.085, 0.030), Color("ef8b3a"))
	k.drop(Vector3(-0.08, 1.05, -0.195), Vector3(-0.185, 1.10, -0.195), 0.075, 0.020, Color("ef8b3a").darkened(0.1))
	k.ball(Vector3(0.075, 1.075, -0.222), Vector3(0.020, 0.022, 0.010), CREAM)
	k.ball(Vector3(0.080, 1.075, -0.231), Vector3(0.010, 0.012, 0.006), DARK.darkened(0.4))
	for i in 3:
		k.ball(Vector3(0.12 + 0.015 * i, 1.20 + 0.10 * i, -0.19), Vector3.ONE * (0.013 + 0.004 * i), Color("bfe2e6"))
	k.chain([Vector3(-0.36, 2.02, -0.10), Vector3(-0.42, 1.70, -0.14), Vector3(-0.36, 1.35, -0.18), Vector3(-0.41, 1.05, -0.15)], [0.035, 0.055, 0.050, 0.02], func(_i: int) -> Color: return WEED)


## Some keys are gone, the lid is open, a candle still burns on it, and barnacles have the best seats.
static func _piano(k: Soft) -> void:
	var body := Color("6a3f35")
	k.box(Vector3(0, 0.74, 0.16), Vector3(1.56, 1.22, 0.42), body)
	k.box(Vector3(0, 1.38, 0.16), Vector3(1.66, 0.07, 0.52), body.lightened(0.10))
	k.box(Vector3(0, 0.67, -0.24), Vector3(1.56, 0.13, 0.46), body.lightened(0.04))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 0.76, 0.76, -0.24), Vector3(0.09, 0.22, 0.48), body.lightened(0.10))
		k.limb(Vector3(s * 0.70, 0.60, -0.40), Vector3(s * 0.70, 0.04, -0.40), 0.055, 0.040, body.lightened(0.10))
		k.ball(Vector3(s * 0.70, 0.035, -0.40), Vector3(0.06, 0.035, 0.06), GOLD)
	for i in 21:
		if i in [4, 9, 10, 16]:
			continue
		var x := -0.68 + i * 0.068
		k.box(Vector3(x, 0.755 - (0.018 if i == 13 else 0.0), -0.28), Vector3(0.060, 0.045, 0.32), CREAM)
	for i in 20:
		if i % 7 in [2, 6] or i in [4, 9, 16]:
			continue
		k.box(Vector3(-0.646 + i * 0.068, 0.795, -0.20), Vector3(0.034, 0.045, 0.19), DARK.darkened(0.35))
	k.box(Vector3(0, 1.08, -0.07), Vector3(0.62, 0.36, 0.03), body.lightened(0.14), Basis(Vector3.RIGHT, 0.22))
	k.box(Vector3(-0.13, 1.10, -0.095), Vector3(0.24, 0.31, 0.012), CREAM, Basis(Vector3.RIGHT, 0.22) * Basis(Vector3.BACK, 0.06))
	k.box(Vector3(0.14, 1.09, -0.095), Vector3(0.24, 0.31, 0.012), CREAM.darkened(0.06), Basis(Vector3.RIGHT, 0.22) * Basis(Vector3.BACK, -0.05))
	k.limb(Vector3(-0.62, 1.42, 0.02), Vector3(-0.62, 1.575, 0.02), 0.036, 0.034, CREAM)
	k.ball(Vector3(-0.62, 1.425, 0.02), Vector3(0.09, 0.018, 0.09), GOLD)
	# A starfish on the keys, as if it was about to begin.
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		k.limb(Vector3(0.36, 0.800, -0.30), Vector3(0.36 + cos(a) * 0.115, 0.790, -0.30 + sin(a) * 0.115), 0.034, 0.013, Color("e8804f"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 16:
		k.ball(Vector3(rng.randf_range(0.30, 0.80), 1.43 + rng.randf() * 0.03, rng.randf_range(0.0, 0.34)), Vector3.ONE * rng.randf_range(0.024, 0.055), Color("d9d2bd").darkened(rng.randf() * 0.2), Basis.IDENTITY, 4)
	k.chain([Vector3(0.82, 1.40, 0.10), Vector3(0.88, 1.10, 0.06), Vector3(0.84, 0.80, 0.08), Vector3(0.90, 0.55, 0.02)], [0.035, 0.06, 0.055, 0.02], func(_i: int) -> Color: return WEED)


## A door without a house: shut, with a mat before it. There's light under it.
static func _door(k: Soft) -> void:
	var green := Color("4c7f73")
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 0.56, 1.10, 0), Vector3(0.12, 2.20, 0.18), CREAM.darkened(0.08))
	k.box(Vector3(0, 2.24, 0), Vector3(1.30, 0.14, 0.22), CREAM.darkened(0.04))
	k.box(Vector3(0, 1.12, 0), Vector3(1.0, 2.10, 0.09), green)
	for y: float in [0.55, 1.45]:
		for x: float in [-0.235, 0.235]:
			k.box(Vector3(x, y, -0.05), Vector3(0.34, 0.62, 0.03), green.lightened(0.10))
	k.ball(Vector3(-0.41, 1.04, -0.10), Vector3(0.045, 0.045, 0.045), GOLD)
	# The knocker is a small fish that bites its ring.
	k.ball(Vector3(0, 1.80, -0.075), Vector3(0.060, 0.075, 0.035), GOLD)
	k.ring(Vector3(0, 1.71, -0.095), Vector2(0.060, 0.060), 0.013, GOLD, Basis(Vector3.RIGHT, PI / 2))
	k.box(Vector3(0, 0.02, -0.62), Vector3(0.92, 0.035, 0.52), Color("a8643f"))
	k.heart(Vector3(0, 0.045, -0.62), 0.11, CREAM, Basis(Vector3.RIGHT, -PI / 2))
	# Somebody has even put their boots beside it.
	for s: float in [0.0, 0.17]:
		k.limb(Vector3(0.76 + s, 0.06, -0.38), Vector3(0.76 + s, 0.32, -0.36), 0.060, 0.066, GOLD)
		k.ball(Vector3(0.76 + s, 0.055, -0.45), Vector3(0.062, 0.055, 0.115), GOLD)


## A street lamp from some town, a little bent, still lit. Somebody's washing hangs on it.
static func _lamp(k: Soft) -> void:
	_profile(k, Vector3.ZERO, [[0.0, 0.30], [0.10, 0.30], [0.16, 0.20], [0.42, 0.13], [0.50, 0.15], [0.56, 0.09]], func(_i: int, _j: int) -> Color: return IRON)
	k.chain([Vector3(0, 0.5, 0), Vector3(0.02, 1.5, 0), Vector3(0.10, 2.6, 0), Vector3(0.28, 3.4, 0), Vector3(0.60, 3.80, 0), Vector3(0.92, 3.78, 0), Vector3(0.98, 3.62, 0)], [0.075, 0.066, 0.060, 0.054, 0.048, 0.044, 0.044], func(_i: int) -> Color: return IRON)
	k.ring(Vector3(0.03, 1.6, 0), Vector2(0.085, 0.085), 0.025, IRON.lightened(0.12))
	_profile(k, Vector3(0.98, 0, 0), [[3.62, 0.05], [3.60, 0.20], [3.52, 0.30], [3.50, 0.30]], func(_i: int, _j: int) -> Color: return IRON.lightened(0.05), 18)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		k.limb(Vector3(0.98 + cos(a) * 0.24, 3.52, sin(a) * 0.24), Vector3(0.98 + cos(a) * 0.15, 3.14, sin(a) * 0.15), 0.014, 0.014, IRON)
	k.ball(Vector3(0.98, 3.13, 0), Vector3(0.17, 0.035, 0.17), IRON)
	# One striped sock, hung up to dry a long time ago.
	for i in 5:
		k.limb(Vector3(0.10, 2.52 - 0.085 * i, 0.075), Vector3(0.10, 2.44 - 0.085 * i, 0.080), 0.052, 0.052, [RED, CREAM][i % 2])
	k.limb(Vector3(0.10, 2.10, 0.080), Vector3(0.20, 2.07, 0.085), 0.052, 0.046, RED)
	k.limb(Vector3(0.06, 2.55, 0.03), Vector3(0.11, 2.55, 0.10), 0.018, 0.018, WOOD)


## A rowing boat, full of boots. None of them fits another.
static func _boots(k: Soft) -> void:
	for skin in 2:
		var rows: Array = []
		for j in 17:
			var u := j / 16.0
			var z := lerpf(-2.1, 1.9, u)
			var w := 0.88 * pow(maxf(1.0 - pow(absf(u * 2.0 - 0.95) / 1.06, 2.6), 0.0), 0.6) + 0.015
			var sheer := 0.62 + 0.30 * pow(absf(u - 0.52) * 2.0, 2.2)
			var line: Array[Vector3] = []
			for i in 13:
				var a := lerpf(-1.45, 1.45, i / 12.0)
				line.append(Vector3(sin(a) * w * (0.94 if skin == 0 else 1.0), sheer * (1.0 - cos(a) * 1.0) * 1.12 + (0.05 if skin == 0 else 0.0), z))
			rows.append(line)
		k.sheet(rows, func(_i: int, j: int) -> Color: return (WOOD.lightened(0.05) if skin == 0 else (CREAM if j in [0, 11] else TEAL)).darkened(0.10 * float(j % 3 == 0)), Vector3(0, 2.0 if skin == 0 else 0.5, 0), false, true)
	for z: float in [-0.75, 0.55]:
		k.box(Vector3(0, 0.50, z), Vector3(1.55, 0.06, 0.26), WOOD.lightened(0.15))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var cols := [RED, TEAL, GOLD, DARK, PINK, WEED, CREAM, Color("7a5f9a"), Color("4e6fa0")]
	for i in 26:
		var at := Vector3(rng.randf_range(-0.50, 0.50), 0.42 + 0.030 * i * 0.75 * rng.randf_range(0.6, 1.0), rng.randf_range(-1.25, 1.15))
		var turn := Basis.from_euler(Vector3(rng.randf_range(-1.3, 1.3), rng.randf() * TAU, rng.randf_range(-1.2, 1.2)))
		var c: Color = cols[rng.randi() % cols.size()]
		var size := rng.randf_range(0.8, 1.25)
		k.limb(at, at + turn * Vector3(0, 0.27, 0) * size, 0.075 * size, 0.085 * size, c)
		k.ball(at + turn * Vector3(0, 0.0, -0.09) * size, Vector3(0.075, 0.062, 0.150) * size, c.darkened(0.05), turn)
		k.ring(at + turn * Vector3(0, 0.285, 0) * size, Vector2(0.080, 0.080) * size, 0.018 * size, c.lightened(0.22), turn)
