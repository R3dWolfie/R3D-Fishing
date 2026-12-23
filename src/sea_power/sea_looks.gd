class_name SeaLooks
## Shapes for sparks on the sea floor: a snail holding a sun leaf, warm springs and their
## caps, a pot with a face, jars, lamps and a stone fish that blows bubbles. Moving parts
## are one mesh each and shaders/sea_power.gdshader moves them on the shared clock.

const SHADER := preload("res://shaders/sea_power.gdshader")
const CLAY := Color("c07a58")
const CLAY_LIGHT := Color("dba077")
const CLAY_DARK := Color("8d5443")
const COPPER := Color("d08a5a")
const BRASS := Color("edbb75")
const CREAM := Color("fbeed3")
const PEACH := Color("f6c9a0")
const CORAL := Color("e98672")
const ROSE := Color("e9a6b8")
const LILAC := Color("cdb2ea")
const MOSS := Color("5f9c7c")
const SEA := Color("78ccc2")
const STRAW := Color("dcb878")
const STRAW_DARK := Color("b98e55")
const INK := Color("3a2630")
const STONE := Color("8d8a92")
const EMBER := Color("ff8a45")
const HONEY := Color("ffc36b")
const SPARK := Color("aef5b8")
const WHITE := Color("fffaf0")
const HANG := 1.45                   # how high wall things hang
const LEAF_R := 1.3
const MAKING := 0.1                  # tenths to sparks

enum Mode { STILL, LEAF, CAP, POT, JELLY, FISH, EMBER, MINNOW }

static var _materials := {}
static var _meshes := {}
static var _breath: ShaderMaterial
static var _fill: ShaderMaterial
static var _dial: ShaderMaterial
static var _shell: ShaderMaterial


static func material(mode: Mode) -> ShaderMaterial:
	if not _materials.has(mode):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("mode", mode)
		_materials[mode] = m
	return _materials[mode]


static func breath() -> ShaderMaterial:
	if _breath == null:
		_breath = ShaderMaterial.new()
		_breath.shader = preload("res://shaders/sea_breath.gdshader")
	return _breath


static func fill() -> ShaderMaterial:
	if _fill == null:
		_fill = ShaderMaterial.new()
		_fill.shader = preload("res://shaders/spark_fill.gdshader")
	return _fill


static func mesh(key: String, build_it: Callable, moving := true) -> ArrayMesh:
	if not _meshes.has(key):
		var k := MeshKit.new()
		k.parts = moving
		build_it.call(k)
		_meshes[key] = k.commit()
	return _meshes[key]


static func _part(k: MeshKit, soft: Soft, part: float, about := Vector3.ZERO) -> void:
	DeepLooks.join(k, soft, Vector4(about.x, about.y, about.z, part))


static func _glow(c: Color, amount := 0.8) -> Color:
	return MeshKit.glow(c, amount)


## A bent tube through these points. Round ends only where it starts and stops: a ball at
## every joint would cost ten times as much, and nobody sees it.
static func _tube(s: Soft, points: Array[Vector3], r: float, c: Color, sides := 7, thin := 1.0) -> void:
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var wide := lerpf(r, r * thin, float(i) / points.size())
		var next := lerpf(r, r * thin, float(i + 1) / points.size())
		var over := (b - a).normalized() * wide * 0.35
		s.limb(a - over, b + over, wide, next, c, false, sides)
	s.ball(points[0], Vector3.ONE * r, c, Basis.IDENTITY, 5)
	s.ball(points[-1], Vector3.ONE * r * thin, c, Basis.IDENTITY, 5)


# ------------------------------------------------------------------ what others ask for

## A piece on its own, for icons and the one you're about to place.
static func sample(kind: String) -> ArrayMesh:
	return mesh("sample:" + kind, _sample.bind(kind), false)


## For Pieces.plain, wherever a piece is drawn without its moving parts.
static func build(k: MeshKit, kind: String) -> bool:
	if not SeaPower.PIECES.has(kind):
		return false
	_sample(k, kind)
	return true


static func _sample(k: MeshKit, kind: String) -> void:
	_still(k, kind)
	match kind:
		SeaPower.LEAF:
			var up := MeshKit.new()
			up.parts = true
			_leaf(up)
			for i in up.verts.size():
				up.verts[i] = up.verts[i] * 0.62 + Vector3(0.12, 1.62, 0)
			k.verts.append_array(up.verts)
			k.norms.append_array(up.norms)
			k.cols.append_array(up.cols)
			var s := Soft.new()
			s.limb(Vector3(0, 0.86, 0), Vector3(0.12, 1.6, 0), 0.02, 0.02, BRASS, false, 6)
			DeepLooks.join(k, s)
		SeaPower.CAP:
			_cap(k)
			_cap_wheel(k)
		SeaPower.POT:
			_pot(k, false)
		SeaPower.GRANNY, SeaPower.POCKET:
			var s := Soft.new()
			if kind == SeaPower.GRANNY:
				s.ball(Vector3(0, 0.78, 0), Vector3(0.66, 0.6, 0.66), _glow(SPARK, 0.5), Basis.IDENTITY, 10)
			else:
				s.ball(Vector3(0, 0.2, 0), Vector3(0.155, 0.15, 0.155), _glow(SPARK, 0.6), Basis.IDENTITY, 8)
			DeepLooks.join(k, s)
		SeaPower.DIAL:
			var s := Soft.new()
			var face := Vector3(0, HANG, 0.10)
			s.ball(face, Vector3(0.40, 0.40, 0.012), HONEY, Basis.IDENTITY, 10)
			for x: float in [-0.10, 0.10]:
				s.ball(face + Vector3(x, 0.05, 0.015), Vector3(0.040, 0.042, 0.01), INK, Basis.IDENTITY, 6)
				s.ball(face + Vector3(x * 1.65, -0.03, 0.012), Vector3(0.034, 0.024, 0.008), CORAL, Basis.IDENTITY, 5)
			s.arc(Transform3D(Basis.IDENTITY, face + Vector3(0, -0.02, 0.015)), Vector2(0.075, 0.065), PI, TAU, 0.012, INK, 7)
			DeepLooks.join(k, s)
		SeaPower.JELLY:
			_jelly(k)
		SeaPower.BASKET:
			_stones(k)
		SeaPower.FISH:
			_bubble_fish(k)


