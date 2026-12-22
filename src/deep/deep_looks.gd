class_name DeepLooks
## Shapes for the deep half of the map: the smokers and what warms itself there, the
## Well and its lanterns, and the things made from what they give.

const CLAY := Color("6f5360")
const CLAY_LIGHT := Color("8d6b6c")
const SAND := Color("d9b48f")
const EMBER := Color("ff8a45")
const HONEY := Color("ffc36b")
const CREAM := Color("fbeed3")
const MITTEN := Color("e4574c")
const PEARL := Color("fff1fb")
const COPPER := Color("d98850")
const BRASS := Color("edbb75")
const WOOD := Color("a9744a")
const LIP := Color("c9a0d8")

enum Mode { STILL, SHELL, MITTENS, CRAB, COIN, KETTLE, MOTES }

static var _materials := {}
static var _meshes := {}
static var _sand_heights: Texture2D


static func material(mode: Mode) -> ShaderMaterial:
	if not _materials.has(mode):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/deep_life.gdshader")
		m.set_shader_parameter("mode", mode)
		if mode == Mode.CRAB and _sand_heights != null:
			m.set_shader_parameter("heights", _sand_heights)
		_materials[mode] = m
	return _materials[mode]


## The crabs walk on the same ground as everybody else.
static func use_ground(heights: Texture2D) -> void:
	_sand_heights = heights
	material(Mode.CRAB).set_shader_parameter("heights", heights)


