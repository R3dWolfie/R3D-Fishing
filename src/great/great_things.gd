class_name GreatThings
## Things she finds out there and brings along. Four of them can be put up at home: a shell to sit in, a buoy that
## is a lamp and still rings, half a boat with a bench in it, and what's left of a very big fish.

const SHELL := "great_shell"
const BUOY := "great_buoy"
const BOAT := "great_half_boat"
const BONES := "great_bones"
const PEARL := "warm_pearl"
const SCALE := "great_scale"
const PIECES := {
	SHELL: {"name": "Giant shell", "slot": "free", "cost": {SHELL: 1}, "size": Vector3(2.5, 1.75, 2.1), "seat": 0.50, "about": "Big enough to sit in. You can hear the sea, all of it"},
	BUOY: {"name": "Old buoy", "slot": "free", "cost": {BUOY: 1}, "size": Vector3(2.3, 3.7, 2.3), "about": "Its lamp still works, and its bell. E rings it"},
	BOAT: {"name": "Half a boat", "slot": "free", "cost": {BOAT: 1}, "size": Vector3(1.9, 3.0, 1.5), "seat": 0.50, "about": "The front half. Stood on end it's a bench with a roof"},
	PEARL: {"name": "Warm pearl", "slot": "free", "cost": {PEARL: 1}, "size": Vector3(0.56, 0.6, 0.56), "small": true, "about": "It never gets cold, and it breathes. A light for the night"},
	SCALE: {"name": "Fallen scale", "slot": "free", "cost": {SCALE: 1}, "size": Vector3(2.3, 0.78, 1.7), "top": 0.74, "about": "One of hers. On three stones it's a good table"},
	BONES: {"name": "Big bones", "slot": "free", "cost": {BONES: 1}, "size": Vector3(2.9, 2.9, 4.4), "about": "Of a fish as big as a house. You can walk through"},
}
const RED := Color("c8452f")
const DARK := Color("4a3b34")
const RUST := Color("9a5a38")
const WEED := Color("5e8a3c")
const SHELLS := Color("d9d2bd")
const BONE := Color("efe6cf")
const HULL := Color("4f8f97")
const PLANK := Color("a8794f")


static func ours(kind: String) -> bool:
	return PIECES.has(kind)


## For Items: whoever has one in the paw can put it up.
static func install(list: Dictionary) -> void:
	for kind: String in PIECES:
		list[kind] = {"name": PIECES[kind].name, "place": kind, "about": PIECES[kind].about}


static func build(k: MeshKit, kind: String) -> bool:
	if not ours(kind):
		return false
	var s := _shape(kind)
	k.verts.append_array(s.verts)
	k.norms.append_array(s.norms)
	k.cols.append_array(s.cols)
	return true


static var _made := {}


static func _shape(kind: String) -> Soft:
	var s := Soft.new()
	match kind:
		SHELL: _shell(s)
		BUOY: _buoy(s)
		BOAT: _half_boat(s)
		BONES: _bones(s)
		SCALE: _scale(s)
		PEARL: s.ball(Vector3(0, 0.24, 0), Vector3.ONE * 0.25, Color("ffd9a0"), Basis.IDENTITY, 14)
	return s


## One of them, to look at.
static func model(kind: String) -> MeshInstance3D:
	if not _made.has(kind):
		_made[kind] = _shape(kind).commit()
	return _node(kind.trim_prefix("great_").capitalize().replace(" ", ""), _made[kind])


static func buoy() -> Node3D:
	return model(BUOY)


# ------------------------------------------------------------------ put up at home