## The model and what's solid about it.
static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var kind := p.kind
	var fixed := mesh("still:" + kind, func(k: MeshKit) -> void: _still(k, kind), false)
	if fixed.get_surface_count() > 0:
		base._mesh(root, fixed)
	var own := fposmod(p.id * 1.618, 6.28)
	match kind:
		SeaPower.LEAF:
			var high := SeaPower.leaf_at(p.pos).y - p.pos.y
			var moving := base._mesh(root, mesh("leaf", func(k: MeshKit) -> void:
				_leaf_line(k)
				_leaf(k)), material(Mode.LEAF))
			moving.set_instance_shader_parameter("sea_state", Vector4(0, 1.0 if SeaPower.leaf_depth(p.pos) <= 0.0 else 0.0, high, own))
			moving.custom_aabb = AABB(Vector3(-2.2, 0, -2.2), Vector3(4.4, high + 1.4, 4.4))
			moving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.parts["sea_moving"] = moving
			p.parts["sea_base"] = base
			p.parts["sea_state"] = Vector4(0, 1.0 if SeaPower.leaf_depth(p.pos) <= 0.0 else 0.0, high, own)
			base._block(body, Vector3(0, 0.42, 0), Vector3(0.86, 0.84, 0.5))
		SeaPower.CAP:
			_moving(base, p, root, mesh("cap", _cap), Mode.CAP, own)
			var wheel := base._mesh(root, mesh("cap_wheel", _cap_wheel), material(Mode.CAP))
			wheel.set_instance_shader_parameter("sea_state", Vector4(1, 0, 0, own))
			p.parts["sea_wheel"] = wheel
			_bubbles(base, p, root, Vector3(0.62, 1.12, 0), 5.0, 0.5, 9, 0.0)
			base._block(body, Vector3(0, 0.62, 0), Vector3(1.3, 1.24, 1.3))
			p.parts["light"] = base._glow(root, Vector3(0, 0.7, 0.9), HONEY, 5.0, 0.9)
		SeaPower.POT:
			_moving(base, p, root, mesh("pot", _pot), Mode.POT, own)
			p.parts["light"] = base._glow(root, Vector3(0, 0.55, 0.85), EMBER, 4.5, 0.0)
			base._block(body, Vector3(0, 0.55, 0), Vector3(0.96, 1.1, 0.96))
		SeaPower.GRANNY:
			var sparks := base._mesh(root, mesh("granny_fill", func(k: MeshKit) -> void:
				var s := Soft.new()
				s.ball(Vector3(0, 0.80, 0), Vector3(0.70, 0.64, 0.70), Color.WHITE, Basis.IDENTITY, 14)
				DeepLooks.join(k, s), false), fill())
			sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.parts["sea_fill"] = [sparks, 0.17, 1.42, own]
			_glass(base, root, "granny_glass", Vector3(0, 0.80, 0), Vector3(0.755, 0.69, 0.755))
			p.parts["light"] = base._glow(root, Vector3(0, 1.3, 0.7), SPARK, 7.0, 0.0)
			base._block(body, Vector3(0, 0.75, 0), Vector3(1.35, 1.5, 1.35))
			base._block(body, Vector3(0, 1.6, 0), Vector3(0.4, 0.34, 0.4))
		SeaPower.POCKET:
			var sparks := base._mesh(root, mesh("pocket_fill", func(k: MeshKit) -> void:
				var s := Soft.new()
				s.ball(Vector3(0, 0.2, 0), Vector3(0.155, 0.15, 0.155), Color.WHITE, Basis.IDENTITY, 10)
				DeepLooks.join(k, s), false), fill())
			sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.parts["sea_fill"] = [sparks, 0.05, 0.35, own]
			_glass(base, root, "pocket_glass", Vector3(0, 0.2, 0), Vector3(0.175, 0.168, 0.175))
			p.parts["light"] = base._glow(root, Vector3(0, 0.34, 0), SPARK, 6.0, 0.0)
			base._block(body, Vector3(0, 0.23, 0), Vector3(0.36, 0.46, 0.36))
		SeaPower.DIAL:
			var quad := QuadMesh.new()
			quad.size = Vector2.ONE * 0.82
			if _dial == null:
				_dial = ShaderMaterial.new()
				_dial.shader = preload("res://shaders/home_dial.gdshader")
			var face := base._mesh(root, quad, _dial)
			face.position = Vector3(0, HANG, 0.075)
			face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			face.set_instance_shader_parameter("dial_flow", Vector4.ZERO)
			p.parts["dial"] = face
			base._block(body, Vector3(0, HANG, 0), Vector3(1.0, 1.0, 0.14))
		SeaPower.JELLY:
			_moving(base, p, root, mesh("jelly", _jelly), Mode.JELLY, own)
			p.parts["light"] = base._glow(root, Vector3(0, 1.35, 0), Color("ffd3dc"), 7.5, 0.0)
			base._block(body, Vector3(0, 0.14, 0), Vector3(0.5, 0.28, 0.5))
			base._block(body, Vector3(0, 1.4, 0), Vector3(0.5, 0.5, 0.5))
		SeaPower.BASKET:
			_moving(base, p, root, mesh("basket_stones", _stones), Mode.EMBER, own)
			p.parts["light"] = base._glow(root, Vector3(0, 0.75, 0), Color("ffa565"), 6.5, 0.0)
			base._block(body, Vector3(0, 0.3, 0), Vector3(0.92, 0.6, 0.92))
		SeaPower.FISH:
			_moving(base, p, root, mesh("bubble_fish", _bubble_fish), Mode.FISH, own)
			var air := _bubbles(base, p, root, Vector3(0, 1.16, 0.05), 7.0, 1.15, 60, 0.0)
			air.set_instance_shader_parameter("flow", 0.0)
			p.parts["sea_air"] = air
			p.parts["sea_base"] = base
			base._block(body, Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.8))


static func _moving(base: Base, p: Base.Piece, root: Node3D, shape: Mesh, mode: Mode, own: float) -> MeshInstance3D:
	var node := base._mesh(root, shape, material(mode))
	node.extra_cull_margin = 0.5
	p.parts["sea_moving"] = node
	p.parts["sea_state"] = Vector4(0, -10.0, 0, own)
	node.set_instance_shader_parameter("sea_state", p.parts.sea_state)
	return node


static func _glass(base: Base, root: Node3D, key: String, at: Vector3, size: Vector3) -> void:
	if _shell == null:
		_shell = ShaderMaterial.new()
		_shell.shader = preload("res://shaders/sea_glass.gdshader")
	var glass := base._mesh(root, mesh(key, func(k: MeshKit) -> void:
		var s := Soft.new()
		s.ball(at, size, Color.WHITE, Basis.IDENTITY, 14)
		DeepLooks.join(k, s), false), _shell)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A stream of bubbles from a mouth: `n` of them up to `high` metres.
static func _bubbles(_base: Base, _p: Base.Piece, root: Node3D, from: Vector3, high: float, wide: float, n: int, puffs: float) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = _stream(n, puffs, n * 7 + 3)
	for i in n:
		node.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(wide, high, wide)), Vector3.ZERO))
	node.position = from
	node.material_override = breath()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-1.5, -0.2, -1.5), Vector3(3, high + 1.0, 3))
	Settings.draw_until(node, 45.0)
	root.add_child(node)
	return node


## The few bubbles that catch at your own snout while you breathe from a stream.
static func snout_bubbles(under: Node) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = _stream(9, 0.0, 77)
	for i in 9:
		node.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.17, 0.30, 0.17)), Vector3.ZERO))
	node.material_override = breath()
	node.set_instance_shader_parameter("hurry", 0.17)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	under.add_child(node)
	return node


## A steady column of round bubbles, for the reef's streams.
static func wild_bubbles(under: Node) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = _stream(26, 0.0, 41)
	for i in 26:
		node.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.75, 5.8, 0.75)), Vector3.ZERO))
	node.material_override = breath()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 8, 4))
	under.add_child(node)
	return node


static func _stream(n: int, puffs: float, from: int) -> MultiMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = from
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	mm.mesh = quad
	mm.instance_count = n
	for i in n:
		var kind := 1.0 if i >= int(n * puffs) else 0.0
		mm.set_instance_custom_data(i, Color(fposmod(i * 0.61803, 1.0), rng.randf(), rng.randf(), kind))
	return mm


## Under the low side of a piece on a slope: a ring of smooth stones with one flat on top.
static func footing(wide: float, low: float) -> ArrayMesh:
	var s := Soft.new()
	s.ball(Vector3(0, low * 0.45, 0), Vector3(wide * 1.02, maxf(0.06, -low * 0.55), wide * 1.02), STONE, Basis.IDENTITY, 10)
	for i in 9:
		var a := TAU * i / 9.0
		var tall := maxf(0.09, -low * 0.5)
		s.ball(Vector3(cos(a) * wide * 0.88, low + tall * 0.75, sin(a) * wide * 0.88), Vector3(wide * 0.30, tall, wide * 0.26), STONE.lightened(0.05 * (i % 3)).darkened(0.06), Basis(Vector3.UP, -a), 7)
	return s.commit()


# ------------------------------------------------------------------ how it's doing

static func dress(base: Base, p: Base.Piece) -> void:
	match p.kind:
		SeaPower.POT:
			_fill_pot(base, p)


## A room's own light: it shines brighter and further while there are sparks, and comes up
## softly, so you see the whole home wake when something starts to give.
static func room(p: Base.Piece, served: float) -> void:
	var light: OmniLight3D = p.parts.room_light
	# By day the sun comes in too, and both together washed the colours out.
	var energy := lerpf(1.1, lerpf(1.9, 1.35, Clock.sun()), served)
	if absf(float(p.parts.get("room_shine", 1.1)) - energy) < 0.03:
		return
	p.parts["room_shine"] = energy
	if not light.is_inside_tree():
		light.light_energy = energy
		light.omni_range = lerpf(5.5, 7.5, served)
		return
	var t := light.create_tween().set_parallel()
	t.tween_property(light, "light_energy", energy, 0.9).set_trans(Tween.TRANS_SINE)
	t.tween_property(light, "omni_range", lerpf(5.5, 7.5, served), 0.9)


