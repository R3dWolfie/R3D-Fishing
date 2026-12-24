class_name BalloonModel
extends RefCounted
## The Dandelion: a fat patchwork balloon over a round basket of wicker. Zero is the floor of
## the basket, its front points to -Z. The burner hangs in the middle, with a wooden handle
## for whoever flies it.

const FLOOR_R := 1.42               # how far the boards go
const RIM_R := 1.58
const RIM_Y := 0.84                 # the top of the cushion on the rim
const RING_Y := 3.02                # the wooden ring the basket hangs from
const RING_R := 0.98
const MOUTH_Y := 3.75
const MOUTH_R := 1.08
const WIDE_Y := 8.3                 # where the balloon is widest
const WIDE_R := 4.0
const TOP_Y := WIDE_Y + WIDE_R * 0.97
const BURNER := Vector3(0, 2.86, 0)
const HANDLE := Vector3(0.34, 1.86, -0.95)
const LAMP := Vector3(-1.12, 0.42, -1.30)
const DIAL := Vector3(0.0, 0.925, -1.62)
const GORES := 16
const NEAR := 17.0                  # up to here every strand of the basket is drawn
const SIDES := 64
const ROWS := 27
## The first one works the burner, in front. All of them stand.
const SEATS := [Vector3(0, 0, -0.86), Vector3(0.88, 0, 0.02), Vector3(-0.88, 0, 0.02), Vector3(0, 0, 0.88)]
const TURNS: Array[float] = [0.0, -PI / 2, PI / 2, PI]
const SPAN := Vector3(3.2, 2.0, 3.2)
const BAG_TURNS: Array[float] = [0.55, 1.12, 1.72, 2.84, 3.44, 4.56]

const STRAW := Color("d9b27a")
const REED := Color("c2935a")
const BARK := Color("8a5f3f")
const HONEY := Color("e4b982")
const CREAM := Color("f8ecd2")
const CUSHION := Color("d9705f")
const ROPE := Color("e2c597")
const BRASS := Color("edbb75")
const SACK := Color("efe0bd")
const LEAF := Color("8fae5a")

static var _cloth: ShaderMaterial
static var _fire: ShaderMaterial
static var _weave := STRAW
static var _rim := CUSHION