static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	match p.kind:
		SHELL:
			base._block(body, Vector3(0, 0.22, -0.1), Vector3(2.0, 0.44, 1.6))
			base._block(body, Vector3(0, 0.95, 0.72), Vector3(1.9, 1.3, 0.30), Basis(Vector3.RIGHT, -0.25))
		BUOY:
			base._block(body, Vector3(0, 0.62, 0), Vector3(2.0, 1.24, 2.0))
			base._block(body, Vector3(0, 2.4, 0), Vector3(0.8, 2.4, 0.8))
		BOAT:
			base._block(body, Vector3(0, 1.2, 0.52), Vector3(1.5, 2.4, 0.22))
			for side: float in [-1.0, 1.0]:
				base._block(body, Vector3(side * 0.80, 1.05, 0.05), Vector3(0.14, 2.1, 1.0))
			base._block(body, Vector3(0, 0.25, 0.10), Vector3(1.4, 0.5, 0.75))
			base._block(body, Vector3(0, 2.62, 0.25), Vector3(0.7, 0.5, 0.7))
		BONES:
			for side: float in [-1.0, 1.0]:
				base._block(body, Vector3(side * 1.32, 0.9, 0.0), Vector3(0.24, 1.8, 3.4))
			base._block(body, Vector3(0, 2.55, 0), Vector3(0.7, 0.4, 4.2))
	if p.kind == SCALE:
		base._block(body, Vector3(0, 0.66, 0), Vector3(2.1, 0.12, 1.5))
		for x: float in [-0.7, 0.7]:
			base._block(body, Vector3(x, 0.30, 0), Vector3(0.5, 0.6, 0.6))
	elif p.kind == PEARL:
		base._block(body, Vector3(0, 0.24, 0), Vector3(0.42, 0.46, 0.42))
	if Net.dedicated:
		return
	if p.kind == PEARL:
		var pearl := GreatNest.pearl(0.50)
		pearl.position.y = 0.26
		root.add_child(pearl)
		base._glow(root, Vector3(0, 0.6, 0), Color("ff9f50"), 6.0, 0.9)
		return
	var mi := model(p.kind)
	Settings.draw_until(mi, 260.0)
	root.add_child(mi)
	if p.kind == BUOY:
		_lamps.append([base._glow(root, Vector3(0, 3.36, 0), Color("ffd18a"), 11.0, 1.5), _lamp(root)])
	elif p.kind == SHELL:
		_lamps.append([base._glow(root, Vector3(0.62, 0.72, -0.25), Color("ffe2c4"), 4.5, 0.6), null])
	dusk()


static func _lamp(on: Node3D) -> MeshInstance3D:
	var k := Soft.new()
	k.ball(Vector3(0, 3.36, 0), Vector3(0.215, 0.245, 0.215), Color("ffe6ae"))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("ffe6ae")
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(mi)
	return mi


static var _lamps: Array = []          # [light, what glows with it]

## The buoy's lamp comes on at dusk by itself, and so does the pearl in the shell.
static func dusk() -> void:
	if _lamps.is_empty():
		return
	var on := Clock.sun() < 0.08
	_lamps = _lamps.filter(func(row: Array) -> bool: return is_instance_valid(row[0]))
	for row: Array in _lamps:
		(row[0] as Node3D).visible = on
		if row[1] != null:
			(row[1] as Node3D).visible = on


# ------------------------------------------------------------------ what they look like

## Half of a scallop: a fan of ribs, hollow, with a scalloped rim. `turn` opens it.
static func _half_shell(k: Soft, turn: Transform3D, inside: Color, outside: Color) -> void:
	for skin in 2:
		var rows: Array = []
		for j in 13:
			var r := lerpf(0.05, 1.0, j / 12.0)
			var line: Array[Vector3] = []
			for i in 57:
				var a := lerpf(-1.50, 1.50, i / 56.0)
				var rib := cos(a * 23.0)
				var far := r * (1.0 + 0.045 * rib * r)
				var deep := -0.46 * (1.0 - pow(r, 2.4)) * cos(a * 0.80) + 0.045 * rib * r - 0.055 * skin * (1.0 - 0.6 * r)
				line.append(turn * Vector3(sin(a) * far * 1.24, deep, -cos(a) * far * 1.36))
			rows.append(line)
		var col := inside if skin == 0 else outside
		k.sheet(rows, func(i: int, j: int) -> Color:
			var c := col.lerp(col.lightened(0.30), 0.5 + 0.5 * cos(j * 23.0 * 3.0 / 56.0))
			return c.lerp(Color("e39a84") if skin == 0 else Color("a8634d"), 0.55 * float(i in [4, 5, 9])), turn * Vector3(0, 1.0 if skin == 1 else -3.0, -0.6), false, true)