static func reading(p: Base.Piece, row: Vector4i, time: float) -> void:
	var state: Vector4 = p.parts.get("sea_state", Vector4.ZERO)
	var glow := row.y * 0.01
	match p.kind:
		SeaPower.LEAF, SeaPower.CAP:
			glow = clampf(row.x * MAKING / 7.0, 0.0, 1.0)
			if p.kind == SeaPower.LEAF and p.parts.has("sea_base"):
				# Under a floor somebody built later it hangs low, instead of growing through.
				var high := SeaPower.leaf_at(p.pos).y - p.pos.y
				state.z = SeaPower.clear_above(p.parts.sea_base, p.pos, high)
				state.y = 1.0 if SeaPower.leaf_depth(p.pos) <= 0.0 and state.z >= high else 0.0
			if p.parts.has("sea_wheel"):
				_spin(p, 0.5 + row.x * MAKING * 0.32, time)
		SeaPower.POT:
			glow = 1.0 if row.x > 0 else 0.0
			if p.parts.has("light"):
				p.parts.light.light_energy = 1.0 if row.x > 0 else 0.0
				p.parts.light.visible = row.x > 0
		SeaPower.GRANNY, SeaPower.POCKET:
			if p.parts.has("sea_fill"):
				var part: Array = p.parts.sea_fill
				var share := row.z * 0.01
				part[0].visible = row.z > 0
				part[0].set_instance_shader_parameter("fill_state", Vector4(share, part[1], part[2], part[3]))
				p.parts.light.light_energy = (0.35 + 0.75 * share) if row.z > 0 else 0.0
				p.parts.light.visible = row.z > 0
			return
		SeaPower.JELLY, SeaPower.BASKET:
			if p.parts.has("light"):
				p.parts.light.light_energy = glow * (1.35 if p.kind == SeaPower.JELLY else 1.25)
				p.parts.light.visible = glow > 0.01
		SeaPower.FISH:
			if p.parts.has("sea_air"):
				p.parts.sea_air.set_instance_shader_parameter("flow", glow)
				p.parts.sea_air.scale.y = SeaPower.clear_above(p.parts.sea_base, p.pos + Vector3.UP * 1.16, 7.0) / 7.0
	if p.parts.has("sea_moving"):
		state.x = glow
		p.parts["sea_state"] = state
		p.parts.sea_moving.set_instance_shader_parameter("sea_state", state)


## Turns on from the angle it had, so a change of speed never makes it jump.
static func _spin(p: Base.Piece, rate: float, time: float) -> void:
	var before: Vector4 = p.parts.get("sea_spin", Vector4.ZERO)
	if is_equal_approx(before.y, rate):
		return
	var now := Vector4(fposmod(before.x + before.y * (time - before.z), TAU), rate, time, 0)
	p.parts["sea_spin"] = now
	p.parts.sea_wheel.set_instance_shader_parameter("sea_spin", now)


## The heap of leftovers you see when the lid is up shows how much is in.
static func _fill_pot(base: Base, p: Base.Piece) -> void:
	var n := ScrapPot.belly(p).size()
	if int(p.parts.get("sea_n", 0)) < n and p.parts.has("sea_state") and p.node != null and p.node.is_inside_tree():
		_lid(p)
	p.parts["sea_n"] = n


static func _lid(p: Base.Piece) -> void:
	var state: Vector4 = p.parts.sea_state
	state.y = Ocean.clock
	p.parts["sea_state"] = state
	p.parts.sea_moving.set_instance_shader_parameter("sea_state", state)


## One thing eaten: the lid jumps, a puff of sparks, and it says so.
static func burp(base: Base, p: Base.Piece, _loud: bool) -> void:
	if not p.parts.has("sea_state"):
		return
	_lid(p)
	var at := p.pos + Vector3.UP * 1.1
	Sfx.play_at("pot_burp", at, -9.0, randf_range(0.9, 1.15), 16.0)
	if DisplayServer.get_name() != "headless" and base.world.me != null and base.world.me.global_position.distance_squared_to(p.pos) < 400.0:
		base.world.harvest.chips(at, Color("ffd98a"), 5)


# ------------------------------------------------------------------ the still parts