static func dress(parent: Node3D) -> Dictionary:
	var fixed := WalnutModel.mesh(parent, basket_mesh(STRAW, CUSHION))
	fixed.visibility_range_end = NEAR
	var far := WalnutModel.mesh(parent, basket_far(STRAW, CUSHION))
	far.visibility_range_begin = NEAR
	var ropes := WalnutModel.mesh(parent, WalnutModel._make("balloon_ropes", _ropes))
	var cloth := WalnutModel.mesh(parent, envelope(), cloth_material())
	cloth.extra_cull_margin = 0.6
	var crown := WalnutModel.mesh(parent, WalnutModel._make("balloon_crown", _crown))
	var flame := WalnutModel.mesh(parent, _flame_mesh(), fire_material())
	flame.position = BURNER + Vector3.UP * 0.16
	flame.scale = Vector3(0.27, 1.25, 0.27)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.extra_cull_margin = 0.5
	var handle := WalnutModel.mesh(parent, WalnutModel._make("balloon_handle", _handle))
	handle.position = Vector3(HANDLE.x, RING_Y - 0.05, HANDLE.z + 0.03)
	var wick := WalnutModel.mesh(parent, WalnutModel._make("balloon_wick", func(k: MeshKit) -> void:
		k.blob(LAMP, Vector3(0.085, 0.105, 0.085), MeshKit.glow(WalnutModel.GOLD), 6, 10)))
	wick.visible = false
	var bags: Array[MeshInstance3D] = []
	for i in BAG_TURNS.size():
		var bag := WalnutModel.mesh(parent, WalnutModel._make("balloon_bag", _bag))
		var out := Vector3(sin(BAG_TURNS[i]), 0, -cos(BAG_TURNS[i]))
		bag.transform = Transform3D(Basis(Vector3.UP, PI - BAG_TURNS[i]), out * (RIM_R + 0.215) + Vector3.UP * 0.76)
		bags.append(bag)
	var ribbons := WalnutModel.mesh(parent, WalnutModel._make("balloon_ribbons:%s" % CUSHION.to_html(false), _ribbons.bind(CUSHION)), Scenery.moving(Scenery.Motion.CLOTH))
	ribbons.extra_cull_margin = 0.6
	ribbons.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bunting := WalnutModel.mesh(parent, null, Scenery.moving(Scenery.Motion.CLOTH))
	bunting.visible = false
	var label := Label3D.new()
	label.position = Vector3(0, 0.40, 1.715)
	label.font_size = 52
	label.pixel_size = 0.0036
	label.outline_size = 14
	label.outline_modulate = Color("5a3d30")
	label.modulate = CREAM
	parent.add_child(label)
	var dial := Node3D.new()
	dial.transform = Transform3D(Basis(Vector3.RIGHT, 0.42), DIAL)
	parent.add_child(dial)
	WalnutModel.mesh(dial, WalnutModel._make("balloon_dial", _dial))
	var card := Node3D.new()
	card.position.y = 0.034
	dial.add_child(card)
	WalnutModel.mesh(card, WalnutModel._make("balloon_card", _card)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 6:
		var number := Label3D.new()
		number.text = str(roundi(Winds.LOW + Winds.STEP * i))
		number.font = preload("res://assets/fonts/Jersey15.ttf")
		number.font_size = 48
		number.pixel_size = 0.00125
		number.outline_size = 0
		number.modulate = Color("5a3d30")
		number.double_sided = false
		var a := TAU * i / 6.0
		number.transform = Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, -PI / 2), Vector3(sin(a), 0.045, -cos(a)) * Vector3(0.125, 1, 0.125))
		card.add_child(number)
	var scope := StarScope.on_rim(parent)
	var needle := WalnutModel.mesh(dial, WalnutModel._make("balloon_needle", _needle))
	needle.position.y = 0.050
	return {"fixed": fixed, "far": far, "shell": cloth, "cloth": cloth, "paint": [cloth], "ropes": ropes, "crown": crown, "glass": null, "fins": [], "wick": wick, "flame": flame,
		"handle": handle, "label": label, "bags": bags, "ribbons": ribbons, "bunting": bunting, "dial": dial, "card": card, "needle": needle, "scope": scope}


## Every shape that isn't a piece or an item, for the test that looks for inside-out ones.
static func shapes() -> Array:
	return [["balloon basket", basket_mesh(STRAW, CUSHION)], ["balloon basket far off", basket_far(STRAW, CUSHION)], ["balloon ropes", WalnutModel._make("balloon_ropes", _ropes)],
		["balloon crown", WalnutModel._make("balloon_crown", _crown)], ["balloon handle", WalnutModel._make("balloon_handle", _handle)], ["sandbag", bag_mesh()],
		["balloon dial", WalnutModel._make("balloon_dial", _dial)], ["balloon dial card", WalnutModel._make("balloon_card", _card)], ["balloon needle", WalnutModel._make("balloon_needle", _needle)],
		["paper windmill", BalloonStage.mill()], ["dandelion", Aloft.dandelion()], ["handkerchief", Aloft._hanky()], ["net on a rope", Aloft._net_model()], ["telescope tube", StarScope.tube_mesh()], ["telescope legs", StarScope.legs_mesh()]]


static func cloth_material() -> ShaderMaterial:
	if _cloth == null:
		_cloth = ShaderMaterial.new()
		_cloth.shader = preload("res://shaders/balloon_cloth.gdshader")
		_cloth.set_shader_parameter("middle", WIDE_Y)
		_cloth.set_shader_parameter("mouth", MOUTH_Y)
	return _cloth


static func fire_material() -> ShaderMaterial:
	if _fire == null:
		_fire = ShaderMaterial.new()
		_fire.shader = preload("res://shaders/balloon_flame.gdshader")
	return _fire