static func _shell(k: Soft) -> void:
	var pearl := Color("fbeee0")
	_half_shell(k, Transform3D(Basis.IDENTITY, Vector3(0, 0.50, 0.62)), Color("f4cdbb"), Color("cf8f78"))
	_half_shell(k, Transform3D(Basis(Vector3.RIGHT, 1.82) * Basis(Vector3.BACK, PI), Vector3(0, 0.50, 0.70)), Color("f4cdbb"), Color("cf8f78"))
	k.limb(Vector3(-0.42, 0.47, 0.70), Vector3(0.42, 0.47, 0.70), 0.13, 0.13, Color("b87560"))
	k.ball(Vector3(0.62, 0.42, -0.25), Vector3.ONE * 0.20, pearl, Basis.IDENTITY, 14)
	k.ball(Vector3(0.0, 0.33, 0.02), Vector3(0.52, 0.13, 0.42), Color("c8503f"))
	_grown(k, 5, func(a: float, h: float) -> Vector3: return Vector3(cos(a) * 1.10, 0.18 + h * 0.2, 0.60 + sin(a) * -1.12), 10)


## Shells and little cones that have settled on it.
static func _grown(k: Soft, seed_: int, at: Callable, many: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in many:
		var wide := rng.randf_range(0.04, 0.09)
		k.ball(at.call(rng.randf() * PI, rng.randf()), Vector3(wide, wide * 0.8, wide), SHELLS.darkened(rng.randf() * 0.2), Basis.IDENTITY, 4)


## The front half of an old rowing boat on its cut end, open to the front, with a bench in it.
static func _half_boat(k: Soft) -> void:
	for skin in 2:
		var rows: Array = []
		for j in 15:
			var y := j / 14.0
			var w := (0.86 if skin == 0 else 0.93) * pow(1.0 - pow(y, 2.3), 0.62) + 0.02
			var d := lerpf(0.66, 0.30, y * y) + 0.05 * skin
			var line: Array[Vector3] = []
			for i in 17:
				var a := lerpf(-1.42, 1.42, i / 16.0)
				var x := sin(a) * w
				var z := d * (pow(maxf(cos(a), 0.0), 0.65) * 1.25 - 0.55)
				line.append(Vector3(x, y * 2.92 + 0.02, z))
			rows.append(line)
		k.sheet(rows, func(i: int, j: int) -> Color:
			if skin == 0:
				return PLANK.lerp(PLANK.darkened(0.25), 0.5 * float(j % 3 == 0) + 0.12 * (i % 2))
			var c := HULL if j > 2 and j < 14 else Color("ece2cc")
			return c.lerp(c.darkened(0.22), float(j % 3 == 0)).lerp(RUST, 0.5 * float((i * 7 + j * 5) % 23 == 0)), Vector3(0, 1.2, -0.2 if skin == 0 else 0.1), false, true)
	# The rail round its edge, ribs, a keel, and the broken end at the foot.
	for side: float in [-1.0, 1.0]:
		var line: Array = []
		var thick: Array = []
		for j in 11:
			var y := j / 10.0
			line.append(Vector3(side * (0.90 * pow(1.0 - pow(y, 2.3), 0.62) + 0.01), y * 2.93 + 0.02, lerpf(0.66, 0.30, y * y) * (0.33 * 1.25 - 0.55) - 0.01))
			thick.append(0.055)
		k.chain(line, thick, func(_i: int) -> Color: return DARK.lightened(0.18))
	for y: float in [0.72, 1.35, 1.95]:
		var part := y / 2.92
		var w := 0.84 * pow(1.0 - pow(part, 2.3), 0.62)
		var d := lerpf(0.66, 0.30, part * part)
		var line: Array = []
		var thick: Array = []
		for i in 9:
			var a := lerpf(-1.30, 1.30, i / 8.0)
			line.append(Vector3(sin(a) * w * 0.97, y, d * (pow(maxf(cos(a), 0.0), 0.65) * 1.25 - 0.55) - 0.03))
			thick.append(0.035)
		k.chain(line, thick, func(_i: int) -> Color: return DARK)
	k.box(Vector3(0, 0.44, 0.10), Vector3(1.46, 0.09, 0.52), PLANK.lightened(0.10))
	k.box(Vector3(0, 0.21, 0.28), Vector3(1.30, 0.40, 0.06), PLANK.darkened(0.12))
	k.ball(Vector3(-0.30, 0.53, 0.10), Vector3(0.30, 0.07, 0.22), Color("e2a54a"))
	k.ball(Vector3(0.34, 0.53, 0.10), Vector3(0.30, 0.07, 0.22), Color("c8503f"))
	# An iron ring at the bow, with what's left of a rope.
	k.ring(Vector3(0, 2.62, 0.50), Vector2(0.10, 0.10), 0.022, DARK, Basis(Vector3.RIGHT, PI / 2))
	k.chain([Vector3(0, 2.52, 0.52), Vector3(0.05, 2.25, 0.60), Vector3(0.02, 1.95, 0.70), Vector3(0.07, 1.70, 0.74)], [0.028, 0.028, 0.028, 0.040], func(_i: int) -> Color: return SHELLS)


## A row of ribs high enough to walk under, the skull at the front and the tail at the back.
static func _bones(k: Soft) -> void:
	var spine: Array = []
	var thick: Array = []
	for i in 15:
		var z := lerpf(-1.9, 2.0, i / 14.0)
		spine.append(Vector3(0.03 * sin(z * 3.0), 2.48 + 0.10 * cos(z * 0.9), z))
		thick.append(0.10 if i % 2 == 0 else 0.065)
	k.chain(spine, thick, func(_i: int) -> Color: return BONE)
	for i in 7:
		var z := lerpf(-1.45, 1.45, i / 6.0)
		var wide := 1.36 - 0.05 * absf(i - 2.5)
		for side: float in [-1.0, 1.0]:
			var line: Array = []
			for q in 7:
				var a := q / 6.0
				line.append(Vector3(side * wide * sin(a * 1.75 + 0.05), 2.50 * (1.0 - pow(a, 1.7)) + 0.02, z + 0.25 * a * a))
			k.chain(line, [0.085, 0.085, 0.080, 0.075, 0.068, 0.060, 0.050], func(q: int) -> Color: return BONE.darkened(0.02 * q))
		k.limb(Vector3(0, 2.56, z), Vector3(0, 2.86 - 0.03 * absf(i - 3), z + 0.16), 0.055, 0.02, BONE)
	# The skull: blunt, with a big round hole for each eye and a friendly jaw.
	k.ball(Vector3(0, 2.55, -2.12), Vector3(0.34, 0.33, 0.46), BONE.lightened(0.05), Basis.IDENTITY, 12)
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3(side * 0.27, 2.62, -2.24), Vector3(0.10, 0.12, 0.13), DARK.darkened(0.3))
		k.ring(Vector3(side * 0.30, 2.62, -2.25), Vector2(0.125, 0.125), 0.030, BONE, Basis(Vector3.BACK, PI / 2 - side * 0.35))
		k.chain([Vector3(side * 0.22, 2.36, -1.92), Vector3(side * 0.24, 2.24, -2.20), Vector3(side * 0.10, 2.24, -2.50)], [0.05, 0.055, 0.045], func(_i: int) -> Color: return BONE)
	for i in 5:
		var a := lerpf(-0.95, 0.95, i / 4.0)
		k.limb(Vector3(0, 2.46, 2.0), Vector3(0, 2.46 + sin(a) * 0.62, 2.0 + cos(a) * 0.42), 0.050, 0.030, BONE)