static func mesh(key: String, build_it: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		_meshes[key] = k.commit()
	return _meshes[key]


## Adds round shapes to a kit. `move` is what the shader needs to know about them.
static func join(k: MeshKit, soft: Soft, move := Vector4.ZERO) -> void:
	k.verts.append_array(soft.verts)
	k.norms.append_array(soft.norms)
	k.cols.append_array(soft.cols)
	if k.parts:
		for i in soft.verts.size():
			k._moves.append_array([move.x, move.y, move.z, move.w])


static func _glow(c: Color, amount := 0.8) -> Color:
	return MeshKit.glow(c, amount)


# ------------------------------------------------------------------ what others ask for

## Things to gather, for Harvest.
static func node(k: MeshKit, kind: String) -> bool:
	match kind:
		DeepData.STONE:
			var s := Soft.new()
			_stone(s, Vector3(0, 0.26, 0), Vector3(0.52, 0.4, 0.47), 0.3)
			_stone(s, Vector3(0.56, 0.17, 0.24), Vector3(0.32, 0.26, 0.3), 1.4)
			_stone(s, Vector3(-0.42, 0.15, 0.4), Vector3(0.27, 0.22, 0.26), 2.6)
			join(k, s)
		DeepData.PEARL_NODE:
			k.parts = true
			_shell(k)
		_:
			return false
	return true


static func node_material(kind: String, paint: Material) -> Material:
	return material(Mode.SHELL) if kind == DeepData.PEARL_NODE else (material(Mode.STILL) if kind == DeepData.STONE else paint)


## Icons and what you hold.
static func item(k: MeshKit, id: String) -> bool:
	var s := Soft.new()
	match id:
		DeepData.STONE:
			_stone(s, Vector3(-0.06, -0.06, 0), Vector3(0.4, 0.31, 0.36), 0.4)
			_stone(s, Vector3(0.27, -0.2, 0.2), Vector3(0.2, 0.16, 0.19), 1.9)
		DeepData.PEARL:
			s.ball(Vector3.ZERO, Vector3.ONE * 0.3, _glow(PEARL, 0.35), Basis.IDENTITY, 12)
			s.ball(Vector3(-0.09, 0.11, 0.2), Vector3(0.085, 0.06, 0.05), _glow(Color.WHITE, 0.9), Basis.IDENTITY, 6)
			s.ring(Vector3(0, -0.24, 0), Vector2(0.24, 0.24), 0.05, LIP)
		_:
			return false
	join(k, s)
	return true


## Pieces.plain: the whole thing for icons, or its parts for the world.
static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		DeepData.KETTLE:
			k.parts = true
			_kettle(k)
		DeepData.LAMP:
			_wish_lamp(k)
		_:
			return false
	return true


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var made := base._mesh(root, Pieces.plain(p.kind), material(Mode.KETTLE) if p.kind == DeepData.KETTLE else null)
	if p.kind == DeepData.KETTLE:
		made.extra_cull_margin = 0.2
		base._block(body, Vector3(0, 0.45, 0), Vector3(0.86, 0.9, 0.86))
		p.parts["light"] = base._glow(root, Vector3(0, 0.3, 0.2), HONEY, 6.0, 1.1)
		Homely._move(base, p, root, mesh("kettle_steam", _steam), Homely.Move.STEAM)
	else:
		base._block(body, Vector3(0, 0.3, 0), Vector3(0.4, 0.6, 0.4))
		p.parts["light"] = base._glow(root, Vector3(0, 0.36, 0), Color("f6e2ff"), 7.0, 0.75)
		var motes := base._mesh(root, mesh("lamp_motes", _motes), material(Mode.MOTES))
		motes.position = Vector3(0, 0.34, 0)
		motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var jar := base._mesh(root, _jar(), base._glass)
		jar.position = Vector3(0, 0.32, 0)
		jar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ------------------------------------------------------------------ the smokers

## A stack of fat clay rings like a row of bread ovens, warm light in their little
## windows and a glowing mouth on top. About 5.4 high.
static func chimney() -> ArrayMesh:
	return mesh("chimney", func(k: MeshKit) -> void:
		var s := Soft.new()
		var rows := [[0.35, 1.34, 0.0], [1.35, 1.16, 0.09], [2.3, 1.0, 0.17], [3.2, 0.85, 0.25], [4.02, 0.72, 0.33], [4.72, 0.6, 0.4]]
		for i in rows.size():
			var row: Array = rows[i]
			var tone := CLAY.lerp(CLAY_LIGHT, i / 5.0)
			s.ball(Vector3(row[2], row[0], 0), Vector3(row[1], 0.68, row[1] * 0.96), tone.darkened(0.06 * (i % 2)), Basis(Vector3.UP, i * 0.7), 8)
			# Windows go round and up like steps.
			for j in 2 if i < 4 else 1:
				var a := i * 1.9 + j * PI * 0.93
				var way := Vector3(cos(a), 0, sin(a))
				var at := Vector3(row[2], row[0] + 0.06, 0) + way * float(row[1]) * 0.95
				var turn := Basis(Vector3.UP, -a + PI / 2)
				s.ball(at, Vector3(0.27, 0.33, 0.12), SAND.darkened(0.12), turn, 6)
				s.ball(at + way * 0.055, Vector3(0.185, 0.24, 0.11), _glow(EMBER if (i + j) % 2 else HONEY, 0.62), turn, 6)
		# Little side spouts and a crust of pale dots.
		for i in 4:
			var a := 0.8 + i * 2.3
			var way := Vector3(cos(a), 0.0, sin(a))
			var at := Vector3(0.09 * i, 0.85 + i * 0.98, 0) + way * (1.12 - 0.14 * i)
			s.limb(at - way * 0.2, at + way * 0.22 + Vector3.UP * 0.3, 0.2 - 0.02 * i, 0.15 - 0.015 * i, CLAY_LIGHT.lightened(0.06), false, 8)
			s.ball(at + way * 0.23 + Vector3.UP * 0.31, Vector3(0.12, 0.06, 0.12), _glow(HONEY, 0.9), Basis.IDENTITY, 4)
		for i in 7:
			var a := i * 2.399
			var y := 0.3 + i * 0.62
			var r := lerpf(1.32, 0.68, y / 4.9)
			s.ball(Vector3(cos(a) * r + y * 0.082, y, sin(a) * r), Vector3.ONE * (0.12 - 0.004 * i), SAND.lightened(0.08), Basis.IDENTITY, 4)
		s.ring(Vector3(0.44, 5.24, 0), Vector2(0.42, 0.42), 0.17, CLAY_LIGHT.lightened(0.12))
		s.ball(Vector3(0.44, 5.24, 0), Vector3(0.36, 0.1, 0.36), _glow(EMBER, 1.0), Basis.IDENTITY, 6)
		join(k, s))


static func _stone(s: Soft, at: Vector3, size: Vector3, turn: float) -> void:
	var lie := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, 0.14)
	s.ball(at, size, Color("7a5a5e"), lie, 8)
	# A warm seam round the waist and a lighter cap, like a bun fresh from the oven.
	s.ring(at + lie * Vector3(0, -size.y * 0.16, 0), Vector2(size.x, size.z) * 0.96, size.x * 0.085, _glow(EMBER, 0.85), lie, 1.0)
	s.ball(at + lie * Vector3(0, size.y * 0.42, 0), size * Vector3(0.78, 0.62, 0.78), Color("9a7468"), lie, 7)
	for i in 3:
		var a := i * 2.1 + turn
		s.ball(at + lie * Vector3(cos(a) * size.x * 0.4, size.y * 0.9, sin(a) * size.z * 0.4), Vector3(0.05, 0.025, 0.05) * (size.x * 2.0), _glow(HONEY, 0.7), lie, 4)