static func _still(k: MeshKit, kind: String) -> void:
	var s := Soft.new()
	match kind:
		SeaPower.LEAF:
			_snail(s)
		SeaPower.CAP:
			for i in 3:
				var a := TAU * i / 3.0 + PI / 6.0
				var out := Vector3(cos(a), 0, sin(a))
				s.limb(out * 0.62 + Vector3.UP * 0.2, out * 0.80 + Vector3.UP * 0.05, 0.10, 0.115, CLAY_DARK, true, 10)
				s.ball(out * 0.82 + Vector3.UP * 0.045, Vector3(0.15, 0.07, 0.15), CLAY, Basis.IDENTITY, 6)
			# A bent pipe comes up behind and holds the cable end over the wheel.
			var foot := Vector3(0, 0.10, -0.86)
			s.ball(foot - Vector3.UP * 0.04, Vector3(0.13, 0.06, 0.13), CLAY, Basis.IDENTITY, 6)
			var pipe: Array[Vector3] = [foot]
			for i in range(1, 15):
				var t := i / 14.0
				pipe.append(Vector3(0, 0.10 + 1.68 * sin(minf(t * 1.25, 1.0) * PI * 0.5) - 0.12 * smoothstep(0.8, 1.0, t), -0.86 + 0.86 * smoothstep(0.42, 1.0, t)))
			_tube(s, pipe, 0.036, COPPER.darkened(0.08), 8)
			s.ring(Vector3(0, 1.61, 0), Vector2(0.07, 0.07), 0.024, CREAM)
			s.ball(Vector3(0, 1.62, 0), Vector3.ONE * 0.055, BRASS, Basis.IDENTITY, 6)
		SeaPower.POT:
			for i in 3:
				var a := TAU * i / 3.0 + PI / 2.0
				var out := Vector3(cos(a), 0, sin(a))
				s.limb(out * 0.30 + Vector3.UP * 0.2, out * 0.38 + Vector3.UP * 0.05, 0.095, 0.10, CLAY_DARK, true, 10)
			# A copper pipe comes up behind and bends over the lid: that's where a cable goes.
			var pipe: Array[Vector3] = [Vector3(0, 0.42, -0.50)]
			for i in range(1, 11):
				var t := i / 10.0
				var next := Vector3(0, 0.42 + 0.96 * sin(t * PI * 0.5), -0.50 + 0.50 * (1.0 - cos(t * PI * 0.5)))
				if i == 10:
					next = Vector3(0, 1.20, 0.0)
				elif t > 0.7:
					next.y = minf(next.y, 1.33 - 0.12 * absf(t - 0.8))
				pipe.append(next)
			_tube(s, pipe, 0.040, COPPER, 8)
			s.ring(Vector3(0, 1.19, 0), Vector2(0.075, 0.075), 0.024, CREAM)
			s.ball(Vector3(0, 1.17, 0), Vector3.ONE * 0.055, BRASS, Basis.IDENTITY, 6)
		SeaPower.GRANNY:
			_basket(s, 0.80, 0.62, 13, true)
			# Knotted cord holds the shoulders of the belly, from the basket up to the neck.
			var knots := 9
			for i in knots:
				for way: float in [-1.0, 1.0]:
					var before := Vector3.ZERO
					for n in 7:
						var t := n / 6.0
						var y := lerpf(0.62, 1.44, t)
						var round_ := 0.765 * sqrt(maxf(0.0, 1.0 - pow((y - 0.80) / 0.70, 2.0))) + 0.012
						var a := TAU * (i + 0.5 * way * t) / knots
						var at := Vector3(cos(a) * maxf(round_, 0.17), y, sin(a) * maxf(round_, 0.17))
						if n > 0:
							s.limb(before, at, 0.017, 0.017, STRAW.lightened(0.12), false, 6)
						before = at
			s.ring(Vector3(0, 1.43, 0), Vector2(0.20, 0.20), 0.035, STRAW.lightened(0.12))
			s.limb(Vector3(0, 1.42, 0), Vector3(0, 1.60, 0), 0.19, 0.17, Color("9fd8c4"), false, 14)
			s.ring(Vector3(0, 1.60, 0), Vector2(0.18, 0.18), 0.035, Color("bfeadb"))
			# A crocheted cap with a bow over the cork, the way grannies do it.
			s.ball(Vector3(0, 1.63, 0), Vector3(0.24, 0.10, 0.24), CREAM, Basis.IDENTITY, 8)
			for i in 12:
				var a := TAU * i / 12.0
				s.ball(Vector3(cos(a) * 0.235, 1.585, sin(a) * 0.235), Vector3(0.055, 0.04, 0.055), CREAM if i % 2 else ROSE, Basis.IDENTITY, 5)
			s.bow(Vector3(0, 1.53, 0.215), 0.105, CORAL, Basis(Vector3.UP, PI))
			s.ball(Vector3(0, 1.74, 0), Vector3.ONE * 0.05, BRASS, Basis.IDENTITY, 6)
			s.ring(Vector3(0, 1.70, 0), Vector2(0.07, 0.07), 0.022, COPPER)
		SeaPower.POCKET:
			s.ring(Vector3(0, 0.045, 0), Vector2(0.125, 0.125), 0.036, STRAW)
			s.ring(Vector3(0, 0.10, 0), Vector2(0.155, 0.155), 0.028, STRAW_DARK)
			s.limb(Vector3(0, 0.345, 0), Vector3(0, 0.40, 0), 0.09, 0.085, Color("9fd8c4"), false, 12)
			s.ball(Vector3(0, 0.415, 0), Vector3(0.105, 0.05, 0.105), Color("c98a55"), Basis.IDENTITY, 7)
			s.ring(Vector3(0, 0.38, 0), Vector2(0.098, 0.098), 0.018, CORAL)
			var handle: Array[Vector3] = []
			for i in 10:
				var a := PI * i / 9.0
				handle.append(Vector3(-cos(a) * 0.17, 0.27 + sin(a) * 0.23, 0))
			_tube(s, handle, 0.014, STRAW, 6)
		SeaPower.DIAL:
			var mid := Vector3(0, HANG, 0)
			s.ball(mid - Vector3(0, 0, 0.03), Vector3(0.47, 0.47, 0.07), Color("a9744a"), Basis.IDENTITY, 12)
			var bezel: Array[Vector3] = []
			for i in 41:
				var a := TAU * i / 40.0
				bezel.append(mid + Vector3(sin(a) * 0.44, cos(a) * 0.44, 0.045))
			_tube(s, bezel, 0.055, BRASS, 10)
			for i in 8:
				var a := TAU * i / 8.0
				s.ball(mid + Vector3(sin(a) * 0.445, cos(a) * 0.445, 0.095), Vector3.ONE * 0.02, CREAM, Basis.IDENTITY, 5)
			# Two leaves on top and a little jar hanging under it.
			for x: float in [-1.0, 1.0]:
				s.drop(mid + Vector3(0.02 * x, 0.45, 0.03), mid + Vector3(0.25 * x, 0.62, 0.03), 0.085, 0.045, MOSS.lightened(0.05), true, Vector3.BACK)
			s.ball(mid + Vector3(0, 0.485, 0.04), Vector3.ONE * 0.055, CORAL, Basis.IDENTITY, 6)
			s.limb(mid - Vector3(0, 0.46, -0.03), mid - Vector3(0, 0.55, -0.03), 0.012, 0.012, BRASS, true, 6)
			s.ball(mid - Vector3(0, 0.62, -0.03), Vector3(0.06, 0.07, 0.05), _glow(SPARK, 0.6), Basis.IDENTITY, 7)
			s.ball(mid - Vector3(0, 0.56, -0.03), Vector3(0.035, 0.02, 0.03), COPPER, Basis.IDENTITY, 5)
		SeaPower.JELLY:
			s.ball(Vector3(0, 0.03, 0), Vector3(0.33, 0.08, 0.30), STONE, Basis.IDENTITY, 8)
			s.ball(Vector3(0.05, 0.10, 0.02), Vector3(0.22, 0.09, 0.20), STONE.lightened(0.12), Basis.IDENTITY, 7)
			for i in 5:
				var a := i * 1.3 + 0.4
				s.drop(Vector3(cos(a) * 0.17, 0.12, sin(a) * 0.15), Vector3(cos(a) * 0.26, 0.24 + 0.05 * (i % 2), sin(a) * 0.24), 0.045, 0.025, MOSS.lightened(0.08 * (i % 3)), true)
			s.ball(Vector3(-0.17, 0.12, 0.17), Vector3(0.05, 0.04, 0.05), CORAL, Basis.IDENTITY, 6)
		SeaPower.BASKET:
			_basket(s, 0.46, 0.40, 9, false)
			# A blanket over the rim, for whoever sits down here.
			for i in 7:
				var t := i / 6.0 - 0.5
				var a := PI * 0.5 + t * 1.35
				var out := Vector3(cos(a), 0, sin(a))
				var tone := CORAL if i % 2 else CREAM
				_tube(s, [out * 0.40 + Vector3.UP * 0.44, out * 0.50 + Vector3.UP * 0.455, out * 0.545 + Vector3.UP * 0.40, out * 0.56 + Vector3.UP * (0.20 + 0.03 * absf(t))] as Array[Vector3], 0.070, tone, 8, 0.9)
				s.ball(out * 0.565 + Vector3.UP * 0.135, Vector3.ONE * 0.034, tone.darkened(0.08), Basis.IDENTITY, 5)
		SeaPower.FISH:
			# A plinth of smooth stones with weed round it.
			s.ball(Vector3(0, 0.05, 0), Vector3(0.44, 0.11, 0.44), STONE.darkened(0.1), Basis.IDENTITY, 8)
			s.ball(Vector3(0, 0.17, 0), Vector3(0.32, 0.12, 0.32), STONE, Basis.IDENTITY, 8)
			for i in 6:
				var a := i * 1.05 + 0.3
				s.drop(Vector3(cos(a) * 0.34, 0.06, sin(a) * 0.34), Vector3(cos(a) * 0.48, 0.22 + 0.08 * (i % 2), sin(a) * 0.48), 0.055, 0.03, MOSS.lightened(0.07 * (i % 3)), true)
	DeepLooks.join(k, s)


## A round snail with its shell for a reel. It holds the leaf by a line.
static func _snail(s: Soft) -> void:
	s.ball(Vector3(-0.02, 0.09, 0), Vector3(0.50, 0.115, 0.23), PEACH, Basis.IDENTITY, 9)
	s.ball(Vector3(-0.02, 0.045, 0), Vector3(0.53, 0.06, 0.26), PEACH.darkened(0.1), Basis.IDENTITY, 8)
	s.limb(Vector3(0.34, 0.13, 0), Vector3(0.46, 0.27, 0.02), 0.13, 0.12, PEACH, true, 10)
	s.ball(Vector3(0.47, 0.30, 0.02), Vector3(0.155, 0.15, 0.15), PEACH.lightened(0.05), Basis.IDENTITY, 8)
	# The shell: a fat round coil, striped like a spool, lying on its side.
	var tones := [CORAL, CREAM, CORAL.lightened(0.18)]
	s.ball(Vector3(-0.08, 0.47, 0), Vector3(0.385, 0.385, 0.235), CORAL, Basis.IDENTITY, 11)
	for side: float in [-1.0, 1.0]:
		var coil: Array[Vector3] = []
		for i in 25:
			var t := i / 24.0
			var a := t * TAU * 1.75 + 0.6
			var r := 0.335 * (1.0 - t * 0.86)
			var at := Vector3(-0.08 + cos(a) * r, 0.47 + sin(a) * r, side * (0.105 + 0.155 * sqrt(1.0 - pow(r / 0.40, 2.0))))
			coil.append(at)
		_tube(s, coil, 0.050, tones[1], 7, 0.64)
	s.ring(Vector3(-0.08, 0.47, 0), Vector2(0.385, 0.385), 0.055, BRASS, Basis(Vector3.RIGHT, PI / 2))
	s.limb(Vector3(-0.05, 0.82, 0), Vector3(0, 0.86, 0), 0.055, 0.045, COPPER, true, 8)
	s.ball(Vector3(0, 0.87, 0), Vector3.ONE * 0.062, BRASS, Basis.IDENTITY, 7)


# ------------------------------------------------------------------ the parts that move