## One of her scales: a shallow bowl of horn, thick at one end, on three stones.
static func _scale(k: Soft) -> void:
	# The same outline hers have: straight sides, a blunt tip, and a ridge along the middle.
	var edge := func(a: float) -> float:
		var c := cos(a)
		var s_ := sin(a)
		return pow(pow(absf(c) / (1.12 if c > 0.0 else 1.0), 2.7) + pow(absf(s_) / 0.80, 2.7), -1.0 / 2.7)
	for skin in 2:
		var rows: Array = []
		for j in 13:
			var r := j / 12.0
			var line: Array[Vector3] = []
			for i in 44:
				var a := TAU * i / 44.0
				var far: float = r * float(edge.call(a))
				var x := cos(a) * far
				var z := sin(a) * far
				var y := 0.70 + 0.10 * (1.0 - r * r) + 0.05 * exp(-z * z * 60.0) * (1.0 - r) + 0.012 * sin(r * 26.0) * r
				line.append(Vector3(x, y - 0.06 * skin * (1.0 - 0.8 * r), z))
			rows.append(line)
		k.sheet(rows, func(i: int, j: int) -> Color:
			var tip := smoothstep(0.55, 1.0, i / 12.0) * (0.35 + 0.65 * maxf(cos(TAU * j / 44.0), 0.0))
			var c := Color("ffae5c").lerp(Color("e87a34"), 0.45 * float(i % 2)).lerp(Color("ffe6bf"), 0.85 * tip)
			return c if skin == 0 else Color("e6b27a").lerp(Color("c98a55"), i / 12.0), Vector3(0, -3.0 if skin == 0 else 3.0, 0), true, false)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		k.ball(Vector3(cos(a) * 0.62, 0.30, sin(a) * 0.42), Vector3(0.30, 0.36, 0.26), Color("8c847c").darkened(0.06 * i))


