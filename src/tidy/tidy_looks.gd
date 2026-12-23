class_name TidyLooks
extends RefCounted
## Models of what gathers and carries: round, warm, and with something that moves. The
## movement itself is in shaders/tidy_parts.gdshader and tidy_shell.gdshader.

const RED := Color("e07a56")
const RED_DEEP := Color("bd5a42")
const CREAM := Color("fbeed6")
const HONEY := Color("dfad72")
const OAK := Color("ac6c43")
const BARK := Color("63413a")
const BRASS := Color("eec06a")
const COPPER := Color("d98850")
const ROPE := Color("dcc58a")
const INK := Color("2a2233")
const CORK := Color("d9a066")
## The rim of a sign for a whole kind, in PackOrder's order: tools, bait, seeds, crops, food, materials, home things, finds.
const KIND_RIMS := [Color("8d98a8"), Color("e58fb0"), Color("8cb45a"), Color("e8963c"), Color("d95f4c"), Color("a87650"), Color("6f8fd8"), Color("4fb0a8")]
const KIND_PICTURES := ["hammer", "weed", "seed_carrot", "carrot", "fish_stew", "plank", "pot", "sea_glass_blue"]

## A shell hangs on an arm to the right of its rope, like a gondola: two that meet pass each other.
const BESIDE := 0.27

enum Mode { STILL, CRAB, CRADLE, WHEEL, SINKING, ORBIT }

static var _mats := {}
static var _meshes := {}
static var _piles: Array[String] = []
static var _pale := {}
static var _shell_mat: ShaderMaterial
static var _line_mat: ShaderMaterial


static func material(mode: Mode) -> ShaderMaterial:
	if not _mats.has(mode):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/tidy_parts.gdshader")
		m.set_shader_parameter("mode", mode)
		_mats[mode] = m
	return _mats[mode]


static func shell_material() -> ShaderMaterial:
	if _shell_mat == null:
		_shell_mat = ShaderMaterial.new()
		_shell_mat.shader = preload("res://shaders/tidy_shell.gdshader")
	return _shell_mat


static func line_material() -> ShaderMaterial:
	if _line_mat == null:
		_line_mat = ShaderMaterial.new()
		_line_mat.shader = preload("res://shaders/tidy_line.gdshader")
	return _line_mat


static func mesh(key: String, build_it: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		_meshes[key] = k.commit()
	return _meshes[key]


# ------------------------------------------------------------------ whole pieces

## Pieces.plain: icons and the ghost in your paws.
static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		TidyData.CRAB:
			k.parts = true
			_crab(k)
			_tool(k, "pick")
		TidyData.CRADLE:
			k.parts = true
			_cradle(k)
		TidyData.LINE:
			_coil(k)
		TidyData.POST:
			_post(k)
			_wheel(k, TidyData.PORTS[TidyData.POST])
		TidyData.BARREL:
			_barrel(k)
		_:
			return false
	return true


## In the world: the same shapes in their moving parts.
static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	match p.kind:
		TidyData.CRAB:
			var tool := tool_for(base, p)
			p.parts["tool"] = tool
			var made := base._mesh(root, mesh("crab_" + tool, func(k: MeshKit) -> void:
				k.parts = true
				_crab(k)
				_tool(k, tool)), material(Mode.CRAB))
			made.extra_cull_margin = 0.5
			Settings.draw_until(made, 85.0)
			p.parts["moves"] = [made]
			base._block(body, Vector3(0, 0.3, 0), Vector3(0.8, 0.6, 0.86))
		TidyData.CRADLE:
			var made := base._mesh(root, Pieces.plain(p.kind), material(Mode.CRADLE))
			made.extra_cull_margin = 0.3
			Settings.draw_until(made, 110.0)
			var log_ := base._mesh(root, mesh("sinking", func(k: MeshKit) -> void:
				var s := Soft.new()
				s.limb(Vector3(-0.36, 0, 0), Vector3(0.34, 0.04, 0.02), 0.09, 0.07, Color("b7a68c"), true, 8)
				s.limb(Vector3(0.05, 0.04, 0), Vector3(0.2, 0.2, -0.1), 0.04, 0.025, Color("a6957b"), true, 6)
				join(k, s)), material(Mode.SINKING))
			log_.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 6.4, 2))
			log_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Settings.draw_until(log_, 60.0)
			p.parts["moves"] = [made, log_]
			# Low enough to climb out of, and nothing in the middle to bump into.
			for i in 3:
				var a := TAU * i / 3.0 + 0.5
				base._block(body, Vector3(cos(a) * 0.74, 0.68, sin(a) * 0.74), Vector3(0.2, 1.36, 0.2))
			base._block(body, Vector3(0, 0.62, 0), Vector3(1.0, 0.5, 1.0))
		TidyData.POST:
			base._mesh(root, mesh("post", _post))
			base._block(body, Vector3(0, 1.0, 0), Vector3(0.3, 2.0, 0.3))
		TidyData.BARREL:
			base._mesh(root, Pieces.plain(p.kind))
			base._block(body, Vector3(0, 0.72, 0), Vector3(1.1, 1.44, 1.1))
			var glass := base._mesh(root, mesh("barrel_glass", func(k: MeshKit) -> void:
				var s := Soft.new()
				var rows: Array = []
				for i in 8:
					var t := i / 7.0
					var r := 0.5 + 0.075 * sin(PI * t)
					var row: Array[Vector3] = []
					for j in 24:
						var a := TAU * j / 24.0
						row.append(Vector3(cos(a) * r, 0.24 + t * 0.98, sin(a) * r))
					rows.append(row)
				s.sheet(rows, func(_i: int, _j: int) -> Color: return Color("bfeef0"), Vector3(0, 0.7, 0))
				join(k, s)), base._tank_glass)
			glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## What it holds: scissors for plants and beds, a pick for rock, a scoop for sand.