static func _leaf_line(k: MeshKit) -> void:
	# Straight, one high. The shader hangs it between the snail and the leaf.
	var rope := Soft.new()
	for i in 18:
		rope.limb(Vector3(0, i / 18.0, 0), Vector3(0, (i + 1) / 18.0, 0), 0.020, 0.020, BRASS if i % 2 else STRAW, false, 6)
	_part(k, rope, 1.0)
	# The snail's face looks about, so it's here with what moves.
	var face := Soft.new()
	for z: float in [-1.0, 1.0]:
		var foot := Vector3(0.50, 0.40, 0.02 + 0.065 * z)
		var top := Vector3(0.56, 0.60, 0.02 + 0.11 * z)
		face.limb(foot, top, 0.028, 0.026, PEACH, true, 7)
		face.ball(top, Vector3.ONE * 0.068, WHITE, Basis.IDENTITY, 7)
		face.ball(top + Vector3(0.030, 0.005, 0.034), Vector3.ONE * 0.038, INK, Basis.IDENTITY, 6)
		face.ball(top + Vector3(0.055, 0.022, 0.045), Vector3.ONE * 0.011, WHITE, Basis.IDENTITY, 4)
	_part(k, face, 4.0)
	var smile := Soft.new()
	var front := Transform3D(Basis(Vector3.UP, 0.75), Vector3(0.56, 0.29, 0.115))
	smile.arc(front, Vector2(0.045, 0.034), PI, TAU, 0.011, INK, 6)
	smile.ball(front * Vector3(-0.085, 0.025, -0.012), Vector3(0.03, 0.021, 0.014), CORAL, front.basis, 5)
	smile.ball(front * Vector3(0.08, 0.025, -0.02), Vector3(0.03, 0.021, 0.014), CORAL, front.basis, 5)
	_part(k, smile, 0.0)


## A lily pad with a notch and a rolled rim. Between its brass veins lie cells of blue
## glass, on both sides, so you see it working from below.
static func _leaf(k: MeshKit) -> void:
	var s := Soft.new()
	var rows: Array = []
	var across := 60
	var steps := [0.0, 0.16, 0.36, 0.40, 0.60, 0.64, 0.82, 0.90, 1.0]
	for i in steps.size():
		var t: float = steps[i]
		var row: Array[Vector3] = []
		for j in across:
			var a := TAU * j / across
			var off := absf(wrapf(a, -PI, PI))
			var notch := 1.0 - 0.62 * exp(-pow(off / 0.17, 2.0))
			var r := LEAF_R * t * notch * (1.0 + 0.022 * cos(a * 12.0) * t)
			var y := 0.03 * t + 0.17 * smoothstep(0.84, 1.0, t) * (0.6 + 0.4 * notch)
			row.append(Vector3(cos(a) * r, y, sin(a) * r))
		rows.append(row)
	var glass := [Color("63c6c9"), Color("4ea7cc"), Color("5a86c4")]
	s.sheet(rows, func(i: int, j: int) -> Color:
		if i >= 6:
			return Color("7fc48a") if i == 6 else Color("e58fa0")
		if j % 5 == 0 or i in [2, 4]:
			return Color("e6b56b")
		return MeshKit.glow(glass[(i / 2 + j / 5) % 3], 0.34), Vector3(0, -3.0, 0), true, true)
	_part(k, s, 2.0)
	# Ribs and a warm bud underneath: it glows with the sparks.
	var ribs := Soft.new()
	for i in 12:
		if i == 0:
			continue
		var a := TAU * i / 12.0
		var out := Vector3(cos(a), 0, sin(a))
		ribs.limb(out * 0.1 - Vector3.UP * 0.05, out * LEAF_R * 0.82 + Vector3.UP * 0.0, 0.030, 0.014, COPPER, true, 6)
	ribs.ring(Vector3(0, -0.035, 0), Vector2(0.17, 0.17), 0.035, BRASS)
	_part(k, ribs, 2.0)
	var bud := Soft.new()
	bud.ball(Vector3(0, -0.10, 0), Vector3(0.125, 0.14, 0.125), _glow(HONEY, 0.95), Basis.IDENTITY, 8)
	bud.ball(Vector3(0, 0.07, 0), Vector3(0.16, 0.08, 0.16), _glow(HONEY, 0.8), Basis.IDENTITY, 8)
	for i in 7:
		var a := TAU * i / 7.0
		bud.drop(Vector3(cos(a) * 0.10, 0.05, sin(a) * 0.10), Vector3(cos(a) * 0.30, 0.17, sin(a) * 0.30), 0.075, 0.03, ROSE.lightened(0.12 * (i % 2)), true, Vector3.UP)
	_part(k, bud, 3.0)


## A fat copper bonnet sitting on the spring with its eyes shut, enjoying the warmth.
static func _cap(k: MeshKit) -> void:
	var s := Soft.new()
	var rows: Array = []
	for i in 11:
		var t := i / 10.0
		var row: Array[Vector3] = []
		# A bell: round shoulders, a waist and a flared brim.
		var y := lerpf(1.22, 0.17, t)
		var r := 0.68 * pow(sin(minf(t * 0.62 + 0.02, 1.0) * PI), 0.60) + 0.10 * smoothstep(0.80, 1.0, t)
		if i == 0:
			r = 0.05
		for j in 36:
			var a := TAU * j / 36.0
			var rib := 1.0 + 0.012 * cos(a * 12.0)
			row.append(Vector3(cos(a) * r * rib, y, sin(a) * r * rib))
		rows.append(row)
	s.sheet(rows, func(i: int, _j: int) -> Color:
		return [COPPER.lightened(0.16), COPPER.lightened(0.10), COPPER, CREAM, COPPER, COPPER.darkened(0.03), COPPER, COPPER.darkened(0.05), COPPER.darkened(0.08), COPPER.darkened(0.1)][i], Vector3(0, 0.5, 0), true, true)
	s.ring(Vector3(0, 0.19, 0), Vector2(0.73, 0.73), 0.085, CREAM)
	for i in 18:
		var a := TAU * i / 18.0
		s.ball(Vector3(cos(a) * 0.735, 0.185, sin(a) * 0.735), Vector3(0.075, 0.085, 0.075) * (1.05 if i % 2 else 1.0), CREAM if i % 2 else ROSE.lightened(0.1), Basis.IDENTITY, 5)
	# Its face, front and centre.
	for x: float in [-1.0, 1.0]:
		var at := _on_cap(0.36 * x, 0.72)
		s.arc(at, Vector2(0.075, 0.055), PI, TAU, 0.016, INK, 7)
		s.ball(_on_cap(0.60 * x, 0.60).origin, Vector3(0.075, 0.05, 0.03), CORAL, _on_cap(0.60 * x, 0.60).basis, 6)
	s.arc(_on_cap(0.0, 0.60), Vector2(0.05, 0.036), PI, TAU, 0.014, INK, 6)
	# A spout like a teapot's.
	s.limb(Vector3(0.50, 0.72, 0), Vector3(0.70, 0.92, 0), 0.10, 0.075, COPPER.darkened(0.04), true, 10)
	s.limb(Vector3(0.70, 0.92, 0), Vector3(0.66, 1.06, 0), 0.079, 0.07, COPPER, true, 10)      # a little wider, or the elbow flickers
	s.ring(Vector3(0.65, 1.10, 0), Vector2(0.075, 0.075), 0.026, BRASS)
	# And a handle on the other side, where a cable goes.
	var handle: Array[Vector3] = [Vector3(-0.52, 0.52, 0)]
	for i in range(1, 9):
		var a := -PI * 0.5 + PI * i / 8.0
		handle.append(Vector3(-0.56 - cos(a) * 0.22, 0.72 + sin(a) * 0.20, 0))
	_tube(s, handle, 0.040, BRASS)
	_part(k, s, 1.0)
	var window := Soft.new()
	for i in 3:
		var at := _on_cap(PI + (i - 1) * 0.62, 0.68)
		window.ball(at.origin, Vector3(0.10, 0.10, 0.035), _glow(EMBER, 0.9), at.basis, 6)
		window.ring(at.origin, Vector2(0.10, 0.10), 0.025, BRASS, at.basis * Basis(Vector3.RIGHT, PI / 2))
	_part(k, window, 3.0)