## Seaweed that hangs off something fresh out of the sea: `wide` and `long` are how big that is.
static func weed(wide: float, high: float, long: float, seed_: int, many := 9) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var k := Soft.new()
	for i in many:
		var z := long * (rng.randf_range(-0.42, 0.42) if many > 5 else float([0.46, -0.40, 0.30, -0.44, 0.05][i]))
		var side := -1.0 if i % 2 == 0 else 1.0
		var line: Array = [Vector3(-side * wide * 0.16, high * 1.01, z)]
		for q in 5:
			var a := (q + 1) / 5.0
			line.append(Vector3(side * wide * (0.53 * sin(a * 1.5) + 0.03 * rng.randf()), high * (1.0 - pow(a, 2.0) * rng.randf_range(0.70, 0.96)) + 0.02, z + 0.12 * sin(a * 4.0 + i)))
		var c := WEED.lerp(Color("8a7a34"), 0.6 * float(i % 3 == 0)).darkened(rng.randf() * 0.25)
		k.chain(line, [0.05, 0.085, 0.10, 0.09, 0.07, 0.03], func(_n: int) -> Color: return c)
	return _node("Weed", k.commit())


## A wisp of it left lying on the planks.
static func wisp(seed_: int) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var k := Soft.new()
	for i in 3:
		var a := rng.randf() * TAU
		var line: Array = [Vector3.UP * 0.03]
		for q in 4:
			a += rng.randf_range(-0.7, 0.7)
			line.append(line[-1] + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.14, 0.26))
		k.chain(line, [0.03, 0.05, 0.055, 0.045, 0.02], func(_n: int) -> Color: return WEED.darkened(0.08 * i))
	var mi := _node("Wisp", k.commit())
	mi.scale = Vector3(1.0, 0.45, 1.0)
	return mi


## A whole tree that has been in the sea for a long time, roots and all, lying along z.
static func tree() -> MeshInstance3D:
	if not _made.has("tree"):
		var k := Soft.new()
		var bark := Color("8d7560")
		k.chain([Vector3(0, 0.42, 3.1), Vector3(0.05, 0.44, 1.6), Vector3(-0.05, 0.42, 0.0), Vector3(0.06, 0.38, -1.8), Vector3(0.0, 0.33, -3.2)], [0.46, 0.40, 0.36, 0.31, 0.24], func(i: int) -> Color: return bark.lightened(0.05 * (i % 2)))
		for i in 8:
			var a := TAU * i / 8.0
			var out := Vector3(cos(a), sin(a) * 0.9 + 0.25, 0)
			k.chain([Vector3(0, 0.42, 3.0) + out * 0.25, Vector3(0, 0.42, 3.35) + out * 0.62, Vector3(0, 0.40, 3.45) + out * (0.95 + 0.2 * (i % 2)), Vector3(0, 0.36, 3.30) + out * (1.25 + 0.2 * (i % 3))].map(func(p: Vector3) -> Vector3: return Vector3(p.x, maxf(p.y, 0.05), p.z)), [0.17, 0.12, 0.075, 0.03], func(_n: int) -> Color: return bark.darkened(0.12))
		for row: Array in [[Vector3(0.1, 0.6, -1.2), Vector3(0.75, 1.35, -1.7)], [Vector3(-0.1, 0.6, -2.0), Vector3(-0.65, 1.15, -2.7)], [Vector3(0.0, 0.7, 0.6), Vector3(-0.35, 1.45, 0.3)]]:
			k.limb(row[0], row[1], 0.13, 0.06, bark.lightened(0.08))
			k.limb(row[1], row[1] + Vector3(0.15, 0.35, -0.2), 0.05, 0.02, bark.lightened(0.12))
		_grown(k, 11, func(a: float, h: float) -> Vector3: return Vector3(cos(a) * 0.38, 0.42 + sin(a) * 0.36, lerpf(-2.6, 2.6, h)), 22)
		_made.tree = k.commit()
	return _node("Tree", _made.tree)