static func tool_for(base: Base, p: Base.Piece) -> String:
	var bed := Tidy.bed_near(TidyHands._beds(base), p.pos)
	if bed != null:
		return Tidy.job_at(bed).tool
	return TidyData.work_at(base.world.harvest, Tidy.node_near(base.world.harvest, p.pos)).tool


## Legs stand on a slope the way it goes, no stones needed under them.
static func settle(base: Base, p: Base.Piece, root: Node3D) -> void:
	if absf(base.world.terrain.height(p.pos.x, p.pos.z) - p.pos.y) < 0.35:
		root.basis = base.world.terrain.lean(p.pos.x, p.pos.z, 0.7) * root.basis


static func join(k: MeshKit, soft: Soft, move := Vector4.ZERO) -> void:
	DeepLooks.join(k, soft, move)


## A thin round stick. Its ends need fewer corners than Soft's own.
static func _stick(s: Soft, a: Vector3, b: Vector3, r0: float, r1: float, c: Color) -> void:
	s.limb(a, b, r0, r1, c, false, 8)
	s.ball(a, Vector3.ONE * r0, c, Basis.IDENTITY, 4)
	s.ball(b, Vector3.ONE * r1, c, Basis.IDENTITY, 4)


## A tin crab with a painted shell, a big brass key on top and a basket on its back.
## Looks along +Z, at what it works on.
static func _crab(k: MeshKit) -> void:
	var up := Vector4(0, 0, 0, 1)
	var s := Soft.new()
	s.ball(Vector3(0, 0.33, 0.12), Vector3(0.37, 0.215, 0.29), RED, Basis.IDENTITY, 10)
	s.ball(Vector3(0, 0.255, 0.14), Vector3(0.335, 0.15, 0.27), CREAM, Basis.IDENTITY, 9)
	s.ring(Vector3(0, 0.3, 0.12), Vector2(0.372, 0.295), 0.022, BRASS)
	# Painted freckles, the way tin toys have them.
	for spot: Vector3 in [Vector3(-0.19, 0.47, 0.17), Vector3(0.2, 0.465, 0.12), Vector3(-0.26, 0.42, 0.02), Vector3(0.11, 0.51, 0.24), Vector3(0.27, 0.42, 0.22)]:
		s.ball(spot, Vector3(0.046, 0.02, 0.046), CREAM, Basis(Vector3.BACK, -spot.x * 1.8) * Basis(Vector3.RIGHT, (spot.z - 0.12) * 1.8), 5)
	for x: float in [-1.0, 1.0]:
		_stick(s, Vector3(0.12 * x, 0.46, 0.3), Vector3(0.135 * x, 0.6, 0.35), 0.028, 0.025, RED)
		s.ball(Vector3(0.135 * x, 0.645, 0.355), Vector3.ONE * 0.08, Color("fffaf0"), Basis.IDENTITY, 8)
		# A hood in its own colour behind each eye, so it has a head from every side.
		s.ball(Vector3(0.135 * x, 0.65, 0.332), Vector3(0.088, 0.09, 0.086), RED, Basis.IDENTITY, 8)
		# The eyes follow whoever comes close, and close when it naps.
		var pupil := Soft.new()
		pupil.ball(Vector3(0.137 * x, 0.65, 0.412), Vector3(0.043, 0.05, 0.03), INK, Basis.IDENTITY, 6)
		pupil.ball(Vector3(0.137 * x + 0.015, 0.672, 0.434), Vector3.ONE * 0.013, Color.WHITE, Basis.IDENTITY, 4)
		join(k, pupil, Vector4(0.135 * x, 0.645, 0.355, 7))
		var lid := Soft.new()
		lid.ball(Vector3(0.135 * x, 0.647, 0.357), Vector3(0.09, 0.087, 0.092), RED.lightened(0.1), Basis.IDENTITY, 8)
		for i in 5:
			var a := -0.7 + 0.35 * i
			lid.ball(Vector3(0.135 * x + sin(a) * 0.062, 0.645 - cos(a) * 0.03, 0.357 + cos(a * 0.7) * 0.083), Vector3(0.016, 0.01, 0.012), RED_DEEP.darkened(0.25), Basis.IDENTITY, 4)
		join(k, lid, Vector4(0.135 * x, 0.647, 0.357, 6))
		s.ball(Vector3(0.2 * x, 0.34, 0.375), Vector3(0.045, 0.03, 0.022), Color("f6a9b4"), Basis.IDENTITY, 5)
	_stick(s, Vector3(-0.05, 0.325, 0.418), Vector3(0.0, 0.31, 0.425), 0.011, 0.011, RED_DEEP)
	_stick(s, Vector3(0.0, 0.31, 0.425), Vector3(0.05, 0.325, 0.418), 0.011, 0.011, RED_DEEP)
	# The small claw, held close.
	_stick(s, Vector3(-0.32, 0.32, 0.24), Vector3(-0.42, 0.36, 0.38), 0.05, 0.05, RED)
	s.ball(Vector3(-0.42, 0.42, 0.45), Vector3(0.095, 0.085, 0.11), RED.lightened(0.1), Basis.IDENTITY, 8)
	s.drop(Vector3(-0.45, 0.45, 0.5), Vector3(-0.44, 0.5, 0.66), 0.045, 0.045, RED.lightened(0.16), true)
	s.drop(Vector3(-0.38, 0.41, 0.5), Vector3(-0.37, 0.4, 0.64), 0.04, 0.04, RED.lightened(0.16), true)
	join(k, s, up)
	# A little glass bulb by the key. It glows when sparks do the work.
	var bulb := Soft.new()
	bulb.ball(Vector3(-0.17, 0.555, -0.02), Vector3.ONE * 0.052, MeshKit.glow(Color("ffdf8a"), 0.9), Basis.IDENTITY, 7)
	join(k, bulb, Vector4(0, 0, 0, 5))
	var cap := Soft.new()
	cap.ball(Vector3(-0.165, 0.51, -0.015), Vector3(0.05, 0.03, 0.05), BRASS, Basis.IDENTITY, 6)
	# A woven basket, strapped on behind.
	var weave: Array = []
	for i in 8:
		var row: Array[Vector3] = []
		for n in 18:
			var a := TAU * n / 18.0
			var r := 0.195 + 0.0115 * i + 0.008 * (1.0 if (i + n) % 2 else -1.0)
			row.append(Vector3(cos(a) * r, 0.17 + i * 0.047, sin(a) * r - 0.26))
		weave.append(row)
	cap.sheet(weave, func(i: int, n: int) -> Color: return HONEY if (i + n) % 2 else OAK, Vector3(0, 0.3, -0.26), true, true)
	cap.ring(Vector3(0, 0.51, -0.26), Vector2(0.28, 0.28), 0.036, HONEY.lightened(0.12))
	cap.ball(Vector3(0, 0.2, -0.26), Vector3(0.18, 0.03, 0.18), BARK, Basis.IDENTITY, 7)
	for x: float in [-0.16, 0.16]:
		_stick(cap, Vector3(x, 0.5, -0.05), Vector3(x * 1.1, 0.47, -0.08), 0.022, 0.022, BARK)
	join(k, cap, up)
	for x: float in [-1.0, 1.0]:
		for j in 3:
			var leg := Soft.new()
			var z := -0.1 + j * 0.17
			_stick(leg, Vector3(0.28 * x, 0.25, z), Vector3(0.43 * x, 0.21, z * 1.2), 0.046, 0.04, RED_DEEP.lightened(0.08))
			_stick(leg, Vector3(0.43 * x, 0.21, z * 1.2), Vector3(0.47 * x, 0.045, z * 1.35), 0.043, 0.036, RED_DEEP)       # the knees differ, or they flicker
			leg.ball(Vector3(0.47 * x, 0.035, z * 1.35), Vector3(0.05, 0.035, 0.05), BRASS, Basis.IDENTITY, 6)
			join(k, leg, Vector4(0, 0, 0, 2.02 + 0.12 * j + (0.5 if x > 0.0 else 0.0)))
	# The key: a stem and two round ears, as big as its head.
	var key := Soft.new()
	var hub := Vector3(0, 0.0, 0.08)
	_stick(key, hub + Vector3.UP * 0.5, hub + Vector3.UP * 0.7, 0.032, 0.03, BRASS.darkened(0.12))
	for x: float in [-1.0, 1.0]:
		key.ring(hub + Vector3(0.105 * x, 0.77, 0), Vector2(0.082, 0.082), 0.03, BRASS, Basis(Vector3.RIGHT, PI / 2))
	key.ball(hub + Vector3.UP * 0.75, Vector3.ONE * 0.05, BRASS.lightened(0.1), Basis.IDENTITY, 7)
	join(k, key, Vector4(hub.x, 0.6, hub.z, 4))