## A family of tubes with red mittens held up to the warm water.
static func mittens() -> ArrayMesh:
	return mesh("mittens", func(k: MeshKit) -> void:
		k.parts = true
		var still := Soft.new()
		still.ball(Vector3(0, 0.02, 0), Vector3(0.72, 0.17, 0.62), CLAY.lightened(0.05), Basis.IDENTITY, 7)
		for i in 6:
			var a := i * 2.399
			var out := Vector3(cos(a), 0, sin(a)) * (0.12 + 0.082 * i)
			var tall := 1.12 - 0.09 * i + 0.16 * (i % 3)
			var foot := out + Vector3.UP * 0.05
			var top := out * 1.35 + Vector3.UP * tall
			var tone := CREAM.darkened(0.05 * (i % 3))
			still.limb(foot, top, 0.1, 0.115, tone, false, 9)
			still.ball(top, Vector3(0.152, 0.046, 0.152), tone.lightened(0.2), Basis.IDENTITY, 5)
			for t: float in [0.42, 0.6, 0.78]:
				still.limb(foot.lerp(top, t), foot.lerp(top, t + 0.055), 0.12, 0.12, MITTEN.lightened(0.12), false, 9)
			var hand := Soft.new()
			var red := MITTEN.lerp(Color("f08a6a"), 0.18 * (i % 3))
			# Palms outward, so you see mittens from every side: a wide top, a narrower wrist, a thumb.
			var face := Basis.looking_at(Vector3(cos(a), 0, sin(a)))
			var side := 1.0 if i % 2 else -1.0
			hand.ball(top + Vector3.UP * 0.06, Vector3(0.14, 0.05, 0.14), CREAM, Basis.IDENTITY, 5)       # a knitted cuff
			hand.ball(top + Vector3.UP * 0.19, Vector3(0.135, 0.14, 0.085), red, face, 6)
			hand.ball(top + Vector3.UP * 0.31, Vector3(0.165, 0.155, 0.09), red, face, 7)
			hand.ball(top + face * Vector3(0.19 * side, 0.22, 0), Vector3(0.06, 0.115, 0.06), red, face * Basis(Vector3.BACK, -0.8 * side), 5)
			for x: float in [-1.0, 1.0]:
				hand.ball(top + face * Vector3(0.026 * x, 0.3, -0.084), Vector3(0.036, 0.058, 0.02), CREAM, face * Basis(Vector3.BACK, -0.6 * x), 4)     # a heart
			join(k, hand, Vector4(top.x, top.y, top.z, (i + 1) / 7.0))
		join(k, still))