## A sea buoy, nearly four metres high, that tore itself loose a long time ago. Stands on its foot.
static func _buoy(k: Soft) -> void:
	var rows: Array = []
	for cut: Array in [[0.0, 0.55], [0.06, 0.85], [0.35, 1.14], [0.70, 1.22], [1.02, 1.16], [1.22, 0.92], [1.30, 0.40]]:
		rows.append(_round(cut[0], cut[1]))
	k.sheet(rows, func(i: int, _j: int) -> Color: return [RUST, RUST.lerp(RED, 0.5), RED, RED, RED.lightened(0.06), RED][mini(i, 5)], Vector3(0, 0.6, 0))
	k.ring(Vector3(0, 0.70, 0), Vector2(1.22, 1.22), 0.09, SHELLS)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		k.limb(Vector3(cos(a) * 0.74, 1.18, sin(a) * 0.74), Vector3(cos(a) * 0.27, 3.12, sin(a) * 0.27), 0.060, 0.050, RED.darkened(0.18))
	k.ring(Vector3(0, 2.05, 0), Vector2(0.54, 0.54), 0.045, RED.darkened(0.18))
	k.ring(Vector3(0, 3.12, 0), Vector2(0.30, 0.30), 0.055, RED.darkened(0.18))
	# The bell in it, and the lamp on top.
	k.limb(Vector3(0, 3.12, 0), Vector3(0, 2.72, 0), 0.022, 0.022, DARK)
	k.drop(Vector3(0, 2.28, 0), Vector3(0, 2.80, 0), 0.32, 0.32, Color("c79a3e"), true)
	k.ball(Vector3(0, 3.36, 0), Vector3(0.20, 0.23, 0.20), Color("ffdf9a"))
	k.ball(Vector3(0, 3.58, 0), Vector3(0.24, 0.07, 0.24), DARK)
	# What has grown on it since.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 24:
		var a := rng.randf() * TAU
		var wide := rng.randf_range(0.05, 0.11)
		k.ball(Vector3(cos(a) * 1.17, rng.randf_range(0.20, 0.62), sin(a) * 1.17), Vector3(wide, wide * 0.8, wide), SHELLS.darkened(rng.randf() * 0.22), Basis.IDENTITY, 4)
	for i in 8:
		var a := rng.randf() * TAU
		var from := Vector3(cos(a) * 1.16, rng.randf_range(0.9, 1.15), sin(a) * 1.16)
		var out := Vector3(cos(a), 0, sin(a))
		var long := rng.randf_range(0.7, 1.2)
		k.chain([from, from + out * 0.14 + Vector3.DOWN * long * 0.4, from + out * 0.12 + Vector3.DOWN * long * 0.75, from + out * 0.20 + Vector3.DOWN * long], [0.055, 0.075, 0.060, 0.02], func(_n: int) -> Color: return WEED.darkened(0.1 * (i % 3)))


static func _round(y: float, r: float) -> Array[Vector3]:
	var line: Array[Vector3] = []
	for i in 24:
		line.append(Vector3(cos(TAU * i / 24.0) * r, y, sin(TAU * i / 24.0) * r))
	return line


static func _node(title: String, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.mesh = mesh
	mi.material_override = Critter.felt()
	mi.extra_cull_margin = 1.0
	return mi