## The big claw and what it holds, all turning at the shoulder.
static func _tool(k: MeshKit, tool: String) -> void:
	var hinge := Vector3(0.32, 0.34, 0.22)
	var s := Soft.new()
	var hand := Vector3(0.44, 0.44, 0.44)
	_stick(s, hinge, hand - Vector3(0, 0.03, 0.05), 0.056, 0.056, RED)
	s.ball(hand, Vector3(0.13, 0.115, 0.145), RED.lightened(0.1), Basis.IDENTITY, 9)
	match tool:
		"pick":
			s.drop(hand + Vector3(0.05, 0.04, 0.05), hand + Vector3(0.06, 0.09, 0.22), 0.05, 0.05, RED.lightened(0.18), true)
			_stick(s, hand + Vector3(0, -0.13, 0.09), hand + Vector3(0, 0.42, 0.13), 0.027, 0.03, OAK)
			var head := hand + Vector3(0, 0.42, 0.13)
			s.ball(head, Vector3(0.05, 0.055, 0.075), COPPER.darkened(0.12), Basis.IDENTITY, 7)
			s.drop(head + Vector3(0, 0.0, 0.03), head + Vector3(0, -0.09, 0.27), 0.045, 0.04, COPPER)
			s.drop(head + Vector3(0, 0.0, -0.03), head + Vector3(0, -0.06, -0.21), 0.045, 0.04, COPPER)
		"scoop":
			s.drop(hand + Vector3(0.05, 0.04, 0.05), hand + Vector3(0.06, 0.09, 0.22), 0.05, 0.05, RED.lightened(0.18), true)
			_stick(s, hand + Vector3(0, 0.12, -0.08), hand + Vector3(0, -0.06, 0.3), 0.026, 0.028, OAK)
			s.ball(hand + Vector3(0, 0.13, -0.09), Vector3(0.075, 0.03, 0.03), OAK.lightened(0.1), Basis.IDENTITY, 6)
			s.drop(hand + Vector3(0, -0.03, 0.24), hand + Vector3(0, -0.17, 0.52), 0.115, 0.04, COPPER, true, Vector3.UP)
		_:
			# Its own claw is the best pair of scissors.
			s.drop(hand + Vector3(0.02, 0.05, 0.06), hand + Vector3(0.04, 0.16, 0.36), 0.075, 0.06, RED.lightened(0.18), true)
			s.drop(hand + Vector3(0.0, -0.04, 0.07), hand + Vector3(0.0, -0.02, 0.34), 0.065, 0.055, RED.lightened(0.05), true)
			for i in 4:
				s.ball(hand + Vector3(0.02, 0.075 + 0.008 * i, 0.14 + 0.05 * i), Vector3.ONE * 0.018, CREAM, Basis.IDENTITY, 4)
	join(k, s, Vector4(hinge.x, hinge.y, hinge.z, 3))