## A round crab with a warm pebble on its back like a tea cosy. Looks along -Z.
static func crab() -> ArrayMesh:
	return mesh("crab", func(k: MeshKit) -> void:
		k.parts = true
		var body := Soft.new()
		var red := Color("e98a5e")
		body.ball(Vector3(0, 0.2, 0), Vector3(0.31, 0.17, 0.24), red, Basis.IDENTITY, 8)
		body.ball(Vector3(0, 0.13, -0.03), Vector3(0.27, 0.11, 0.22), CREAM, Basis.IDENTITY, 7)
		_stone(body, Vector3(0, 0.38, 0.05), Vector3(0.2, 0.14, 0.18), 0.4)
		for s: float in [-1.0, 1.0]:
			body.limb(Vector3(0.09 * s, 0.3, -0.17), Vector3(0.1 * s, 0.43, -0.22), 0.024, 0.022, red, true, 6)
			body.ball(Vector3(0.1 * s, 0.46, -0.225), Vector3.ONE * 0.062, Color("fffaf0"), Basis.IDENTITY, 6)
			body.ball(Vector3(0.1 * s, 0.462, -0.265), Vector3.ONE * 0.036, Color("2a2233"), Basis.IDENTITY, 5)
			body.ball(Vector3(0.155 * s, 0.225, -0.215), Vector3(0.04, 0.026, 0.02), Color("f6a9b4"), Basis.IDENTITY, 4)
			for j in 3:
				var leg := Soft.new()
				var z := -0.1 + j * 0.12
				leg.limb(Vector3(0.24 * s, 0.17, z), Vector3(0.4 * s, 0.14, z * 1.35), 0.038, 0.033, red.darkened(0.08), true, 6)
				leg.limb(Vector3(0.4 * s, 0.14, z * 1.35), Vector3(0.45 * s, 0.03, z * 1.5), 0.033, 0.026, red.darkened(0.14), true, 6)
				join(k, leg, Vector4(s, 0, 0, 1.0 + 0.13 * j + (0.45 if s > 0.0 else 0.0)))
			var claw := Soft.new()
			claw.limb(Vector3(0.22 * s, 0.2, -0.16), Vector3(0.27 * s, 0.25, -0.32), 0.042, 0.042, red, true, 6)
			claw.ball(Vector3(0.265 * s, 0.31, -0.39), Vector3(0.092, 0.075, 0.105), red.lightened(0.1), Basis.IDENTITY, 7)
			claw.ball(Vector3(0.265 * s, 0.375, -0.42), Vector3(0.05, 0.032, 0.085), red.lightened(0.2), Basis(Vector3.RIGHT, 0.5), 5)
			join(k, claw, Vector4(s, 0, 0, 2.0 + (0.4 if s > 0.0 else 0.0)))
		# A small smile.
		body.ball(Vector3(0, 0.205, -0.245), Vector3(0.045, 0.012, 0.012), Color("8a4a3c"), Basis.IDENTITY, 4)
		join(k, body))


# ------------------------------------------------------------------ the Well

## A bell like a paper lantern, with ribs, a warm heart and a few soft ribbons.
static func lantern() -> ArrayMesh:
	return mesh("lantern", func(k: MeshKit) -> void:
		var s := Soft.new()
		var peach := Color("ffb98a")
		var rows: Array = []
		var sides := 16
		for i in 8:
			var t := i / 7.0
			var y := 0.72 * cos(t * PI * 0.5)
			var r := 0.62 * pow(sin(t * PI * 0.5), 0.72)
			var row: Array[Vector3] = []
			for j in sides:
				var a := TAU * j / sides
				var rib := 1.0 + 0.045 * cos(a * 8.0) * smoothstep(0.1, 0.6, t)
				row.append(Vector3(cos(a) * r * rib, y, sin(a) * r * rib))
			rows.append(row)
		s.sheet(rows, func(i: int, j: int) -> Color:
			var c := peach.lerp(Color("ffe3b0"), i / 7.0) if j % 2 else peach.lerp(Color("ff9fae"), 0.4)
			return _glow(c, 0.62), Vector3(0, 0.1, 0), true, false)
		s.ring(Vector3(0, 0.0, 0), Vector2(0.62, 0.62), 0.045, _glow(Color("fff0d0"), 0.7))
		s.ball(Vector3(0, 0.74, 0), Vector3(0.1, 0.07, 0.1), _glow(Color("ffe9c0"), 0.7), Basis.IDENTITY, 5)
		s.ball(Vector3(0, 0.34, 0), Vector3(0.2, 0.17, 0.2), _glow(Color("fff6da"), 1.0), Basis.IDENTITY, 6)
		# Fast asleep: two closed eyes, a small mouth and warm cheeks.
		var ink := Color("8a4f55")
		for side: float in [-1.0, 1.0]:
			_line(s, _on_bell(side * 0.36, 0.25), Vector2(0.075, 0.055), 0.0135, ink, 5)
			s.ball(_on_bell(side * 0.6, 0.17).origin, Vector3(0.05, 0.034, 0.03), _glow(Color("ff8f9c"), 0.5), _on_bell(side * 0.6, 0.17).basis, 5)
		_line(s, _on_bell(0.0, 0.19), Vector2(0.04, 0.03), 0.012, ink, 4)
		for i in 6:
			var a := TAU * i / 6.0 + 0.3
			var foot := Vector3(cos(a), 0, sin(a)) * 0.5
			for j in 5:
				var long := 0.2 + 0.03 * (i % 3)
				s.limb(foot * (1.0 - 0.07 * j) - Vector3.UP * j * long, foot * (0.93 - 0.07 * j) - Vector3.UP * (j + 1) * long,
					0.036 - 0.006 * j, 0.03 - 0.006 * j, _glow(Color("ffd9b8").lerp(LIP, j / 6.0), 0.4), false, 5)
		join(k, s))