## A place on the cap's side, looking out. 0 is the front.
static func _on_cap(a: float, y: float) -> Transform3D:
	var t := (1.22 - y) / 1.05
	var r := 0.68 * pow(sin(minf(t * 0.62 + 0.02, 1.0) * PI), 0.60) + 0.015
	var out := Vector3(sin(a), 0, cos(a))
	return Transform3D(Basis.looking_at(-(out + Vector3.UP * 0.18)), Vector3(out.x * r, y, out.z * r))


static func _cap_wheel(k: MeshKit) -> void:
	var s := Soft.new()
	s.limb(Vector3(0, 1.18, 0), Vector3(0, 1.42, 0), 0.05, 0.042, BRASS, true, 8)
	for i in 6:
		var a := TAU * i / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		s.drop(out * 0.06 + Vector3.UP * 1.42, out * 0.46 + Vector3.UP * 1.46, 0.135, 0.045, [ROSE, CREAM, CORAL][i % 3], true, (Vector3.UP + side * 0.75).normalized())
	s.ball(Vector3(0, 1.46, 0), Vector3(0.10, 0.08, 0.10), HONEY, Basis.IDENTITY, 7)
	_part(k, s, 2.0)


## A round clay pot with big eyes and a small hungry mouth. The lid is its hat.
static func _pot(k: MeshKit, naps := true) -> void:
	var body := Soft.new()
	var rows: Array = []
	for i in 12:
		var t := i / 11.0
		var y := lerpf(0.10, 0.96, t)
		var r := 0.20 + 0.34 * pow(sin(PI * clampf(t * 0.86 + 0.09, 0.0, 1.0)), 0.75) + 0.045 * smoothstep(0.90, 1.0, t)
		var row: Array[Vector3] = []
		for j in 32:
			var a := TAU * j / 32.0
			row.append(Vector3(cos(a) * r, y, sin(a) * r))
		rows.append(row)
	body.sheet(rows, func(i: int, _j: int) -> Color:
		return CREAM if i == 8 else (CLAY_LIGHT if i > 8 else CLAY.lerp(CLAY_LIGHT, i / 14.0)), Vector3(0, 0.5, 0), true, false)
	body.ball(Vector3(0, 0.12, 0), Vector3(0.36, 0.10, 0.36), CLAY_DARK, Basis.IDENTITY, 8)
	body.ring(Vector3(0, 0.955, 0), Vector2(0.385, 0.385), 0.050, CLAY_LIGHT.lightened(0.1))
	body.ball(Vector3(0, 0.90, 0), Vector3(0.36, 0.03, 0.36), Color("4e3829"), Basis.IDENTITY, 8)
	# Two round ears for handles.
	for x: float in [-1.0, 1.0]:
		body.ring(Vector3(0.56 * x, 0.62, 0), Vector2(0.105, 0.105), 0.040, CLAY_LIGHT, Basis(Vector3.RIGHT, PI / 2))
	# A small open mouth with the fire glowing inside.
	for x: float in [-1.0, 1.0]:
		var cheek := _on_pot(0.46 * x, 0.515)
		body.ball(cheek.origin, Vector3(0.066, 0.046, 0.024), CORAL, cheek.basis, 6)
	body.arc(_on_pot(0.0, 0.515), Vector2(0.080, 0.088), PI, TAU, 0.015, CLAY_DARK, 9)
	body.limb(_on_pot(-0.152, 0.515).origin, _on_pot(0.152, 0.515).origin, 0.015, 0.015, CLAY_DARK, true, 7)
	_part(k, body, 1.0)
	var fire := Soft.new()
	var mouth := _on_pot(0.0, 0.482)
	fire.ball(mouth.origin, Vector3(0.068, 0.040, 0.016), _glow(EMBER, 0.85), mouth.basis, 7)
	fire.ball(mouth * Vector3(0, -0.014, -0.010), Vector3(0.036, 0.020, 0.012), _glow(HONEY, 0.92), mouth.basis, 6)
	_part(k, fire, 5.0)
	for x: float in [-1.0, 1.0]:
		var open := Soft.new()
		var at := _on_pot(0.27 * x, 0.645)
		open.ball(at.origin, Vector3(0.056, 0.072, 0.026), INK, at.basis, 8)
		open.ball(at * Vector3(0.016, 0.026, -0.022), Vector3(0.021, 0.024, 0.008), WHITE, at.basis, 6)
		open.ball(at * Vector3(-0.018, -0.030, -0.021), Vector3(0.010, 0.012, 0.006), WHITE, at.basis, 5)
		_part(k, open, 3.0, at.origin)
		if not naps:
			continue                 # an icon can't blink
		var shut := Soft.new()
		shut.arc(at, Vector2(0.062, 0.040), PI, TAU, 0.014, INK, 7)
		_part(k, shut, 4.0, at.origin)
	# The lid.
	var lid := Soft.new()
	lid.ball(Vector3(0, 0.99, 0), Vector3(0.375, 0.075, 0.375), CLAY, Basis.IDENTITY, 9)
	lid.ring(Vector3(0, 0.985, 0), Vector2(0.36, 0.36), 0.034, CREAM)
	lid.ball(Vector3(0, 1.065, 0), Vector3(0.085, 0.040, 0.085), CORAL, Basis.IDENTITY, 7)
	_part(k, lid, 2.0)


static func _on_pot(a: float, y: float) -> Transform3D:
	var t := (y - 0.10) / 0.86
	var r := 0.20 + 0.34 * pow(sin(PI * clampf(t * 0.86 + 0.09, 0.0, 1.0)), 0.75) + 0.010
	var out := Vector3(sin(a), 0, cos(a))
	return Transform3D(Basis.looking_at(out), Vector3(out.x * r, y, out.z * r))


## Woven straw: upright canes with rows going in and out of them, and a rolled rim.
static func _basket(s: Soft, wide: float, high: float, rows: int, feet: bool) -> void:
	var canes := 16
	for i in rows:
		var t := i / float(rows - 1)
		var y := lerpf(0.07, high, t)
		var r := wide * (0.80 + 0.20 * sin(t * PI * 0.55))
		for j in canes:
			var a := TAU * j / canes
			var b := TAU * (j + 1) / canes
			var out := 0.022 * (1.0 if (i + j) % 2 else -1.0)
			s.limb(Vector3(cos(a) * (r + out), y, sin(a) * (r + out)), Vector3(cos(b) * (r - out), y, sin(b) * (r - out)), high / rows * 0.62, high / rows * 0.62, (STRAW if (i + j) % 2 else STRAW_DARK).lightened(0.05 * (i % 2)), false, 5)
	s.ring(Vector3(0, high + 0.02, 0), Vector2(wide, wide), 0.055, STRAW.lightened(0.1))
	s.ring(Vector3(0, 0.05, 0), Vector2(wide * 0.82, wide * 0.82), 0.055, STRAW_DARK)
	s.ball(Vector3(0, 0.06, 0), Vector3(wide * 0.8, 0.05, wide * 0.8), STRAW_DARK.darkened(0.1), Basis.IDENTITY, 8)
	if feet:
		for i in 4:
			var a := TAU * i / 4.0 + PI / 4.0
			s.ball(Vector3(cos(a), 0, sin(a)) * wide * 0.72 + Vector3.UP * 0.035, Vector3(0.10, 0.05, 0.10), STRAW_DARK.darkened(0.2), Basis.IDENTITY, 6)
	for x: float in [-1.0, 1.0]:
		var handle: Array[Vector3] = []
		for i in 8:
			var a := PI * i / 7.0
			handle.append(Vector3((wide + 0.02 + 0.10 * sin(a)) * x, high * 0.92 + 0.06 * sin(a), -0.13 * cos(a)))
		_tube(s, handle, 0.026, STRAW_DARK)