## Three bent driftwood arms hold a round net open to whatever comes down.
static func _cradle(k: MeshKit) -> void:
	var s := Soft.new()
	var pale := Color("c4b393")
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var points := [out * 0.66 + Vector3(0, 0.02, 0), out * 0.83 + side * 0.03 + Vector3(0, 0.45, 0), out * 0.86 - side * 0.02 + Vector3(0, 0.92, 0), out * 0.74 + Vector3(0, 1.36, 0)]
		s.chain(points, [0.085, 0.078, 0.066, 0.055], func(n: int) -> Color: return pale.darkened(0.05 * (n % 2)))
		_stick(s, out * 0.84 + Vector3(0, 0.62, 0), out * 0.97 + side * 0.09 + Vector3(0, 0.78, 0), 0.034, 0.02, pale.darkened(0.08))
		# A flat stone holds each foot down.
		s.ball(out * 0.69 + Vector3(0, 0.05, 0), Vector3(0.21, 0.09, 0.19), Color("8f9098").lightened(0.06 * i), Basis(Vector3.UP, a), 7)
		s.ring(out * 0.745 + Vector3(0, 1.3, 0), Vector2(0.075, 0.075), 0.028, ROPE)
	join(k, s)
	var net := Soft.new()
	var rows := [[1.3, 0.76], [1.1, 0.7], [0.92, 0.58], [0.76, 0.42], [0.65, 0.24], [0.6, 0.09]]
	for n in rows.size():
		net.ring(Vector3(0, rows[n][0], 0), Vector2(rows[n][1], rows[n][1]), 0.034 if n == 0 else 0.017, ROPE if n % 2 == 0 else ROPE.darkened(0.1))
	for j in 14:
		var a := TAU * j / 14.0
		for n in rows.size() - 1:
			var turn := 0.11 * n
			var from := Vector3(cos(a + turn) * rows[n][1], rows[n][0], sin(a + turn) * rows[n][1])
			var to := Vector3(cos(a + turn + 0.11) * rows[n + 1][1], rows[n + 1][0], sin(a + turn + 0.11) * rows[n + 1][1])
			net.limb(from, to, 0.013, 0.013, ROPE.darkened(0.05 * (j % 2)), false, 5)
	join(k, net, Vector4(0, 0, 0, 1))
	for i in 5:
		var cork := Soft.new()
		var a := TAU * i / 5.0 + 1.2
		cork.ball(Vector3(cos(a) * 0.76, 1.35, sin(a) * 0.76), Vector3(0.085, 0.075, 0.085), [CORK, Color("e58068"), CREAM][i % 3], Basis.IDENTITY, 7)
		join(k, cork, Vector4(i, 0, 0, 2))