## A smile or a closed eye as a thin line. Soft.arc puts a ball at every joint, and there
## are sixty lanterns.
static func _line(s: Soft, at: Transform3D, r: Vector2, thick: float, c: Color, steps: int) -> void:
	for i in steps:
		var a := PI + PI * i / steps
		var b := PI + PI * (i + 1.15) / steps
		s.limb(at * Vector3(cos(a) * r.x, sin(a) * r.y, 0), at * Vector3(cos(b) * r.x, sin(b) * r.y, 0), thick, thick, c, false, 5)


## A place on the front of the bell, looking outwards.
static func _on_bell(a: float, y: float) -> Transform3D:
	var t := acos(clampf(y / 0.72, 0.0, 1.0)) / (PI * 0.5)
	var r := 0.62 * pow(sin(t * PI * 0.5), 0.72) * 1.045 + 0.012
	var out := Vector3(sin(a), 0, -cos(a))
	return Transform3D(Basis.looking_at(out + Vector3.UP * 0.25) * Basis(Vector3.UP, PI), out * r + Vector3.UP * y)


static func bubble() -> Mesh:
	if not _meshes.has("bubble"):
		var ball := SphereMesh.new()
		ball.radius = 0.4
		ball.height = 0.76
		ball.radial_segments = 16
		ball.rings = 9
		_meshes["bubble"] = ball
	return _meshes["bubble"]


static func coin() -> ArrayMesh:
	return mesh("coin", func(k: MeshKit) -> void:
		var gold := Color("eab64a")
		k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.045, 0), 0.21, 0.21, 12, gold)
		k.rod(Vector3(0, 0.045, 0), Vector3(0, 0.055, 0), 0.165, 0.16, 12, gold.lightened(0.18))
		k.rod(Vector3(0, 0.055, 0), Vector3(0, 0.063, 0), 0.075, 0.05, 5, gold.darkened(0.12)))


## The scallop with the pearl. The lid is hinged at the back.
static func _shell(k: MeshKit) -> void:
	var low := Soft.new()
	var lid := Soft.new()
	var rose := Color("e9a6b8")
	for top in 2:
		var s := lid if top else low
		var rows: Array = []
		for i in 7:
			var t := i / 6.0
			var row: Array[Vector3] = []
			for j in 37:
				var a := lerpf(-1.32, 1.32, j / 36.0)
				var rib := 1.0 + 0.03 * cos(a * 14.28) * t
				var r := (0.08 + 0.98 * t) * rib
				var high := (0.4 * sin(PI * minf(t * 0.94 + 0.03, 1.0)) * cos(a * 0.8) + 0.01) * (0.85 if top else 1.0)
				row.append(Vector3(sin(a) * r * 0.78, 0.26 + (high * 0.72 if top else -high * 0.62), 0.5 - cos(a) * r))
			rows.append(row)
		s.sheet(rows, func(i: int, j: int) -> Color:
			var c := rose if (j + 2) % 4 < 2 else rose.lightened(0.28)
			return c.lerp(LIP, 0.12 * i), Vector3(0, 0.26, 0.0), false, true)
	# The soft inside, and a rolled lip.
	low.ball(Vector3(0, 0.17, -0.02), Vector3(0.62, 0.1, 0.44), Color("ffd9dd"), Basis.IDENTITY, 7)
	low.ball(Vector3(0, 0.07, 0.42), Vector3(0.24, 0.14, 0.16), rose.darkened(0.15), Basis.IDENTITY, 6)
	join(k, low)
	join(k, lid, Vector4(0, 0, 0, 1.0))
	var pearl := Soft.new()
	pearl.ball(Vector3(0, 0.33, -0.08), Vector3.ONE * 0.155, _glow(PEARL, 0.22), Basis.IDENTITY, 9)
	join(k, pearl, Vector4(0, 0, 0, 2.0))