## The choices from the dock, on a dressed model.
static func wear(model: Dictionary, looks: Dictionary) -> void:
	var pick := func(part: String) -> Color:
		var n := ShipLooks.pick_of(looks, part)
		var c := ShipLooks.colour(n, Color.WHITE)
		c.a = 1.0 if n > 0 else 0.0
		return c
	var cloth: MeshInstance3D = model.cloth
	cloth.set_instance_shader_parameter("first", pick.call("hull"))
	cloth.set_instance_shader_parameter("second", pick.call("trim"))
	cloth.set_instance_shader_parameter("third", pick.call("third"))
	cloth.set_instance_shader_parameter("quilt", ShipLooks.pick_of(looks, "quilt"))
	var rim := ShipLooks.colour(ShipLooks.pick_of(looks, "cushions"), CUSHION)
	model.fixed.mesh = basket_mesh(ShipLooks.colour(ShipLooks.pick_of(looks, "basket"), STRAW), rim)
	model.far.mesh = basket_far(ShipLooks.colour(ShipLooks.pick_of(looks, "basket"), STRAW), rim)
	model.ribbons.mesh = WalnutModel._make("balloon_ribbons:%s" % rim.to_html(false), _ribbons.bind(rim))
	var flags := ShipLooks.pick_of(looks, "bunting") > 0
	model.bunting.visible = flags
	if flags and model.bunting.mesh == null:
		model.bunting.mesh = WalnutModel._make("balloon_bunting", _bunting)


# ------------------------------------------------------------------ the balloon itself

## How far out the cloth is, `t` from the mouth to the crown: [height, radius].
static func profile(t: float) -> Vector2:
	# Even steps along the cloth, near enough: a cone that rounds off into half a ball.
	if t < 0.42:
		var k := 1.0 - t / 0.42
		return Vector2(lerpf(WIDE_Y, MOUTH_Y, pow(k, 1.25) * 0.55 + k * 0.45), MOUTH_R + (WIDE_R - MOUTH_R) * (1.0 - pow(k, 2.1)))
	var a := (t - 0.42) / 0.58 * PI / 2
	return Vector2(WIDE_Y + sin(a) * (TOP_Y - WIDE_Y), WIDE_R * cos(a))


static func envelope() -> ArrayMesh:
	if WalnutModel._meshes.has("balloon_cloth"):
		return WalnutModel._meshes["balloon_cloth"]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	var point := func(t: float, u: float) -> Vector3:
		var p := profile(t)
		# Every strip of cloth bulges between its two seams.
		var bulge := pow(absf(sin(u * GORES * PI)), 0.75)
		var r := p.y * (1.0 + 0.050 * (bulge - 0.5) * sin(clampf(t, 0.0, 1.0) * PI) + 0.012 * sin(t * 9.0 * PI) ** 2 * minf(1.0, p.y))
		return Vector3(sin(u * TAU) * r, p.x, -cos(u * TAU) * r)
	for i in ROWS + 1:
		var t := float(i) / ROWS
		for j in SIDES + 1:
			var u := float(j) / SIDES
			var at: Vector3 = point.call(t, u)
			var along: Vector3 = point.call(minf(t + 0.01, 1.0), u) - point.call(maxf(t - 0.01, 0.0), u)
			var across: Vector3 = point.call(minf(t, 0.985), u + 0.004) - point.call(minf(t, 0.985), u - 0.004)
			var n := along.cross(across).normalized()
			if n.dot(at - Vector3(0, WIDE_Y - 1.0, 0)) < 0.0:
				n = -n
			verts.append(at)
			norms.append(n)
			uvs.append(Vector2(u, t))
	# A little skirt below the mouth.
	var low := verts.size()
	for i in 2:
		for j in SIDES + 1:
			var u := float(j) / SIDES
			var scallop := 0.10 * absf(sin(u * GORES * PI)) if i == 1 else 0.0
			var r := MOUTH_R * (1.0 if i == 0 else 0.90)
			verts.append(Vector3(sin(u * TAU) * r, MOUTH_Y - (0.0 if i == 0 else 0.26 + scallop), -cos(u * TAU) * r))
			norms.append(Vector3(sin(u * TAU), 0.1, -cos(u * TAU)).normalized())
			uvs.append(Vector2(u, 0.001 - 0.02 * i))
	var row := SIDES + 1
	for i in ROWS:
		for j in SIDES:
			var a := i * row + j
			index.append_array([a, a + 1, a + row, a + 1, a + row + 1, a + row])
	for j in SIDES:
		var a := low + j
		index.append_array([a + row, a + row + 1, a, a + row + 1, a + 1, a])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	WalnutModel._meshes["balloon_cloth"] = mesh
	return mesh