static func _post(k: MeshKit) -> void:
	var s := Soft.new()
	s.ball(Vector3(0, 0.07, 0), Vector3(0.27, 0.11, 0.27), BARK, Basis.IDENTITY, 9)
	s.ball(Vector3(0, 0.14, 0), Vector3(0.2, 0.1, 0.2), OAK, Basis.IDENTITY, 9)
	_stick(s, Vector3(0, 0.1, 0), Vector3(0, 1.86, 0), 0.085, 0.06, OAK)
	for y: float in [0.42, 0.48, 0.54, 1.52, 1.58]:
		s.ring(Vector3(0, y, 0), Vector2(0.083 - y * 0.012, 0.083 - y * 0.012), 0.026, ROPE)
	# A mussel shell keeps the wheel company.
	s.ball(Vector3(0, 2.3, 0), Vector3(0.2, 0.075, 0.17), Color("5b6fa8"), Basis.IDENTITY, 9)
	s.ball(Vector3(0, 2.275, 0), Vector3(0.175, 0.055, 0.15), Color("e9e4f2"), Basis.IDENTITY, 8)
	_stick(s, Vector3(0.0, 1.84, -0.075), Vector3(0.0, 2.27, -0.075), 0.022, 0.022, BRASS)
	_stick(s, Vector3(0.0, 1.84, 0.075), Vector3(0.0, 2.27, 0.075), 0.022, 0.022, BRASS)
	join(k, s)


## The little wheel the rope runs over. Its middle is where the line hooks on.
static func _wheel(k: MeshKit, at := Vector3.ZERO) -> void:
	var s := Soft.new()
	var flat := Basis(Vector3.RIGHT, PI / 2)
	s.ring(at, Vector2(0.105, 0.105), 0.032, COPPER, flat)
	for i in 4:
		var a := TAU * i / 4.0
		s.limb(at, at + Vector3(cos(a), sin(a), 0) * 0.1, 0.014, 0.014, BRASS, false, 6)
	s.ball(at, Vector3(0.036, 0.036, 0.06), BRASS, Basis.IDENTITY, 7)
	join(k, s, Vector4(0, 0, 0, 1))


## The mast a line needs on a chest, a crab or a machine, from the hook down.
static func mast() -> ArrayMesh:
	return mesh("mast", func(k: MeshKit) -> void:
		k.parts = true
		_wheel(k)
		var s := Soft.new()
		for z: float in [-0.062, 0.062]:
			_stick(s, Vector3(0, 0.02, z), Vector3(0, -0.17, z), 0.018, 0.018, BRASS)
		s.ball(Vector3(0, -0.18, 0), Vector3(0.045, 0.035, 0.08), BRASS.darkened(0.08), Basis.IDENTITY, 7)
		s.ball(Vector3(0, -0.2, 0), Vector3.ONE * 0.034, OAK, Basis.IDENTITY, 4)
		join(k, s)
		# The stick is one long piece whose foot goes as far down as it has to.
		for i in 9:
			var a := TAU * i / 9.0
			var b := TAU * (i + 1) / 9.0
			var from := Vector3(cos(a), 0, sin(a))
			var to := Vector3(cos(b), 0, sin(b))
			for corner: Array in [[from, 0], [to, 1], [to, 0], [from, 0], [from, 1], [to, 1]]:
				k.verts.append(corner[0] * (0.034 if corner[1] == 0 else 0.044) + Vector3(0, -0.2 if corner[1] == 0 else -0.65, 0))
				k.norms.append(corner[0])
				k.cols.append(OAK)
				k._moves.append_array([0.0, 0.0, 0.0, 2.0 * corner[1]])
		var foot := Soft.new()
		foot.ball(Vector3(0, -0.64, 0), Vector3(0.085, 0.045, 0.085), BARK, Basis.IDENTITY, 6)
		join(k, foot, Vector4(0, 0, 0, 2)))


## The wheel alone, for a post, which has its own mast.
static func wheel() -> ArrayMesh:
	return mesh("wheel", func(k: MeshKit) -> void:
		k.parts = true
		_wheel(k))


static func rope() -> ArrayMesh:
	return mesh("rope", func(k: MeshKit) -> void:
		for i in 12:
			k.rod(Vector3(i / 12.0, 0, 0), Vector3((i + 1.0) / 12.0, 0, 0), 0.02, 0.02, 6, ROPE, false))


static func collar() -> ArrayMesh:
	return mesh("collar", func(k: MeshKit) -> void:
		var s := Soft.new()
		var flat := Basis(Vector3.BACK, PI / 2)
		s.ring(Vector3.ZERO, Vector2(0.52, 0.52), 0.05, COPPER, flat)
		s.ring(Vector3.ZERO, Vector2(0.46, 0.46), 0.03, BARK, flat)
		for i in 10:
			var a := TAU * i / 10.0
			for x: float in [-0.045, 0.045]:
				s.ball(Vector3(x, cos(a) * 0.52, sin(a) * 0.52), Vector3.ONE * 0.026, BRASS, Basis.IDENTITY, 4)
		join(k, s))


static func heart() -> ArrayMesh:
	return mesh("heart", func(k: MeshKit) -> void:
		var s := Soft.new()
		s.heart(Vector3.ZERO, 0.085, MeshKit.glow(Color("ff8fa6"), 0.35))
		join(k, s))