## The bucket of the Well, bigger than a boat, lying where it came down a long time ago.
## Its mouth looks along -Z. About 5 m across.
static func bucket() -> ArrayMesh:
	return mesh("bucket", func(k: MeshKit) -> void:
		var s := Soft.new()
		var turn := Basis(Vector3.RIGHT, -PI / 2)      # its height lies along -Z
		var staves := 18
		for i in staves:
			var a := TAU * i / staves
			var side := Vector3(cos(a), sin(a), 0)
			s.limb(side * 1.72 + Vector3(0, 0, 1.9), side * 2.2 + Vector3(0, 0, -1.9 + 0.12 * (i % 3)), 0.36, 0.42, WOOD.lightened(0.05 * (i % 3)).darkened(0.05), true, 8)
		for hoop: Array in [[-1.25, 2.55], [0.95, 2.27]]:
			s.ring(Vector3(0, 0, hoop[0]), Vector2(hoop[1], hoop[1]), 0.12, BRASS.darkened(0.15), turn, 1.6)
		s.ball(Vector3(0, 0, 1.95), Vector3(1.75, 1.75, 0.2), WOOD.darkened(0.25), Basis.IDENTITY, 9)
		# The handle, fallen forward, and its rope running off across the sand.
		var last := Vector3(-2.35, 0.3, -1.6)
		for i in range(1, 13):
			var a := PI * i / 12.0
			var next := Vector3(-cos(a) * 2.35, 0.3 - sin(a) * 1.75, -1.6 - sin(a) * 1.9)
			s.limb(last, next, 0.1, 0.1, BRASS, true, 7)
			last = next
		s.ball(Vector3(-2.38, 0.3, -1.6), Vector3.ONE * 0.24, BRASS.lightened(0.1), Basis.IDENTITY, 7)
		s.ball(Vector3(2.38, 0.3, -1.6), Vector3.ONE * 0.24, BRASS.lightened(0.1), Basis.IDENTITY, 7)
		# Somebody lives in it now: moss, and a soft light at the back.
		for i in 9:
			var a := 0.5 + i * 0.28
			s.ball(Vector3(cos(a) * 2.3, sin(a) * 2.3, -1.0 + 0.55 * (i % 4)), Vector3(0.46, 0.2, 0.42), Color("5f9c7c").lightened(0.05 * (i % 3)), Basis(Vector3.BACK, a - PI / 2), 6)
		s.ball(Vector3(0, -0.35, 1.45), Vector3(0.62, 0.5, 0.35), _glow(HONEY, 0.7), Basis.IDENTITY, 7)
		join(k, s))


## Small things people once held tight while they wished: a button, a star, a key, a boat.
static func keepsake(which: int) -> ArrayMesh:
	return mesh("keepsake%d" % which, func(k: MeshKit) -> void:
		var s := Soft.new()
		match which:
			0:
				var blue := Color("5fa8c9")
				s.ring(Vector3(0, 0.1, 0), Vector2(0.5, 0.5), 0.12, blue)
				s.ball(Vector3(0, 0.08, 0), Vector3(0.46, 0.07, 0.46), blue.lightened(0.15), Basis.IDENTITY, 8)
				for i in 4:
					var a := TAU * (i + 0.5) / 4.0
					s.ball(Vector3(cos(a) * 0.17, 0.145, sin(a) * 0.17), Vector3(0.07, 0.02, 0.07), blue.darkened(0.45), Basis.IDENTITY, 5)
			1:
				s.star(Vector3(0, 0.5, 0), 0.52, _glow(Color("ffd977"), 0.3), Basis(Vector3.RIGHT, 0.3))
			2:
				s.ring(Vector3(0, 0.09, 0.5), Vector2(0.24, 0.24), 0.08, BRASS)
				s.limb(Vector3(0, 0.09, 0.26), Vector3(0, 0.09, -0.62), 0.07, 0.07, BRASS, true, 8)
				for z: float in [-0.35, -0.55]:
					s.limb(Vector3(0, 0.09, z), Vector3(0.24, 0.09, z), 0.06, 0.055, BRASS, true, 7)
			_:
				s.ball(Vector3(0, 0.16, 0), Vector3(0.3, 0.2, 0.55), Color("d9584a"), Basis.IDENTITY, 8)
				s.ball(Vector3(0, 0.26, 0), Vector3(0.24, 0.12, 0.46), CREAM, Basis.IDENTITY, 7)
				s.limb(Vector3(0, 0.25, 0), Vector3(0, 0.85, 0), 0.03, 0.025, WOOD, true, 6)
				s.drop(Vector3(0.0, 0.32, 0.03), Vector3(0.02, 0.86, 0.12), 0.05, 0.4, CREAM, true, Vector3.RIGHT)
		join(k, s))