## A round lid on the crown, with a fluffy ball like the head of a dandelion.
static func _crown(k: MeshKit) -> void:
	var s := Soft.new()
	s.ring(Vector3(0, TOP_Y - 0.03, 0), Vector2(0.62, 0.62), 0.07, CUSHION)
	s.ball(Vector3(0, TOP_Y - 0.07, 0), Vector3(0.62, 0.12, 0.62), CREAM, Basis.IDENTITY, 10)
	s.ball(Vector3(0, TOP_Y + 0.21, 0), Vector3.ONE * 0.19, Color("fdf6e6"), Basis.IDENTITY, 8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 34:
		var y := 1.0 - 2.0 * (i + 0.5) / 34.0
		var a := i * 2.39996
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		s.ball(Vector3(0, TOP_Y + 0.21, 0) + d * 0.23, Vector3.ONE * rng.randf_range(0.050, 0.072), Color("fffaf0") if i % 3 else Color("f4e6c8"), Basis.IDENTITY, 5)
	DeepLooks.join(k, s)


# ------------------------------------------------------------------ the basket

static func basket_mesh(tone: Color, rim: Color) -> ArrayMesh:
	_weave = tone
	_rim = rim
	return WalnutModel._make("balloon_basket:%s:%s" % [tone.to_html(false), rim.to_html(false)], _basket)


## How far out the side of the basket is, at this height.
static func side(y: float) -> float:
	var u := clampf(y / 0.78, 0.0, 1.0)
	return 1.45 + 0.17 * sin(PI * pow(u, 0.72)) + 0.09 * u


static func _basket(k: MeshKit) -> void:
	# Fat coils, each woven over and under like a real one.
	for i in 8:
		var y := 0.03 + i * 0.098
		_coil(k, y, side(y), 0.066, i)
	_lining(k)
	# The floor: two rounds of boards and a little woven rug.
	for i in 24:
		var a := Vector3(sin(TAU * i / 24.0), 0, -cos(TAU * i / 24.0))
		var b := Vector3(sin(TAU * (i + 1) / 24.0), 0, -cos(TAU * (i + 1) / 24.0))
		var plank := HONEY.darkened(0.05 * (i % 2) + 0.05)
		k.quad_out(a * 0.62, b * 0.62, b * 1.45, a * 1.45, plank, Vector3.DOWN * 3.0)
		k.quad_out(a * 0.62 - Vector3.UP * 0.05, b * 0.62 - Vector3.UP * 0.05, b * 1.47 - Vector3.UP * 0.05, a * 1.47 - Vector3.UP * 0.05, BARK, Vector3.UP * 3.0)
		k.tri_out(Vector3.ZERO, a * 0.62, b * 0.62, HONEY.darkened(0.12), Vector3.DOWN * 3.0)
		k.tri_out(Vector3.DOWN * 0.05, a * 0.62 - Vector3.UP * 0.05, b * 0.62 - Vector3.UP * 0.05, BARK, Vector3.UP * 3.0)
	var s := Soft.new()
	s.ball(Vector3(0, 0.004, 0), Vector3(0.68, 0.022, 0.68), CREAM, Basis.IDENTITY, 12)
	s.ring(Vector3(0, 0.012, 0), Vector2(0.67, 0.67), 0.035, _rim.lightened(0.12))
	s.ring(Vector3(0, 0.018, 0), Vector2(0.42, 0.42), 0.022, _rim.lightened(0.28))
	# Two fat runners underneath, so it stands well.
	for x: float in [-0.60, 0.60]:
		s.limb(Vector3(x, -0.045, -1.08), Vector3(x, -0.045, 1.08), 0.065, 0.065, BARK, true, 10)
	# The cushion on the rim, tied off every so often so it bulges.
	var pads := 22
	for i in pads:
		var a := TAU * (i + 0.5) / pads
		var at := Vector3(sin(a) * RIM_R, RIM_Y - 0.045, -cos(a) * RIM_R)
		s.ball(at, Vector3(0.235, 0.098, 0.112), _rim if i % 2 else _rim.lightened(0.10), Basis(Vector3.UP, -a), 7)
		var b := TAU * i / pads
		var tie := Vector3(sin(b) * RIM_R, RIM_Y - 0.045, -cos(b) * RIM_R)
		_band(s, tie, 0.082, 0.017, CREAM, Basis(Vector3.UP, -b) * Basis(Vector3.BACK, PI / 2))
	# Four uprights of bent cane, wrapped where they meet the ring.
	for i in 4:
		var a := PI / 4 + PI / 2 * i
		var out := Vector3(sin(a), 0, -cos(a))
		var points: Array = []
		var radii: Array = []
		for j in 9:
			var t := j / 8.0
			points.append(out * (lerpf(RIM_R - 0.02, RING_R, smoothstep(0.0, 1.0, t)) + 0.05 * sin(PI * t)) + Vector3.UP * lerpf(0.10, RING_Y, t))
			radii.append(0.047 - 0.010 * t)
		for j in 8:
			var on: Vector3 = (points[j + 1] - points[j]).normalized() * 0.012         # a little into the next, so no gap shows in the bend
			s.limb(points[j], points[j + 1] + on, radii[j], radii[j + 1], REED.lightened(0.04 * (j % 2)), false, 9)
		for y: float in [0.16, 0.24, 0.32]:
			_band(s, points[0] + Vector3.UP * y, 0.060, 0.016, ROPE.darkened(0.05))
		for j in 4:
			var near := (points[7] as Vector3).lerp(points[8], j / 4.0)
			_band(s, near, 0.052, 0.015, _rim if j % 2 else CREAM)
	# The ring itself, and the burner that hangs in it on a cross of brass.
	s.ring(Vector3(0, RING_Y, 0), Vector2(RING_R, RING_R), 0.055, REED)
	for a: float in [0.0, PI / 2]:
		var d := Vector3(cos(a), 0, sin(a))
		s.limb(-d * RING_R + Vector3.UP * RING_Y, d * RING_R + Vector3.UP * RING_Y, 0.022, 0.022, BRASS.darkened(0.15), false, 8)
	s.ball(BURNER, Vector3(0.23, 0.17, 0.23), BRASS, Basis.IDENTITY, 10)
	s.ball(BURNER - Vector3.UP * 0.10, Vector3(0.15, 0.11, 0.15), BRASS.darkened(0.12), Basis.IDENTITY, 8)
	s.ring(BURNER + Vector3.UP * 0.12, Vector2(0.17, 0.17), 0.038, BRASS.lightened(0.15))
	s.ring(BURNER, Vector2(0.232, 0.232), 0.018, Color("b5774a"))
	s.ball(BURNER + Vector3.UP * 0.12, Vector3(0.15, 0.03, 0.15), Color("4a3b35"), Basis.IDENTITY, 7)
	# The lantern on its bent arm, outside in front.
	var foot := Vector3(-1.04, 0.74, -1.20)
	var over := LAMP + Vector3(-0.02, 0.30, -0.03)
	s.chain([foot, foot + Vector3(-0.04, 0.10, -0.05), over + Vector3(0.05, 0.075, 0.055), over], [0.024, 0.023, 0.020, 0.017], func(_n: int) -> Color: return BRASS.darkened(0.1))
	s.limb(over, LAMP + Vector3.UP * 0.15, 0.010, 0.010, ROPE, false, 6)
	s.ball(LAMP, Vector3(0.10, 0.12, 0.10), Color("f7dfa8"), Basis.IDENTITY, 9)
	s.ball(LAMP + Vector3.UP * 0.115, Vector3(0.095, 0.042, 0.095), BRASS, Basis.IDENTITY, 8)
	s.ball(LAMP - Vector3.UP * 0.115, Vector3(0.075, 0.035, 0.075), BRASS, Basis.IDENTITY, 8)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		s.arc(Transform3D(Basis(Vector3.UP, a), LAMP), Vector2(0.104, 0.124), -1.25, 1.25, 0.008, BRASS.darkened(0.08), 6)
	# The pegs the sandbags hang from.
	for a in BAG_TURNS:
		var d := Vector3(sin(a), 0, -cos(a))
		s.limb(d * (RIM_R + 0.05) + Vector3.UP * 0.74, d * (RIM_R + 0.23) + Vector3.UP * 0.765, 0.018, 0.014, BARK, false, 7)
		s.ball(d * (RIM_R + 0.23) + Vector3.UP * 0.765, Vector3.ONE * 0.014, BARK, Basis.IDENTITY, 5)
	# Where the name is.
	s.box(Vector3(0, 0.40, 1.660), Vector3(0.80, 0.24, 0.03), BARK.lightened(0.08))
	for x: float in [-0.40, 0.40]:
		s.ball(Vector3(x, 0.40, 1.660), Vector3(0.07, 0.12, 0.02), BARK.lightened(0.08), Basis.IDENTITY, 7)
	DeepLooks.join(k, s)


## A small ring with few sides: there are fifty of them, and nobody counts their corners.
static func _band(s: Soft, at: Vector3, r: float, thick: float, c: Color, turn := Basis.IDENTITY) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in 10:
		for j in 4:
			for q: Array in [[0, 0], [1, 1], [0, 1], [0, 0], [1, 0], [1, 1]]:
				var a: float = TAU * (i + q[0]) / 10.0
				var b: float = TAU * (j + q[1]) / 4.0
				var d := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
				v.append(Vector3(cos(a), 0, sin(a)) * r + d * thick)
				n.append(d)
	s.add([v, n], Transform3D(turn, at), c)


static func _coil(k: MeshKit, y: float, r: float, thick: float, row: int) -> void:
	var steps := 72
	var sides := 6
	for i in steps:
		var a := Vector3(sin(TAU * i / steps), 0, -cos(TAU * i / steps))
		var b := Vector3(sin(TAU * (i + 1) / steps), 0, -cos(TAU * (i + 1) / steps))
		var over := (i / 2 + row) % 2 == 0
		var c := _weave.lightened(0.09) if over else _weave.darkened(0.07)
		# Each strand comes out over the one beside it and goes in under the next.
		var p0 := r + _over(i, row)
		var p1 := r + _over(i + 1, row)
		for j in sides:
			var u := Vector2.from_angle(TAU * j / sides) * thick
			var v := Vector2.from_angle(TAU * (j + 1) / sides) * thick
			k.quad_out(a * (p0 + u.x) + Vector3.UP * (y + u.y), b * (p1 + u.x) + Vector3.UP * (y + u.y),
				b * (p1 + v.x) + Vector3.UP * (y + v.y), a * (p0 + v.x) + Vector3.UP * (y + v.y), c, (a + b) * 0.5 * p0 + Vector3.UP * y)


## A closed wall inside the coils, so no sea shows between them.
static func _lining(k: MeshKit) -> void:
	var tone := _weave.darkened(0.16)
	for i in 8:
		var y0 := -0.02 + i * 0.105
		var y1 := y0 + 0.105
		for j in 36:
			var a := Vector3(sin(TAU * j / 36.0), 0, -cos(TAU * j / 36.0))
			var b := Vector3(sin(TAU * (j + 1) / 36.0), 0, -cos(TAU * (j + 1) / 36.0))
			var p := a * (side(y0) - 0.012) + Vector3.UP * y0
			var q := b * (side(y0) - 0.012) + Vector3.UP * y0
			var r := b * (side(y1) - 0.012) + Vector3.UP * y1
			var s := a * (side(y1) - 0.012) + Vector3.UP * y1
			k.quad_out(p, q, r, s, tone, Vector3.UP * y0)
			k.quad_out(p, q, r, s, tone, (a + b) * 5.0)


## From further off, where every strand would only flicker: the same shape in smooth bands.
static func basket_far(tone: Color, rim: Color) -> ArrayMesh:
	return WalnutModel._make("balloon_basket_far:%s:%s" % [tone.to_html(false), rim.to_html(false)], func(k: MeshKit) -> void:
		var s := Soft.new()
		for i in 5:
			var y := 0.06 + i * 0.16
			s.ring(Vector3(0, y, 0), Vector2(side(y), side(y)), 0.095, tone.darkened(0.015 if i % 2 else 0.055))
		s.ring(Vector3(0, RIM_Y - 0.045, 0), Vector2(RIM_R, RIM_R), 0.11, rim.lightened(0.05))
		s.ball(Vector3(0, 0.0, 0), Vector3(1.50, 0.08, 1.50), HONEY.darkened(0.10), Basis.IDENTITY, 10)
		for x: float in [-0.60, 0.60]:
			s.limb(Vector3(x, -0.055, -1.08), Vector3(x, -0.055, 1.08), 0.065, 0.065, BARK, true, 8)
		for i in 4:
			var a := PI / 4 + PI / 2 * i
			var out := Vector3(sin(a), 0, -cos(a))
			s.limb(out * (RIM_R - 0.02) + Vector3.UP * 0.10, out * RING_R + Vector3.UP * RING_Y, 0.050, 0.040, REED, false, 6)
		s.ring(Vector3(0, RING_Y, 0), Vector2(RING_R, RING_R), 0.060, REED)
		s.ball(BURNER, Vector3(0.23, 0.17, 0.23), BRASS, Basis.IDENTITY, 6)
		DeepLooks.join(k, s))


## How far a strand stands out here: over two, under two.
static func _over(i: int, row: int) -> float:
	return 0.020 * sin(PI * 0.5 * (i + 2 * row))


## From the ring up to the cloth, and on along the seams to where it's widest.
static func _ropes(k: MeshKit) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		var out := Vector3(sin(a), 0, -cos(a))
		k.rod(out * RING_R + Vector3.UP * RING_Y, out * (MOUTH_R + 0.01) + Vector3.UP * (MOUTH_Y + 0.02), 0.017, 0.017, 6, ROPE, false)
	var s := Soft.new()
	s.ring(Vector3(0, MOUTH_Y, 0), Vector2(MOUTH_R + 0.012, MOUTH_R + 0.012), 0.028, ROPE)
	DeepLooks.join(k, s)


## The handle for the flame, on a cord with a knot. Its cord hangs from the origin.
static func _handle(k: MeshKit) -> void:
	var s := Soft.new()
	var end := Vector3(0, HANDLE.y - RING_Y + 0.05, 0)
	s.limb(Vector3.ZERO, end + Vector3.UP * 0.07, 0.011, 0.011, ROPE, false, 6)
	s.ball(end + Vector3.UP * 0.075, Vector3.ONE * 0.024, ROPE.darkened(0.08), Basis.IDENTITY, 6)
	s.limb(end + Vector3(-0.075, 0, 0), end + Vector3(0.075, 0, 0), 0.032, 0.032, CUSHION, true, 10)
	DeepLooks.join(k, s)


## A fat little sack with a tied neck, hanging from the rim.
static func _bag(k: MeshKit) -> void:
	var s := Soft.new()
	s.limb(Vector3.ZERO, Vector3(0, -0.12, 0), 0.010, 0.010, ROPE, false, 6)
	s.ball(Vector3(0, -0.30, 0.02), Vector3(0.115, 0.145, 0.095), SACK, Basis.IDENTITY, 9)
	s.ball(Vector3(0, -0.35, 0.02), Vector3(0.125, 0.105, 0.105), SACK.darkened(0.04), Basis.IDENTITY, 7)
	_band(s, Vector3(0, -0.165, 0.012), 0.040, 0.017, CUSHION)
	s.drop(Vector3(0, -0.165, 0.012), Vector3(0.03, -0.095, 0.01), 0.050, 0.040, SACK.lightened(0.05))
	s.ball(Vector3(0.02, -0.31, 0.112), Vector3(0.050, 0.050, 0.014), CUSHION, Basis.IDENTITY, 7)
	DeepLooks.join(k, s)


static func bag_mesh() -> ArrayMesh:
	return WalnutModel._make("balloon_bag", _bag)


## Long ribbons from the widest seam and short ones at the ring, that stream in the wind.
static func _ribbons(k: MeshKit, tone: Color) -> void:
	k.parts = true
	for i in 4:
		var a := PI / 4 + PI / 2 * i
		var out := Vector3(sin(a), 0, -cos(a))
		var across := Vector3(cos(a), 0, sin(a)) * 0.045
		for j in 2:
			var from := out * (RING_R + 0.055) + Vector3.UP * (RING_Y - 0.05) + across * (j - 0.5) * 1.5
			var c := tone if j == 0 else CREAM
			var last := from
			for n in 3:
				var next := from + Vector3(out.x * 0.05 * (n + 1), -0.20 * (n + 1) - 0.05 * j, out.z * 0.05 * (n + 1))
				var w := across * (0.42 - 0.08 * n)
				var move := out * 0.10 * (n + 1)
				var was := out * 0.10 * n
				k.part = 1.3 + i * 1.7 + j
				k.tri_to(last - w, last + w, next + w, last - w + was, last + w + was, next + w + move, c)
				k.tri_to(last - w, next + w, next - w, last - w + was, next + w + move, next - w + move, c)
				k.tri_to(last - w, next + w, last + w, last - w + was, next + w + move, last + w + was, c.darkened(0.1))
				k.tri_to(last - w, next - w, next + w, last - w + was, next - w + move, next + w + move, c.darkened(0.1))
				last = next


static func _bunting(k: MeshKit) -> void:
	k.parts = true
	var tones: Array[Color] = [Color("e8806e"), Color("f4d27a"), Color("5f9d92"), Color("f0a6b2"), Color("8cbde0")]
	for side_ in 4:
		var a := PI / 4 + PI / 2 * side_
		var b := a + PI / 2
		var last := Vector3.INF
		for i in 9:
			var t := i / 8.0
			var turn := lerpf(a, b, t)
			var r := lerpf(RIM_R + 0.05, RIM_R + 0.05, t)
			var at := Vector3(sin(turn) * r, 1.42 - 0.20 * sin(PI * t), -cos(turn) * r)
			if last.is_finite():
				k.rod(last, at, 0.008, 0.008, 4, ROPE, false)
				var mid := (last + at) * 0.5
				var w := (at - last) * 0.36
				var out := Vector3(sin(turn), 0, -cos(turn))
				k.cloth(mid - w, mid - Vector3.UP * 0.17, mid + w, out * 0.10, 1.0 + i * 0.6 + side_, tones[(i + side_) % tones.size()])
			last = at


# ------------------------------------------------------------------ the dial

## A round of brass in front of whoever flies. On its card stands how high to go for each way.
static func _dial(k: MeshKit) -> void:
	var s := Soft.new()
	s.ball(Vector3(0, -0.015, 0), Vector3(0.198, 0.045, 0.198), BRASS, Basis.IDENTITY, 11)
	s.ring(Vector3(0, 0.028, 0), Vector2(0.186, 0.186), 0.020, BRASS.lightened(0.12))
	s.limb(Vector3(0, -0.03, 0), Vector3(0, -0.13, 0.03), 0.035, 0.045, BRASS.darkened(0.15), true, 9)
	DeepLooks.join(k, s)


static func _card(k: MeshKit) -> void:
	for i in 36:
		var a := Vector3(sin(TAU * i / 36.0), 0, -cos(TAU * i / 36.0))
		var b := Vector3(sin(TAU * (i + 1) / 36.0), 0, -cos(TAU * (i + 1) / 36.0))
		k.tri(Vector3.ZERO, a * 0.172, b * 0.172, Color("fbf3df"))
		# Paler low down, deeper blue the higher the wind.
		k.quad_out(a * 0.150 + Vector3.UP * 0.002, b * 0.150 + Vector3.UP * 0.002, b * 0.172 + Vector3.UP * 0.002, a * 0.172 + Vector3.UP * 0.002,
			Color("f3d9a0").lerp(Color("6fa7c9"), i / 35.0), Vector3.DOWN)
	k.rod(Vector3.ZERO, Vector3.UP * 0.006, 0.030, 0.030, 14, Color("e8c98c"))


## A red leaf that points where the wind takes us now.
static func _needle(k: MeshKit) -> void:
	var s := Soft.new()
	s.drop(Vector3(0, 0, 0.045), Vector3(0, 0, -0.105), 0.026, 0.007, Color("c94f43"), false, Vector3.UP)
	s.ball(Vector3.ZERO, Vector3(0.017, 0.011, 0.017), BRASS, Basis.IDENTITY, 7)
	DeepLooks.join(k, s)


static func _flame_mesh() -> ArrayMesh:
	return WalnutModel._make("balloon_flame", func(k: MeshKit) -> void:
		var s := Soft.new()
		s.drop(Vector3.ZERO, Vector3.UP, 1.0, 1.0, Color.WHITE, false)
		k.verts = s.verts
		k.norms = s.norms
		k.cols = s.cols)