## Half a walnut on two strings, hanging from its own small wheel.
static func nutshell() -> ArrayMesh:
	return mesh("nutshell", func(k: MeshKit) -> void:
		var s := Soft.new()
		var rows: Array = []
		for i in 7:
			var t := PI * 0.5 * (1.0 + i / 6.0)
			var row: Array[Vector3] = []
			for j in 18:
				var a := TAU * j / 18.0
				var bump := 1.0 + 0.035 * sin(a * 6.0) * sin(t * 2.0)
				row.append(Vector3(cos(a) * sin(t) * 0.235 * bump, -0.36 + cos(t) * 0.15, BESIDE + sin(a) * sin(t) * 0.18 * bump))
			rows.append(row)
		s.sheet(rows, func(i: int, j: int) -> Color: return Color("b9834f").darkened(0.09 * ((i + j) % 2)), Vector3(0, -0.36, BESIDE), true, true)
		s.ring(Vector3(0, -0.36, BESIDE), Vector2(0.235, 0.18), 0.02, Color("8a5a34"))
		for x: float in [-1.0, 1.0]:
			s.limb(Vector3(0.21 * x, -0.355, BESIDE), Vector3(0.012 * x, -0.09, BESIDE), 0.011, 0.011, ROPE, false, 5)
		# A brass arm from the little wheel on the rope out to the strings.
		_stick(s, Vector3(0, 0.0, 0.02), Vector3(0, 0.0, BESIDE), 0.016, 0.016, BRASS)
		_stick(s, Vector3(0, 0.0, BESIDE), Vector3(0, -0.09, BESIDE), 0.016, 0.02, BRASS)
		s.ring(Vector3(0, 0.005, 0), Vector2(0.05, 0.05), 0.017, COPPER, Basis(Vector3.RIGHT, PI / 2))
		join(k, s))


## What lies in the nutshell: the thing itself, small, one or a little heap.
static func goods(item: String, heap: bool) -> ArrayMesh:
	return mesh("goods:%s:%s" % [item, heap], func(k: MeshKit) -> void:
		var from := FishMesh.get_mesh(item.trim_prefix("fish:").to_int()) if item.begins_with("fish:") else Items.mesh_of(item)
		var box := from.get_aabb()
		var size := (0.3 if item.begins_with("fish:") else 0.26) / maxf(maxf(box.size.x, box.size.z), box.size.y * 0.8)
		var spots := [Vector3(-0.075, 0, 0.02), Vector3(0.08, 0, -0.03), Vector3(0.0, 0.1, 0.01)] if heap else [Vector3(0, 0.01, 0)]
		for i in spots.size():
			var turn := Basis(Vector3.UP, i * 2.1 + 0.4).scaled(Vector3.ONE * size * (0.8 if heap else 1.0))
			var at: Vector3 = spots[i] + Vector3(0, -0.45, BESIDE) - turn * Vector3(box.get_center().x, box.position.y, box.get_center().z)
			bake(k, from, Transform3D(turn, at)))


## Copies a mesh into a kit, moved and turned.
static func bake(k: MeshKit, from: Mesh, at: Transform3D) -> void:
	for n in from.get_surface_count():
		var arrays := from.surface_get_arrays(n)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var cols: Variant = arrays[Mesh.ARRAY_COLOR]
		var index: Variant = arrays[Mesh.ARRAY_INDEX]
		var turn := at.basis.orthonormalized()
		var count: int = index.size() if index is PackedInt32Array and not index.is_empty() else verts.size()
		for i in count:
			var v: int = index[i] if index is PackedInt32Array and not index.is_empty() else i
			k.verts.append(at * verts[v])
			k.norms.append(turn * norms[v])
			k.cols.append(cols[v] if cols is PackedColorArray and not cols.is_empty() else Color("d9b483"))


static func _coil(k: MeshKit) -> void:
	var s := Soft.new()
	for i in 4:
		s.ring(Vector3(0, -0.2 + i * 0.075, 0), Vector2(0.36 - 0.012 * i, 0.36 - 0.012 * i), 0.055, ROPE if i % 2 else ROPE.darkened(0.12))
	join(k, s)
	bake(k, nutshell(), Transform3D(Basis(Vector3.UP, 0.5).scaled(Vector3.ONE * 1.25), Vector3(0, 0.52, 0)))


## A glass barrel on a wooden foot, with a lid that lets the line in.
static func _barrel(k: MeshKit) -> void:
	var s := Soft.new()
	s.ball(Vector3(0, 0.1, 0), Vector3(0.6, 0.12, 0.6), BARK, Basis.IDENTITY, 10)
	s.ring(Vector3(0, 0.2, 0), Vector2(0.52, 0.52), 0.075, OAK)
	s.ball(Vector3(0, 0.24, 0), Vector3(0.49, 0.055, 0.49), Color("f0dca8"), Basis.IDENTITY, 9)
	for i in 5:
		var a := i * 1.31 + 0.3
		s.ball(Vector3(cos(a) * 0.3, 0.29, sin(a) * 0.3), Vector3(0.055, 0.035, 0.05), [Color("93949c"), Color("e9a3a8"), Color("f7efe0")][i % 3], Basis.IDENTITY, 5)
	# Two ribbons of weed, so it's nice in there.
	for i in 2:
		var root := Vector3(0.24 - 0.5 * i, 0.27, -0.12 + 0.2 * i)
		s.chain([root, root + Vector3(0.05, 0.2, 0.02), root + Vector3(-0.03, 0.4, 0), root + Vector3(0.03, 0.58, 0.02)], [0.03, 0.032, 0.026, 0.012], func(n: int) -> Color: return Color("6fae5c").lightened(0.07 * n))
	for y: float in [0.5, 0.96]:
		s.ring(Vector3(0, y, 0), Vector2(0.575, 0.575), 0.026, BRASS)
	s.ring(Vector3(0, 1.22, 0), Vector2(0.52, 0.52), 0.06, OAK)
	s.ring(Vector3(0, 1.28, 0), Vector2(0.4, 0.4), 0.075, HONEY)
	s.ring(Vector3(0, 1.32, 0), Vector2(0.25, 0.25), 0.065, HONEY.darkened(0.08))
	join(k, s)