# ------------------------------------------------------------------ made from it all

## A belt of warm stones round the Walnut's shell, held by a copper band.
static func line_shell(model: Dictionary, on: bool) -> void:
	var belt: MeshInstance3D = model.get("hearth")
	if belt == null:
		if not on:
			return
		belt = WalnutModel.mesh(model.shell.get_parent(), mesh("hearth", _belt), material(Mode.STILL))
		model["hearth"] = belt
	belt.visible = on


static func _belt(k: MeshKit) -> void:
	var s := Soft.new()
	var tilt := 0.34
	var last := WalnutModel._bowl(0.0, tilt, 0.02)
	for i in range(1, 25):
		var next := WalnutModel._bowl(TAU * i / 24.0, tilt, 0.02)
		s.limb(last, next, 0.026, 0.026, COPPER, false, 6)
		last = next
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		if absf(sin(a) + 1.0) < 0.06:
			continue                     # the bow stays free for its lantern and tools
		var at := WalnutModel._bowl(a, tilt, 0.025)
		var out := Vector3(cos(a), -0.3, sin(a)).normalized()
		var turn := Basis.looking_at(out)
		s.ball(at, Vector3(0.098, 0.082, 0.05), COPPER.darkened(0.12), turn, 6)
		s.ball(at + out * 0.022, Vector3(0.074, 0.06, 0.05), _glow(EMBER.lerp(HONEY, 0.35 * (i % 2)), 0.6), turn, 6)
	join(k, s)


## A round copper kettle on a bowl of warm stones. Its breath turns a little wheel.
static func _kettle(k: MeshKit) -> void:
	var s := Soft.new()
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		s.ball(Vector3(cos(a) * 0.33, 0.06, sin(a) * 0.33), Vector3(0.1, 0.08, 0.1), WOOD.darkened(0.1), Basis.IDENTITY, 6)
	s.limb(Vector3(0, 0.1, 0), Vector3(0, 0.26, 0), 0.36, 0.45, CLAY_LIGHT, false, 18)
	s.ball(Vector3(0, 0.1, 0), Vector3(0.36, 0.05, 0.36), CLAY_LIGHT.darkened(0.15), Basis.IDENTITY, 7)
	s.ring(Vector3(0, 0.27, 0), Vector2(0.45, 0.45), 0.05, SAND)
	for i in 8:
		var a := TAU * i / 8.0
		_stone(s, Vector3(cos(a) * 0.31, 0.3, sin(a) * 0.31), Vector3(0.125, 0.09, 0.115), a)
	s.ball(Vector3(0, 0.56, 0), Vector3(0.36, 0.3, 0.36), COPPER, Basis.IDENTITY, 11)
	s.ball(Vector3(0, 0.43, 0), Vector3(0.345, 0.17, 0.345), COPPER.darkened(0.16), Basis.IDENTITY, 9)
	s.ring(Vector3(0, 0.82, 0), Vector2(0.17, 0.17), 0.03, BRASS)
	# The spout points at the wheel.
	s.chain([Vector3(0, 0.56, -0.28), Vector3(0, 0.66, -0.4), Vector3(0, 0.78, -0.45)], [0.085, 0.062, 0.05], func(_i: int) -> Color: return COPPER.lightened(0.06))
	s.ring(Vector3(0, 0.79, -0.455), Vector2(0.05, 0.05), 0.016, BRASS)
	# A high round handle over the lid.
	var last := Vector3(-0.27, 0.72, 0)
	for i in range(1, 11):
		var a := PI * i / 10.0
		var next := Vector3(-cos(a) * 0.27, 0.72 + sin(a) * 0.34, 0)
		s.limb(last, next, 0.026, 0.026, WOOD if i > 2 and i < 9 else BRASS, true, 7)
		last = next
	# The post with the wheel, and the shining end for a cable.
	for x: float in [-0.13, 0.13]:
		s.limb(Vector3(x, 0.24, -0.44), Vector3(x, 0.98, -0.5), 0.022, 0.02, WOOD, true, 6)
	PowerLooks._pin(k, DeepData.KETTLE_POWER.port + 0.02, 0.0, 0.4)
	s.limb(Vector3(0, 0.26, 0.42), Vector3(0, 0.92, 0.4), 0.034, 0.03, WOOD, true, 7)
	join(k, s)
	var lid := Soft.new()
	lid.ball(Vector3(0, 0.84, 0), Vector3(0.165, 0.055, 0.165), COPPER.lightened(0.14), Basis.IDENTITY, 7)
	lid.ball(Vector3(0, 0.905, 0), Vector3.ONE * 0.036, BRASS, Basis.IDENTITY, 6)
	join(k, lid, Vector4(0, 0.84, 0, 1.0))
	var wheel := Soft.new()
	var hub := Vector3(0, 0.98, -0.5)
	wheel.limb(hub - Vector3.RIGHT * 0.13, hub + Vector3.RIGHT * 0.13, 0.02, 0.02, BRASS, true, 6)
	for i in 8:
		var a := TAU * i / 8.0
		var way := Vector3(0, cos(a), sin(a))
		wheel.ball(hub + way * 0.1, Vector3(0.075, 0.062, 0.018), CREAM if i % 2 else MITTEN, Basis(Vector3.RIGHT, a), 5)
	join(k, wheel, Vector4(hub.x, hub.y, hub.z, 2.0))