static func _stones(k: MeshKit) -> void:
	var s := Soft.new()
	s.ball(Vector3(0, 0.30, 0), Vector3(0.40, 0.09, 0.40), _glow(EMBER, 0.75), Basis.IDENTITY, 8)
	for i in 8:
		var a := i * 2.399
		var r := 0.0 if i == 0 else 0.15 + 0.022 * i
		var at := Vector3(cos(a) * r, 0.40 - r * 0.24 + 0.03 * (i % 2), sin(a) * r)
		var size := Vector3(0.150, 0.110, 0.135) * (1.0 - 0.05 * (i % 3))
		var lie := Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.2)
		s.ball(at, size, Color("8a6a68").lightened(0.06 * (i % 3)), lie, 7)
		s.ring(at - Vector3.UP * 0.016, Vector2(size.x, size.z) * 0.97, 0.017, _glow(EMBER, 0.95), lie)
		s.ball(at + lie * Vector3(0.02, size.y * 0.88, 0.03), Vector3(0.028, 0.012, 0.028), _glow(HONEY, 0.8), lie, 4)
	_part(k, s, 0.0)


## A jellyfish of blown glass on a bent brass stem.
static func _jelly(k: MeshKit) -> void:
	var stem := Soft.new()
	var bend: Array[Vector3] = []
	for i in 15:
		var t := i / 14.0
		bend.append(Vector3(0.05 - 0.40 * sin(t * PI * 0.62) + 0.36 * smoothstep(0.62, 1.0, t), 0.12 + 1.72 * sin(t * PI * 0.5), 0))
	_tube(stem, bend, 0.030, BRASS, 7, 0.74)
	var last := bend[-1]
	stem.ball(last, Vector3.ONE * 0.036, COPPER, Basis.IDENTITY, 6)
	stem.drop(Vector3(-0.29, 0.86, 0), Vector3(-0.47, 1.04, 0.05), 0.06, 0.02, MOSS.lightened(0.1), true)
	stem.drop(Vector3(-0.26, 0.66, 0), Vector3(-0.12, 0.82, -0.05), 0.05, 0.02, MOSS, true)
	_part(k, stem, 0.0)
	var top := Vector3(last.x, 1.66, 0)
	var hook := Soft.new()
	hook.limb(last, top - Vector3.UP * 0.06, 0.010, 0.010, STRAW, false, 6)
	_part(k, hook, 3.0, Vector3(0.6, 0, 0))
	var bell := Soft.new()
	var rows: Array = []
	for i in 9:
		var t := i / 8.0
		var row: Array[Vector3] = []
		var y := 0.24 * cos(t * PI * 0.53)
		var r := 0.29 * pow(sin(t * PI * 0.53), 0.70)
		for j in 32:
			var a := TAU * j / 32.0
			var rib := 1.0 + 0.05 * cos(a * 8.0) * smoothstep(0.3, 1.0, t)
			row.append(Vector3(top.x + cos(a) * r * rib, top.y - 0.30 + y, sin(a) * r * rib))
		rows.append(row)
	bell.sheet(rows, func(i: int, j: int) -> Color:
		var c := LILAC.lerp(Color("ffc7d6"), i / 7.0) if (j / 2) % 2 else Color("ffd9e2").lerp(LILAC, 0.25)
		return _glow(c, 0.72), Vector3(top.x, top.y - 0.35, 0), true, true)
	bell.ring(Vector3(top.x, top.y - 0.315, 0), Vector2(0.285, 0.285), 0.028, _glow(Color("fff0e0"), 0.7))
	bell.ball(Vector3(top.x, top.y - 0.23, 0), Vector3(0.13, 0.10, 0.13), _glow(Color("fff3d0"), 1.0), Basis.IDENTITY, 7)
	bell.ball(Vector3(top.x, top.y - 0.05, 0), Vector3(0.05, 0.03, 0.05), COPPER, Basis.IDENTITY, 6)
	# Half asleep, on the front.
	for x: float in [-1.0, 1.0]:
		var at := Transform3D(Basis(Vector3.UP, 0.36 * x) * Basis(Vector3.RIGHT, -0.25), Vector3(top.x + 0.098 * x, top.y - 0.205, 0.255))
		bell.arc(at, Vector2(0.030, 0.022), PI, TAU, 0.0075, Color("7a4f6d"), 5)
		bell.ball(at * Vector3(0.042 * x, -0.035, -0.006), Vector3(0.021, 0.014, 0.008), Color("ff93a5"), at.basis, 5)
	_part(k, bell, 1.0, Vector3(0, top.y - 0.30, 0))
	for i in 7:
		var a := TAU * i / 7.0 + 0.2
		var foot := Vector3(top.x + cos(a) * 0.17, top.y - 0.32, sin(a) * 0.17)
		var long := 0.36 + 0.07 * (i % 3)
		for j in 6:
			var ribbon := Soft.new()
			var t := j / 6.0
			ribbon.limb(foot - Vector3.UP * long * t, foot - Vector3.UP * long * (t + 0.17), 0.020 * (1.0 - t * 0.6), 0.020 * (1.0 - t * 0.6 - 0.1), _glow(Color("ffd3de").lerp(LILAC, t), 0.55), false, 5)
			_part(k, ribbon, 2.0, Vector3(t, 0, 0))


## A plump stone fish standing on its tail with its mouth to the sky.
static func _bubble_fish(k: MeshKit) -> void:
	var blue := Color("6fb3b8")
	var pale := Color("f3e6c8")
	var still := Soft.new()
	# The tail curls round the plinth.
	still.limb(Vector3(0, 0.22, -0.05), Vector3(0, 0.40, 0), 0.13, 0.20, blue.darkened(0.06), true, 11)
	for x: float in [-1.0, 1.0]:
		still.drop(Vector3(0.03 * x, 0.26, -0.10), Vector3(0.30 * x, 0.20, -0.30), 0.14, 0.05, CORAL, true, Vector3.UP)
	_part(k, still, 0.0)
	var body := Soft.new()
	body.ball(Vector3(0, 0.66, 0), Vector3(0.37, 0.36, 0.35), blue, Basis.IDENTITY, 12)
	body.ball(Vector3(0, 0.63, 0.055), Vector3(0.30, 0.31, 0.315), pale, Basis.IDENTITY, 10)
	# Scales over the shoulders.
	for i in 11:
		var a := PI + (i - 5) * 0.42
		for j in 2:
			var y := 0.78 - 0.17 * j
			var r := 0.345 if j == 0 else 0.372
			body.ball(Vector3(sin(a + 0.21 * j) * r * 0.97, y, cos(a + 0.21 * j) * r * 0.92), Vector3(0.062, 0.062, 0.030), blue.lightened(0.10 + 0.07 * ((i + j) % 2)), Basis(Vector3.UP, a + 0.21 * j), 5)
	# Lips: a round open mouth on top.
	body.ring(Vector3(0, 1.02, 0.03), Vector2(0.125, 0.125), 0.060, CORAL)
	body.ball(Vector3(0, 1.00, 0.03), Vector3(0.105, 0.03, 0.105), Color("7c3f45"), Basis.IDENTITY, 6)
	for x: float in [-1.0, 1.0]:
		body.ball(Vector3(0.165 * x, 0.81, 0.255), Vector3.ONE * 0.090, WHITE, Basis.IDENTITY, 8)
		body.ball(Vector3(0.168 * x, 0.835, 0.322), Vector3(0.048, 0.052, 0.030), INK, Basis.IDENTITY, 6)
		body.ball(Vector3(0.152 * x, 0.860, 0.347), Vector3.ONE * 0.014, WHITE, Basis.IDENTITY, 4)
		body.ball(Vector3(0.215 * x, 0.665, 0.285), Vector3(0.052, 0.036, 0.022), CORAL.lightened(0.15), Basis(Vector3.UP, 0.6 * x), 5)
	_part(k, body, 1.0)
	for x: float in [-1.0, 1.0]:
		var fin := Soft.new()
		var root := Vector3(0.33 * x, 0.64, 0.02)
		for i in 3:
			fin.drop(root, root + Vector3(0.24 * x, 0.10 - 0.11 * i, 0.02), 0.075, 0.028, CORAL.lightened(0.08 * i), true, Vector3.BACK)
		_part(k, fin, 2.0, root)


# ------------------------------------------------------------------ warm springs