# ------------------------------------------------------------------ what changes

## After Base has new data for a piece: signs on chests, what lies in a basket, the pace.
static func dress(base: Base, p: Base.Piece) -> void:
	if p.node == null or Net.dedicated:
		return
	if Base.is_store(p.kind) or Base.is_machine(p.kind):
		_sign(base, p)
	elif p.kind in TidyData.GATHERERS:
		_pile(base, p)
		for part: MeshInstance3D in p.parts.get("moves", []) + ([p.parts.pile] if p.parts.has("pile") else []):
			part.set_instance_shader_parameter("pace", float(p.data.get("pace", 1)))
	elif p.kind == TidyData.BARREL:
		_swimmers(base, p)


## On the lid of a chest or the kiln's chimney; other machines get a pole of their own at a
## back corner, so nothing hangs in the air or in the fire.
static func sign_at(kind: String) -> Vector3:
	var size: Vector3 = Pieces.LIST[kind].get("size", Vector3.ONE)
	if on_lid(kind):
		return Vector3(0, size.y + 0.19, -size.z * 0.18)
	return Vector3(-size.x * 0.42, clampf(size.y + 0.25, 1.15, 2.1), -size.z * 0.5 - 0.02)


static func on_lid(kind: String) -> bool:
	return Base.is_store(kind) or kind == "kiln"


static func sign_picture(sign: String) -> String:
	if sign.begins_with("kind:"):
		return KIND_PICTURES[clampi(sign.trim_prefix("kind:").to_int(), 0, KIND_PICTURES.size() - 1)]
	return sign


## A round board over the lid with the picture on it. A whole kind has a coloured rim with beads.
static func _sign(base: Base, p: Base.Piece) -> void:
	var sign := str(p.data.get("wants", ""))
	if p.parts.get("sign_is", "") == sign and (sign.is_empty() or p.parts.has("sign")):
		return
	p.parts["sign_is"] = sign
	if p.parts.has("sign"):
		p.parts.sign.queue_free()
		p.parts.erase("sign")
	if sign.is_empty() or not sign.begins_with("kind:") and not Items.LIST.has(sign):
		return
	var kind := sign.trim_prefix("kind:").to_int() if sign.begins_with("kind:") else -1
	var holder := Node3D.new()
	holder.position = sign_at(p.kind)
	p.node.add_child(holder)
	p.parts["sign"] = holder
	var tall := 0.42 if on_lid(p.kind) else snappedf(holder.position.y, 0.05)
	var pole := base._mesh(holder, mesh("sign_pole:%.2f" % tall, func(k: MeshKit) -> void:
		var s := Soft.new()
		_stick(s, Vector3(0, -0.2, -0.03), Vector3(0, -tall, -0.03), 0.028, 0.034, BARK)
		if tall > 0.5:
			s.ball(Vector3(0, -tall + 0.03, -0.03), Vector3(0.1, 0.05, 0.1), BARK, Basis.IDENTITY, 6)
		join(k, s)))
	pole.set_meta("keep_color", true)
	Settings.draw_until(pole, 45.0)
	var face_ := Node3D.new()
	face_.rotation.x = -0.16
	holder.add_child(face_)
	var picture := sign_picture(sign)
	var pale := _is_pale(picture)
	var board := base._mesh(face_, mesh("sign:%d:%s" % [kind, pale], func(k: MeshKit) -> void: _board(k, kind, pale)))
	board.set_meta("keep_color", true)
	var art := base._mesh(face_, mesh("art:" + picture, func(k: MeshKit) -> void:
		var from := Items.mesh_of(picture)
		var box := from.get_aabb()
		var turn := Basis.from_euler(Vector3(0.35, 0.55, 0))
		# As big as fits inside the rim, and pressed nearly flat, like something carved.
		var seen := (Transform3D(turn, Vector3.ZERO) * box).size
		var size := 0.37 / maxf(Vector2(seen.x, seen.y).length() * 0.86, 0.01)
		var shape := Basis.from_scale(Vector3(size, size, size * 0.42)) * turn
		bake(k, from, Transform3D(shape, -(shape * box.get_center())))))
	art.position = Vector3(0, 0.0, 0.075)
	art.set_meta("keep_color", true)
	for m: MeshInstance3D in [board, art]:
		Settings.draw_until(m, 45.0)