static func _steam(k: MeshKit) -> void:
	k.parts = true
	for i in 6:
		var at := Vector3(0, 0.84, -0.46)
		k.away = at
		k.part = (i + 0.5) / 6.0
		k.blob(at, Vector3.ONE * (0.15 + 0.03 * (i % 3)), Color.WHITE, 5, 9)


## A pearl in a round jar with a cork, a rope collar and a loop to carry it by.
static func _wish_lamp(k: MeshKit) -> void:
	var s := Soft.new()
	s.ball(Vector3(0, 0.05, 0), Vector3(0.2, 0.06, 0.2), WOOD, Basis.IDENTITY, 7)
	s.ring(Vector3(0, 0.09, 0), Vector2(0.175, 0.175), 0.028, BRASS)
	s.ball(Vector3(0, 0.34, 0), Vector3.ONE * 0.1, _glow(PEARL, 0.5), Basis.IDENTITY, 9)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var last := Vector3(cos(a) * 0.17, 0.09, sin(a) * 0.17)
		for j in range(1, 7):
			var t := j / 6.0
			var r := 0.17 + 0.055 * sin(PI * t) - 0.05 * t
			var next := Vector3(cos(a) * r, 0.09 + 0.45 * t, sin(a) * r)
			s.limb(last, next, 0.014, 0.014, BRASS, true, 6)
			last = next
	s.ring(Vector3(0, 0.55, 0), Vector2(0.12, 0.12), 0.03, Color("d8c27a"))
	s.ball(Vector3(0, 0.58, 0), Vector3(0.11, 0.045, 0.11), WOOD.lightened(0.16), Basis.IDENTITY, 7)
	s.ring(Vector3(0, 0.655, 0), Vector2(0.055, 0.055), 0.014, BRASS, Basis(Vector3.RIGHT, PI / 2))
	join(k, s)


static func _jar() -> Mesh:
	if not _meshes.has("jar"):
		var ball := SphereMesh.new()
		ball.radius = 0.205
		ball.height = 0.44
		ball.radial_segments = 18
		ball.rings = 10
		_meshes["jar"] = ball
	return _meshes["jar"]


static func _motes(k: MeshKit) -> void:
	var s := Soft.new()
	for i in 7:
		var a := i * 2.4
		s.ball(Vector3(cos(a) * 0.145, -0.16 + 0.05 * i, sin(a) * 0.145), Vector3.ONE * (0.013 + 0.004 * (i % 2)), _glow(HONEY if i % 2 else PEARL, 1.0), Basis.IDENTITY, 4)
	join(k, s)