static func _spring_mesh(warm: int) -> ArrayMesh:
	return mesh("spring%d" % warm, func(k: MeshKit) -> void:
		var s := Soft.new()
		var rock := Color("8d6b6c").lerp(Color("6f5360"), warm / 3.0)
		var hot: Color = [Color("ffd79a"), Color("ffc07a"), Color("ffa05c"), EMBER][warm]
		s.ring(Vector3(0, 0.02, 0), Vector2(1.02, 0.96), 0.15, Color("d9b48f"))
		s.ring(Vector3(0.02, 0.09, 0), Vector2(0.80, 0.76), 0.16, rock.lightened(0.14))
		s.ring(Vector3(0, 0.17, 0), Vector2(0.60, 0.57), 0.14, rock)
		for i in 11:
			var a := i * TAU / 11.0
			var r := 0.62 + 0.05 * sin(i * 2.3)
			s.ball(Vector3(cos(a) * r, 0.20 + 0.03 * sin(i * 1.7), sin(a) * r * 0.95), Vector3(0.15, 0.10, 0.14) * (0.85 + 0.25 * fposmod(i * 0.61, 1.0)), rock.lightened(0.05 + 0.06 * (i % 3)), Basis(Vector3.UP, i), 6)
		s.ball(Vector3(0, 0.16, 0), Vector3(0.52, 0.07, 0.49), _glow(hot, 0.95), Basis.IDENTITY, 9)
		s.ball(Vector3(0.05, 0.19, 0.02), Vector3(0.30, 0.06, 0.28), _glow(hot.lightened(0.35), 1.0), Basis.IDENTITY, 8)
		# Little side vents, and pale crust round about.
		for i in 3:
			var a := 0.7 + i * 2.1
			var at := Vector3(cos(a) * 1.30, 0.0, sin(a) * 1.26)      # clear of a cap's brim
			s.limb(at, at + Vector3(cos(a) * 0.05, 0.22 + 0.06 * i, sin(a) * 0.05), 0.12, 0.075, rock.lightened(0.08), false, 9)
			s.ball(at + Vector3(cos(a) * 0.05, 0.225 + 0.06 * i, sin(a) * 0.05), Vector3(0.062, 0.03, 0.062), _glow(hot, 0.95), Basis.IDENTITY, 5)
		for i in 9:
			var a := i * 2.399 + 0.5
			var r := 1.12 + 0.09 * i
			s.ball(Vector3(cos(a) * r, 0.015, sin(a) * r), Vector3(0.12, 0.05, 0.10) * (1.2 - 0.05 * i), Color("e8cfae").darkened(0.05 * (i % 3)), Basis(Vector3.UP, a), 5)
		# A starfish that found the best place.
		var sun := Vector3(-0.92, 0.12, 0.62)
		var lie := Basis(Vector3(0.75, 0, 0.5).normalized(), 0.45)
		for i in 5:
			var a := TAU * i / 5.0
			s.drop(sun, sun + lie * Vector3(cos(a) * 0.20, 0.0, sin(a) * 0.20), 0.055, 0.035, CORAL, true, Vector3.UP)
		s.ball(sun, Vector3(0.075, 0.045, 0.075), CORAL.lightened(0.12), lie, 6)
		DeepLooks.join(k, s), false)


static func _minnow() -> ArrayMesh:
	return mesh("minnow", func(k: MeshKit) -> void:
		var s := Soft.new()
		var gold := Color("ffb257")
		s.ball(Vector3(0, 0, 0), Vector3(0.075, 0.095, 0.15), gold, Basis.IDENTITY, 8)
		s.ball(Vector3(0, -0.03, -0.02), Vector3(0.062, 0.066, 0.12), CREAM, Basis.IDENTITY, 7)
		s.drop(Vector3(0, 0, 0.12), Vector3(0, 0.07, 0.25), 0.045, 0.02, CORAL, true, Vector3.RIGHT)
		s.drop(Vector3(0, 0, 0.12), Vector3(0, -0.07, 0.25), 0.045, 0.02, CORAL, true, Vector3.RIGHT)
		s.drop(Vector3(0, 0.07, 0.02), Vector3(0, 0.15, 0.08), 0.06, 0.015, CORAL, true, Vector3.RIGHT)
		for x: float in [-1.0, 1.0]:
			s.ball(Vector3(0.062 * x, 0.025, -0.085), Vector3.ONE * 0.026, WHITE, Basis.IDENTITY, 5)
			s.ball(Vector3(0.078 * x, 0.027, -0.092), Vector3.ONE * 0.016, INK, Basis.IDENTITY, 5)
		_part(k, s, 0.0))


## Everything there is to see at one spring. Hidden when nobody is near.
static func spring(springs: WarmSprings, i: int) -> Node3D:
	var row: Array = WarmSprings.LIST[i]
	var warm: int = row[2]
	var size: float = row[3]
	var foot := springs.spots[i]
	var root := Node3D.new()
	root.position = foot
	root.visible = false
	springs.add_child(root)
	var rock := MeshInstance3D.new()
	rock.mesh = _spring_mesh(warm)
	rock.material_override = DeepLooks.material(DeepLooks.Mode.STILL)
	rock.basis = springs.world.terrain.lean(foot.x, foot.z, 1.0) * Basis(Vector3.UP, i * 1.7).scaled(Vector3.ONE * 0.82)       # one size, so a cap sits right on all of them
	rock.position.y = -0.03
	root.add_child(rock)
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + i
	var high := springs.column(i)
	var column := MultiMeshInstance3D.new()
	var puffs := 12
	var specks := 10 + warm * 4
	var bubbles := 22 + warm * 6
	column.multimesh = _stream(puffs + specks + bubbles + 1, 0.0, 90 + i)
	var glow := puffs + specks + bubbles
	column.multimesh.set_instance_custom_data(glow, Color(0.0, rng.randf(), 0.5, 2.0))
	column.multimesh.set_instance_transform(glow, Transform3D(Basis.from_scale(Vector3.ONE * size * (0.9 + 0.12 * warm)), Vector3.ZERO))
	for n in puffs + specks + bubbles:
		var kind := 0.0 if n < puffs else (0.5 if n < puffs + specks else 1.0)
		var tall := high if kind > 0.75 else high * (0.72 if kind < 0.25 else 0.8)
		column.multimesh.set_instance_custom_data(n, Color(fposmod(n * 0.61803, 1.0), rng.randf(), rng.randf(), kind))
		column.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(size * (1.0 + 0.1 * warm), tall, 1.0)), Vector3.ZERO))
	column.position.y = 0.2
	column.material_override = breath()
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	column.custom_aabb = AABB(Vector3(-3, -0.5, -3), Vector3(6, high + 2.0, 6))
	root.add_child(column)
	root.set_meta("column", column)
	# Who lives here: a ring of little gold fish, and crabs with pebbles, more where it's warmer.
	var shoal := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _minnow()
	mm.instance_count = 9
	for n in 9:
		mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.25)), Vector3.ZERO))
		mm.set_instance_custom_data(n, Color(1.55 + 0.35 * (n % 2) + rng.randf_range(-0.05, 0.05), fposmod(n * 0.381966, 1.0), 0.95 + 0.25 * n, 0.55 + 0.4 * rng.randf()))
	shoal.multimesh = mm
	shoal.material_override = material(Mode.MINNOW)
	shoal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shoal.custom_aabb = AABB(Vector3(-2.8, 0, -2.8), Vector3(5.6, 3.8, 5.6))
	Settings.draw_until(shoal, 45.0)
	root.add_child(shoal)
	var crabs := MultiMeshInstance3D.new()
	var walk := MultiMesh.new()
	walk.transform_format = MultiMesh.TRANSFORM_3D
	walk.use_custom_data = true
	walk.mesh = DeepLooks.crab()
	walk.instance_count = 1 + warm
	for n in 1 + warm:
		walk.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.62, 0.9)), Vector3.ZERO))
		# Spread round the spring at one pace, so nobody walks into anybody.
		# The shader turns the start into 13.43 radians of way for every whole one.
		walk.set_instance_custom_data(n, Color(1.75, TAU / 13.43 * n / (1 + warm), 0.9, 1.0))
	crabs.multimesh = walk
	crabs.material_override = DeepLooks.material(DeepLooks.Mode.CRAB)
	crabs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crabs.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 3, 6))
	Settings.draw_until(crabs, 45.0)
	root.add_child(crabs)
	return root


## With a cap on it, and how much of its column has room under what's built above.
static func spring_capped(view: Node3D, on: bool, share := 1.0) -> void:
	var column: MultiMeshInstance3D = view.get_meta("column")
	column.set_instance_shader_parameter("flow", 0.45 if on else 1.0)
	column.scale.y = share