## Sand, glass and flour are lost on cream, so they get a slate-blue board.
static func _is_pale(item: String) -> bool:
	if not _pale.has(item):
		var sum := 0.0
		var count := 0
		var from := Items.mesh_of(item)
		for n in from.get_surface_count():
			var cols: Variant = from.surface_get_arrays(n)[Mesh.ARRAY_COLOR]
			if cols is PackedColorArray:
				for i in range(0, cols.size(), 3):
					sum += cols[i].get_luminance()
					count += 1
		_pale[item] = count > 0 and sum / count > 0.72
	return _pale[item]


static func _board(k: MeshKit, kind: int, pale := false) -> void:
	var s := Soft.new()
	var flat := Basis(Vector3.RIGHT, PI / 2)
	s.ball(Vector3.ZERO, Vector3(0.225, 0.225, 0.035), Color("5f8c98") if pale else CREAM, Basis.IDENTITY, 11)
	var rim: Color = KIND_RIMS[kind] if kind >= 0 else OAK
	s.ring(Vector3.ZERO, Vector2(0.225, 0.225), 0.032, rim, flat)
	if kind >= 0:
		for i in 8:
			var a := TAU * i / 8.0
			s.ball(Vector3(cos(a), sin(a), 0) * 0.232 + Vector3(0, 0, 0.018), Vector3.ONE * 0.03, rim.lightened(0.35), Basis.IDENTITY, 5)
	join(k, s)


## The first few things in a basket, and more of them as it fills.
static func _pile(base: Base, p: Base.Piece) -> void:
	var out: Dictionary = p.data.get("out", {})
	var shown: Array = []
	var room := 6 if p.kind == TidyData.CRADLE else 4
	var full := clampi(ceili(Tidy.held(out) * room / float(TidyData.BASKET[p.kind])), 0, room)
	var kinds: Array = out.keys().filter(func(item: Variant) -> bool: return item is String and Items.LIST.has(item))
	for i in full:
		if not kinds.is_empty():
			shown.append(kinds[i % kinds.size()])
	# Each new thing hops from the rock into the basket, in front of whoever is near.
	var had: Dictionary = p.parts.get("pile_was", {})
	if p.parts.has("pile_was") and p.kind == TidyData.CRAB:
		for item: Variant in kinds:
			if int(out[item]) > int(had.get(item, 0)):
				base.tidy.view.hop_in(p, item)
				break
	p.parts["pile_was"] = out.duplicate()
	if p.parts.get("pile_is", []) == shown:
		return
	p.parts["pile_is"] = shown
	if p.parts.has("pile"):
		p.parts.pile.queue_free()
		p.parts.erase("pile")
	if shown.is_empty():
		return
	var cradle := p.kind == TidyData.CRADLE
	var key := "pile:%s:%s" % [cradle, ",".join(shown)]
	# Heaps come in endless mixtures, so only the last few are kept.
	if not _meshes.has(key):
		_piles.append(key)
		if _piles.size() > 32:
			_meshes.erase(_piles.pop_front())
	var pile := base._mesh(p.node, mesh(key, func(k: MeshKit) -> void:
		k.parts = true
		for i in shown.size():
			var from := Items.mesh_of(shown[i])
			var box := from.get_aabb()
			var size := (0.36 if cradle else 0.25) / maxf(box.size[box.size.max_axis_index()], 0.01)
			var a := i * 2.4 + 0.5
			var ring := (0.17 if cradle else 0.09) * (1.0 if i < 4 else 0.35)
			# In the net everything lies above its belly, so nothing sticks out below.
			var at := Vector3(cos(a) * ring, (0.88 if cradle else 0.44) + 0.055 * i, sin(a) * ring + (0.0 if cradle else -0.26))
			var turn := Basis.from_euler(Vector3(0.4 * sin(a), a * 1.7, 0.3 * cos(a))).scaled(Vector3.ONE * size)
			var was := k.verts.size()
			bake(k, from, Transform3D(turn, at - turn * box.get_center()))
			for n in k.verts.size() - was:
				k._moves.append_array([0.0, 0.0, 0.0, 1.0])), material(Mode.CRADLE if cradle else Mode.CRAB))
	Settings.draw_until(pile, 60.0)
	p.parts["pile"] = pile


## Up to eight of the fish in a barrel, each on its own round.
static func _swimmers(base: Base, p: Base.Piece) -> void:
	var fish: Array = p.data.get("fish", [])
	var shown: Array = fish.slice(0, 8).map(func(f: Dictionary) -> int: return int(f.species))
	if p.parts.get("swim_is", []) == shown:
		return
	p.parts["swim_is"] = shown
	if p.parts.has("swim"):
		p.parts.swim.queue_free()
	var pen := Node3D.new()
	p.node.add_child(pen)
	p.parts["swim"] = pen
	for i in shown.size():
		var from := FishMesh.get_mesh(shown[i])
		var box := from.get_aabb()
		var one := base._mesh(pen, from, material(Mode.ORBIT))
		var size := 0.3 / maxf(box.size[box.size.max_axis_index()], 0.01)
		one.scale = Vector3.ONE * size
		one.extra_cull_margin = 1.0
		# The numbers are in the fish's own size, so they are scaled back here.
		one.set_instance_shader_parameter("orbit", Vector4((0.24 + 0.05 * (i % 3)) / size, (0.45 + 0.085 * i) / size, i * 2.4, 0.55 + 0.07 * (i % 4)))
		Settings.draw_until(one, 40.0)
