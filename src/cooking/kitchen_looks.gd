class_name KitchenLooks
## The only moving clock in a kitchen is shared by all its shaders.

const CLAY := Color("bd6652")
const INK := Color("473541")
const SALT := Color("fbe5bc")
const IRON := Color("3e4251")
const MINT := Color("78aba1")
const WOOD := Color("c08c61")
const BRASS := Color("dba658")
const PAN_FOOD := Vector3(-0.45, 0.975, 0.14)
const POT_FOOD := Vector3(0.44, 1.137, 0.08)

static var _mesh := {}
static var _batches := {}
static var _move: ShaderMaterial
static var _steam: ShaderMaterial


static func time() -> void:
	RenderingServer.global_shader_parameter_set("kitchen_time", Clock.now)


static func move() -> ShaderMaterial:
	if _move == null:
		_move = ShaderMaterial.new()
		_move.shader = preload("res://shaders/kitchen.gdshader")
	return _move


static func steam_mat() -> ShaderMaterial:
	if _steam == null:
		_steam = ShaderMaterial.new()
		_steam.shader = preload("res://shaders/kitchen_steam.gdshader")
	return _steam


static func _cached(key: String, build: Callable) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build.call(k)
		_mesh[key] = k.commit()
	return _mesh[key]


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		"stove":
			_stove(k)
			_pan(k, PAN_FOOD - Vector3.UP * 0.031)
			_pot(k, POT_FOOD - Vector3.UP * 0.226)
			_card(k)
		KitchenRules.LONG:
			_long_stove(k)
			for lane: String in KitchenRules.lanes(kind):
				if KitchenRules.is_pan(lane):
					_pan(k, food_at(kind, lane) - Vector3.UP * 0.031)
				else:
					_pot(k, food_at(kind, lane) - Vector3.UP * 0.226)
			_card(k)
		"chopping_board":
			_board(k)
		"dinner_table":
			_table(k)
		_:
			return BakeLooks.build(k, kind) or ElectricLooks.build(k, kind)
	return true


static func profile(k: MeshKit, at: Vector3, points: Array, col: Color, depth := 1.0, sides := 24) -> void:
	for j in points.size() - 1:
		var a: Vector2 = points[j]
		var b: Vector2 = points[j + 1]
		var row_tint := col.lightened(0.055 * sin(j * 0.75))
		for i in sides:
			var from := i * TAU / sides
			var to := (i + 1) * TAU / sides
			var a0 := at + Vector3(cos(from) * a.x, a.y, sin(from) * a.x * depth)
			var a1 := at + Vector3(cos(to) * a.x, a.y, sin(to) * a.x * depth)
			var b0 := at + Vector3(cos(from) * b.x, b.y, sin(from) * b.x * depth)
			var b1 := at + Vector3(cos(to) * b.x, b.y, sin(to) * b.x * depth)
			# Going up the outside and back down the inside gives a real hollow.
			k.tri(a0, a1, b0, row_tint)
			k.tri(a1, b1, b0, row_tint)


static func _stove(k: MeshKit) -> void:
	for x: float in [-0.59, 0.59]:
		for z: float in [-0.27, 0.27]:
			k.blob(Vector3(x, 0.086, z), Vector3(0.162, 0.102, 0.143), CLAY.darkened(0.32), 6, 12)
	profile(k, Vector3.ZERO, [
		Vector2(0.50, 0.10), Vector2(0.77, 0.10), Vector2(0.87, 0.17), Vector2(0.93, 0.36),
		Vector2(0.945, 0.56), Vector2(0.917, 0.74), Vector2(0.849, 0.87), Vector2(0.727, 0.92), Vector2(0.0, 0.92),
	], CLAY, 0.625, 32)
	profile(k, Vector3.ZERO, [
		Vector2(0.85, 0.72), Vector2(0.936, 0.73), Vector2(0.945, 0.768), Vector2(0.932, 0.81),
		Vector2(0.878, 0.867), Vector2(0.827, 0.9), Vector2(0.65, 0.924), Vector2(0, 0.923),
	], SALT, 0.637, 32)
	for i in 14:
		var a := PI * (i + 0.65) / 15.0
		var side := Vector3(cos(a) * 0.922, 0.712, sin(a) * 0.582)
		k.blob(side, Vector3(0.018, 0.030, 0.019), CLAY.lightened(0.31), 4, 7)
		if i % 2 == 0:
			k.blob(side - Vector3.UP * 0.051, Vector3(0.019, 0.014, 0.016), BRASS.darkened(0.26), 4, 7)
	var door := Vector3(0, 0.397, 0.571)
	Homely._cushion(k, door, Vector3(0.715, 0.55, 0.132), IRON.darkened(0.15))
	Homely._cushion(k, door + Vector3.BACK * 0.073, Vector3(0.585, 0.426, 0.042), Color("38272e"))
	Homely._soft(k, door + Vector3(0, -0.247, 0.081), Vector3(0.61, 0.067, 0.179), 0.029, IRON)
	for x: float in [-0.25, 0.25]:
		k.blob(door + Vector3(x, 0.127, 0.12), Vector3.ONE * 0.038, BRASS, 5, 9)
	for i in 3:
		k.blob(door + Vector3(-0.14 + 0.13 * i, -0.133, 0.108), Vector3(0.112, 0.048, 0.043), Color("633c37").lightened(i * 0.08), 5, 10)
	# A little iron door sits open beside the hearth.
	var hinge := door + Vector3(0.351, 0.0, 0.02)
	var swing := Basis(Vector3.UP, -0.68)
	Homely._cushion(k, hinge + swing * Vector3(0.11, 0, 0), Vector3(0.26, 0.43, 0.082), IRON, swing)
	Homely._soft(k, hinge + swing * Vector3(0.123, 0.024, 0.043), Vector3(0.098, 0.054, 0.05), 0.025, BRASS, swing)
	for x: float in [-0.45, 0.44]:
		Homely._hoop(k, Vector3(x, 0.926, 0.08), 0.277, 0.025, IRON, Basis.IDENTITY, 20)


## Where the food lies in a pan or a pot.
static func food_at(kind: String, lane: String) -> Vector3:
	var at := PAN_FOOD if KitchenRules.is_pan(lane) else POT_FOOD
	return at if kind != KitchenRules.LONG else Vector3(KitchenRules.LONG_X[lane], at.y, at.z)


## A long clay hearth for a busy kitchen: one fire behind two doors, room for four on top.
static func _long_stove(k: MeshKit) -> void:
	for x: float in [-1.16, -0.4, 0.4, 1.16]:
		for z: float in [-0.30, 0.30]:
			k.blob(Vector3(x, 0.086, z), Vector3(0.162, 0.102, 0.143), CLAY.darkened(0.32), 6, 12)
	Homely._soft(k, Vector3(0, 0.50, 0), Vector3(2.90, 0.80, 1.16), 0.30, CLAY)
	RoundLooks._board(k, Vector3(0, 0.855, 0), Vector3(2.92, 0.135, 1.20), 0.42, 0.06, SALT)
	for i in 25:
		var x := -1.26 + i * 0.105
		k.blob(Vector3(x, 0.735, 0.573), Vector3(0.018, 0.030, 0.019), CLAY.lightened(0.31), 4, 7)
		if i % 2 == 0:
			k.blob(Vector3(x, 0.684, 0.576), Vector3(0.019, 0.014, 0.016), BRASS.darkened(0.26), 4, 7)
	for side: float in [-1.0, 1.0]:
		var door := Vector3(side * 0.62, 0.397, 0.571)
		Homely._cushion(k, door, Vector3(0.715, 0.55, 0.132), IRON.darkened(0.15))
		Homely._cushion(k, door + Vector3.BACK * 0.073, Vector3(0.585, 0.426, 0.042), Color("38272e"))
		Homely._soft(k, door + Vector3(0, -0.247, 0.081), Vector3(0.61, 0.067, 0.179), 0.029, IRON)
		for x: float in [-0.25, 0.25]:
			k.blob(door + Vector3(x, 0.127, 0.12), Vector3.ONE * 0.038, BRASS, 5, 9)
		for i in 3:
			k.blob(door + Vector3(-0.14 + 0.13 * i, -0.133, 0.108), Vector3(0.112, 0.048, 0.043), Color("633c37").lightened(i * 0.08), 5, 10)
		var hinge := door + Vector3(side * 0.351, 0.0, 0.02)
		var swing := Basis(Vector3.UP, -0.68 * side)
		Homely._cushion(k, hinge + swing * Vector3(side * 0.11, 0, 0), Vector3(0.26, 0.43, 0.082), IRON, swing)
		Homely._soft(k, hinge + swing * Vector3(side * 0.123, 0.024, 0.043), Vector3(0.098, 0.054, 0.05), 0.025, BRASS, swing)
	CafeLooks.scallop(k, Vector3(0, 0.34, 0.585), 0.17, 0.022, SALT)
	for lane: String in KitchenRules.LONG_X:
		Homely._hoop(k, Vector3(KitchenRules.LONG_X[lane], 0.926, 0.08), 0.277, 0.025, IRON, Basis.IDENTITY, 20)


static func _pan(k: MeshKit, at: Vector3) -> void:
	profile(k, at, [
		Vector2(0, 0), Vector2(0.236, 0.0), Vector2(0.29, 0.026), Vector2(0.321, 0.074),
		Vector2(0.317, 0.096), Vector2(0.296, 0.099), Vector2(0.278, 0.059), Vector2(0.22, 0.025), Vector2(0, 0.025),
	], IRON, 0.94, 24)
	var shaft := at + Vector3(-0.23, 0.045, 0.19)
	var tip := shaft + Vector3(-0.33, 0.064, 0.245)
	k.rod(shaft, tip, 0.027, 0.024, 8, IRON)
	k.rod(shaft.lerp(tip, 0.30), tip, 0.044, 0.036, 10, WOOD)
	k.blob(tip, Vector3.ONE * 0.036, WOOD, 6, 10)
	k.blob(shaft.lerp(tip, 0.39), Vector3.ONE * 0.045, BRASS, 5, 10)
	Homely._hoop(k, tip + Vector3(-0.036, 0, 0.038), 0.034, 0.010, BRASS, Basis.IDENTITY, 12)


static func _pot(k: MeshKit, at: Vector3) -> void:
	profile(k, at, [
		Vector2(0.0, 0.012), Vector2(0.195, 0.014), Vector2(0.252, 0.065), Vector2(0.291, 0.159),
		Vector2(0.289, 0.242), Vector2(0.272, 0.279), Vector2(0.247, 0.277), Vector2(0.236, 0.229),
		Vector2(0.205, 0.080), Vector2(0.0, 0.054),
	], MINT, 1.0, 24)
	Homely._hoop(k, at + Vector3.UP * 0.258, 0.280, 0.018, SALT, Basis.IDENTITY, 24)
	Homely._hoop(k, at + Vector3.UP * 0.102, 0.274, 0.015, MINT.darkened(0.25), Basis.IDENTITY, 24)
	for x: float in [-1, 1]:
		var at_handle := at + Vector3(x * 0.293, 0.188, 0)
		Homely._hoop(k, at_handle, 0.078, 0.019, MINT.darkened(0.26), Basis(Vector3.RIGHT, PI / 2.0), 14)
		k.blob(at_handle + Vector3(x * 0.065, 0.023, 0.0), Vector3(0.034, 0.036, 0.038), SALT, 5, 8)


static func _card(k: MeshKit) -> void:
	Homely._soft(k, Vector3(0, 0.959, -0.403), Vector3(0.58, 0.08, 0.29), 0.036, WOOD)
	var turn := Basis(Vector3.RIGHT, -0.12)
	Homely._soft(k, Vector3(0, 1.177, -0.465), Vector3(0.61, 0.435, 0.084), 0.038, WOOD, turn)
	Homely._soft(k, Vector3(0, 1.18, -0.417), Vector3(0.537, 0.364, 0.028), 0.013, SALT, turn)
	for x: float in [-0.115, 0.115]:
		Homely._hoop(k, Vector3(x, 1.386, -0.474), 0.037, 0.008, BRASS, Basis(Vector3.BACK, PI / 2), 10)


static func _board(k: MeshKit) -> void:
	Homely._soft(k, Vector3(0, 0.042, 0), Vector3(0.68, 0.082, 0.40), 0.040, WOOD)
	Homely._soft(k, Vector3(0, 0.084, 0), Vector3(0.611, 0.015, 0.339), 0.007, SALT.darkened(0.14))
	for i in 4:
		var z := -0.120 + i * 0.077
		Homely._path(k, [Vector3(-0.265, 0.091, z), Vector3(-0.124, 0.092, z - 0.012), Vector3(0.065, 0.092, z + 0.008), Vector3(0.255, 0.092, z + 0.001)], 0.0032, WOOD.lightened(0.11))
	Homely._hoop(k, Vector3(0.318, 0.049, 0.008), 0.055, 0.011, BRASS, Basis.IDENTITY, 14)
	for x: float in [-0.24, 0.24]:
		for z: float in [-0.13, 0.13]:
			k.blob(Vector3(x, 0.006, z), Vector3(0.056, 0.023, 0.046), INK, 4, 8)


static func _table(k: MeshKit, runner := true) -> void:
	for i in 4:
		var angle := TAU * (i + 0.5) / 4.0
		var axis := Vector3(cos(angle), 0, sin(angle))
		var toe := axis * 0.66 + Vector3.UP * 0.079
		k.blob(toe, Vector3(0.12, 0.093, 0.12), MINT.darkened(0.30), 6, 10)
		Homely._path(k, [toe, axis * 0.61 + Vector3.UP * 0.20, axis * 0.52 + Vector3.UP * 0.55, axis * 0.54 + Vector3.UP * 0.78], 0.061, MINT.darkened(0.15))
	profile(k, Vector3.ZERO, [
		Vector2(0.0, 0.74), Vector2(0.67, 0.74), Vector2(0.83, 0.763),
		Vector2(0.891, 0.802), Vector2(0.884, 0.845), Vector2(0.85, 0.882), Vector2(0, 0.892),
	], WOOD, 1.0, 32)
	Homely._hoop(k, Vector3.UP * 0.825, 0.867, 0.022, WOOD.darkened(0.18), Basis.IDENTITY, 32)
	Homely._hoop(k, Vector3.UP * 0.872, 0.819, 0.010, WOOD.lightened(0.19), Basis.IDENTITY, 32)
	for i in 24:
		var a := i * TAU / 24.0
		k.blob(Vector3(cos(a) * 0.811, 0.883, sin(a) * 0.811), Vector3(0.018, 0.009, 0.018), SALT.darkened(0.09), 4, 7)
	if runner:
		_runner(k)


static func _runner(k: MeshKit) -> void:
	var turn := Basis(Vector3.UP, PI / 4.0)
	var cream := Color("f4d0a1")
	Homely._soft(k, Vector3.UP * 0.898, Vector3(0.53, 0.022, 0.53), 0.010, cream, turn)
	for i in 5:
		var x := -0.184 + i * 0.092
		k.rod(turn * Vector3(x, 0.911, -0.24), turn * Vector3(x, 0.911, 0.24), 0.007, 0.007, 6, Color("b9675c"))
	for i in 15:
		var x := -0.252 + i * 0.036
		for side: float in [-1.0, 1.0]:
			var a := turn * Vector3(x, 0.901, side * 0.248)
			var b := turn * Vector3(x + 0.011 * sin(i * 1.95), 0.898 - 0.003 * (i % 2), side * 0.294)
			k.rod(a, b, 0.007, 0.004, 6, cream.darkened(0.10))


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	if p.kind in ElectricData.KINDS:
		ElectricLooks.furnish(base, p, root, body)
		return
	if p.kind in Baking.PIECES:
		BakeLooks.furnish(base, p, root, body)
		return
	if p.kind == "dinner_table":
		base._mesh(root, _cached("dinner_table_wood", _table.bind(false)))
		var cloth := base._mesh(root, _cached("dinner_table_runner", _runner), move())
		cloth.set_instance_shader_parameter("cooking", Vector4(9, 0, 0, 0))
		cloth.set_instance_shader_parameter("kitchen_pose", Vector4(0, 0, p.id, 0))
	else:
		base._mesh(root, Pieces.plain(p.kind))
	if KitchenRules.is_stove(p.kind):
		base.kitchen.stoves[p.id] = p
		var long := p.kind == KitchenRules.LONG
		if long:
			base._block(body, Vector3(0, 0.46, 0), Vector3(2.86, 0.92, 1.12))
		else:
			_round_shape(body, Vector3(0, 0.495, 0), 0.895, 0.84, 0.63)
		_pick(base, p, root, "fire", Vector3(0.0, 0.40, 0.62), Vector3(2.0 if long else 0.715, 0.56, 0.13))
		for lane: String in KitchenRules.lanes(p.kind):
			_pick(base, p, root, lane, KitchenRules.lane_at(p.kind, lane), Vector3(0.65, 0.125, 0.61) if KitchenRules.is_pan(lane) else Vector3(0.59, 0.277, 0.56))
		_pick(base, p, root, "card", Vector3(0, 1.19, -0.44), Vector3(0.58, 0.40, 0.11))
		var flame := base._mesh(root, _cached("fire", _flames), move())
		flame.position = Vector3(-0.62 if long else 0.0, 0.31, 0.692)
		p.parts.flame = flame
		if long:
			p.parts.flame2 = base._mesh(root, _cached("fire", _flames), move())
			p.parts.flame2.position = Vector3(0.62, 0.31, 0.692)
		var label := Label3D.new()
		label.position = Vector3(0, 1.196, -0.398)
		label.rotation.x = -0.12
		label.font = UiKit.FONT
		label.pixel_size = 0.0019
		label.font_size = 28
		label.modulate = INK
		label.outline_size = 0
		label.no_depth_test = false
		label.width = 248
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		root.add_child(label)
		p.parts.card_text = label
		for lane: String in KitchenRules.lanes(p.kind):
			var fill := Node3D.new()
			fill.position = food_at(p.kind, lane)
			root.add_child(fill)
			p.parts[lane] = fill
	elif p.kind == "chopping_board":
		base.kitchen.boards[p.id] = p
		base._block(body, Vector3.UP * 0.054, Vector3(0.70, 0.126, 0.40))
		var food := Node3D.new()
		food.position.y = 0.093
		root.add_child(food)
		p.parts.board_food = food
		var knife := base._mesh(root, _cached("knife", _knife), move())
		p.parts.knife = knife
	elif p.kind == "dinner_table":
		_round_shape(body, Vector3(0, 0.80, 0), 0.885, 0.18)
		for i in 4:
			var side := Vector3(cos(TAU * (i + 0.5) / 4), 0, sin(TAU * (i + 0.5) / 4))
			_round_shape(body, side * 0.61 + Vector3.UP * 0.40, 0.077, 0.68)


static func _round_shape(body: StaticBody3D, at: Vector3, radius: float, height: float, depth := 1.0) -> void:
	var shape := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for i in 16:
		var a := TAU * i / 16.0
		var side := Vector3(cos(a) * radius, 0, sin(a) * radius * depth)
		pts.append(side + Vector3.UP * height * 0.5)
		pts.append(side - Vector3.UP * height * 0.5)
	shape.points = pts
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = at
	body.add_child(col)


static func _pick(base: Base, p: Base.Piece, root: Node3D, lane: String, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.set_meta("piece", p.id)
	body.set_meta("kitchen_lane", lane)
	root.add_child(body)
	base._block(body, at, size)


static func _flames(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.018, -0.013), Vector3(0.217, 0.045, 0.038), MeshKit.glow(Color("c95338"), 0.44), 6, 14)
	for i in 4:
		var x := -0.155 + i * 0.101
		var h: float = [0.137, 0.234, 0.186, 0.117][i]
		var at := Vector3(x, 0.029, -0.021)
		_flame_tongue(k, at, h, 0.065, 0.025, MeshKit.glow(Color("f7873c"), 0.43))
		_flame_tongue(k, at + Vector3(0, -0.016, 0.019), h * 0.68, 0.039, 0.015, MeshKit.glow(Color("ffc762"), 0.56))
	for i in 5:
		var at := Vector3(-0.161 + i * 0.080, 0.014 + 0.012 * sin(i * 1.6), 0.039)
		k.blob(at, Vector3(0.023, 0.018, 0.014), MeshKit.glow(Color("d95832"), 0.52), 4, 8)


static func _flame_tongue(k: MeshKit, at: Vector3, tall: float, wide: float, deep: float, col: Color) -> void:
	var tip := at + Vector3(wide * 0.44, tall, 0)
	var middle := at + Vector3(-wide * 0.19, tall * 0.42, 0)
	k.rod(at, middle, wide * 0.81, wide, 10, col)
	for side: float in [-1.0, 1.0]:
		k.tri_out(middle + Vector3(wide, 0.0, 0.0), middle + Vector3(0, 0, side * deep), tip, col, middle)
		k.tri_out(middle + Vector3(0, 0, side * deep), middle - Vector3(wide, 0.0, 0.0), tip, col, middle)


static func _knife(k: MeshKit) -> void:
	var turn := Basis(Vector3.BACK, 0.16)
	Homely._soft(k, Vector3(0.178, 0.216, -0.048), Vector3(0.036, 0.119, 0.235), 0.016, Color("92abae"), turn)
	Homely._soft(k, Vector3(0.181, 0.169, -0.055), Vector3(0.024, 0.018, 0.205), 0.008, Color("d8e8e0"), turn)
	Homely._soft(k, Vector3(0.182, 0.251, 0.15), Vector3(0.058, 0.052, 0.189), 0.025, MINT)
	for z: float in [0.121, 0.175]:
		k.blob(Vector3(0.186, 0.279, z), Vector3(0.014, 0.008, 0.014), BRASS, 5, 8)


static func _spoon(k: MeshKit) -> void:
	k.blob(Vector3(0.13, 0.004, 0.068), Vector3(0.076, 0.041, 0.055), WOOD, 6, 11)
	k.blob(Vector3(0.121, 0.027, 0.067), Vector3(0.053, 0.017, 0.039), SALT.darkened(0.24), 5, 10)
	k.rod(Vector3(0.173, 0.016, 0.057), Vector3(0.303, 0.263, 0.104), 0.018, 0.023, 8, WOOD)
	k.blob(Vector3(0.302, 0.263, 0.103), Vector3.ONE * 0.024, BRASS, 5, 9)


static func _slide(base: Base, p: Base.Piece, slide: Dictionary, at: float) -> void:
	var mesh := base._mesh(p.node, chopped_mesh(slide.item, KitchenRules.CUTS), move())
	mesh.position.y = 0.09
	var toward: Vector3 = slide.to
	var travel := Vector2(toward.x, toward.z).limit_length(0.57)
	mesh.set_instance_shader_parameter("cooking", Vector4(10, at, 0, 0))
	mesh.set_instance_shader_parameter("kitchen_pose", Vector4(travel.x, travel.y, 0, 0))
	mesh.custom_aabb = AABB(Vector3(-0.67, 0, -0.67), Vector3(1.34, 0.46, 1.34))
	p.node.get_tree().create_timer(0.57, false).timeout.connect(mesh.queue_free)


static func prep_mesh(id: String) -> Mesh:
	return _cached("prep:" + id, _prep_pan.bind(id))


static func _prep_pan(k: MeshKit, id: String) -> void:
	_pan(k, Vector3.ZERO)
	if not id.is_empty():
		_chopped(k, id, KitchenRules.CUTS, Vector3.UP * 0.024)


static func chopped_mesh(id: String, cuts: int) -> ArrayMesh:
	return _cached("cut:%s:%d" % [id, cuts], _chopped.bind(id, cuts))


static func _chopped(k: MeshKit, id: String, cuts: int, offset := Vector3.ZERO) -> void:
	var col := Cookbook.food_color(id)
	var parts := 2 + cuts * 2
	var r := 0.124 / sqrt(parts)
	for i in parts:
		var angle := i * 2.399
		var x := (float(i % 4) - minf(parts - 1, 3) * 0.5) * 0.092
		var z := (floorf(float(i) / 4.0) - floorf(float(parts - 1) / 4.0) * 0.5) * 0.102
		var at := offset + Vector3(x + 0.010 * sin(angle), r * 0.57, z + 0.010 * cos(angle))
		Homely._soft(k, at, Vector3(r * 1.87, r * 1.10, r * 1.62), r * 0.34, col.lightened(0.08 * (i % 3)), Basis(Vector3.UP, angle))
		k.blob(at + Vector3.UP * r * 0.48, Vector3(r * 0.43, 0.006, r * 0.34), col.lightened(0.26), 4, 8)


static func ingredient_mesh(id: String) -> Mesh:
	if id.begins_with("catch:"):
		var n := Cookbook.fish_index(id)
		return FishMesh.get_mesh(maxi(0, n))
	return Items.mesh_of(id)


static func plate_mesh(id: String) -> Mesh:
	return DishLooks.mesh(Items.LIST[id].dish)


static func dress(base: Base, p: Base.Piece) -> void:
	if p.kind in ElectricData.KINDS:
		ElectricLooks.dress(base, p)
		return
	if p.kind in Baking.PIECES:
		BakeLooks.dress(base, p)
		return
	if KitchenRules.is_stove(p.kind):
		_dress_stove(base, p)
	elif p.kind == "chopping_board":
		_dress_board(base, p)
	if p.data.has("plates") or p.parts.has("plate_root"):
		_dress_table(base, p)


static func _dress_board(base: Base, p: Base.Piece) -> void:
	var slide: Dictionary = p.data.get("slide", {})
	var slide_at := float(slide.get("at", -2.0))
	if Clock.now - slide_at < 0.54 and p.parts.get("slide_at") != slide_at:
		p.parts.slide_at = slide_at
		_slide(base, p, slide, slide_at)
	var b: Dictionary = p.data.get("board", {})
	if p.parts.get("seen_board") == b:
		return
	var old: Dictionary = p.parts.get("seen_board", {})
	p.parts.seen_board = b.duplicate()
	var root: Node3D = p.parts.board_food
	_clear(root)
	var cuts := int(b.get("cuts", 0))
	var knife: MeshInstance3D = p.parts.knife
	knife.visible = not b.is_empty()
	if b.is_empty():
		return
	var id: String = b.id
	var hit_at: float = b.get("cut_at", -100.0)
	knife.set_instance_shader_parameter("cooking", Vector4(5, hit_at, 0, 0))
	if cuts == 0:
		var m := base._mesh(root, ingredient_mesh(id))
		var box := m.mesh.get_aabb()
		var size := 0.29 / maxf(0.001, box.size.length())
		m.scale = Vector3.ONE * size
		m.position = -box.get_center() * size + Vector3.UP * box.size.y * size * 0.48
	else:
		var m := base._mesh(root, chopped_mesh(id, cuts), move())
		m.set_instance_shader_parameter("cooking", Vector4(7, hit_at, 0, 0))
	if cuts > int(old.get("cuts", 0)) and Clock.now - hit_at < 0.32 and _near_ear(base, p.pos):
		Sfx.play_at("kitchen_chop", p.pos + Vector3.UP * 0.13, -8.0, 1.0 + cuts * 0.1, 12.0)


static func _dress_stove(base: Base, p: Base.Piece) -> void:
	var d := p.data
	var end := float(d.get("fire_until", -1.0))
	if p.parts.has("flame"):               # an electric one has none
		var flame: MeshInstance3D = p.parts.flame
		flame.visible = end >= Clock.now - 0.8
		flame.set_instance_shader_parameter("cooking", Vector4(1, 0, 0, end))
		flame.set_instance_shader_parameter("kitchen_pose", Vector4(0, 0, p.id, 0))
	if p.parts.has("flame2"):
		var other: MeshInstance3D = p.parts.flame2
		other.visible = p.parts.flame.visible
		other.set_instance_shader_parameter("cooking", Vector4(1, 0, 0, end))
		other.set_instance_shader_parameter("kitchen_pose", Vector4(0, 0, p.id + 3, 0))
	var card: String = d.get("card", "")
	var label: Label3D = p.parts.card_text
	var text := "Kitchen\nrecipes"
	if Cookbook.DISHES.has(card):
		text = Cookbook.DISHES[card][0] + "\n" + ("Pan" if Cookbook.DISHES[card][1] == "pan" else "Pot")
	elif OwnDish.pages.has(card):
		text = "%s\n%s's own  ·  %s" % [OwnDish.title(card), OwnDish.pages[card].by, OwnDish.FORMS[OwnDish.vessel(card)]]
	if label.text != text:
		label.text = text
	for lane: String in KitchenRules.lanes(p.kind):
		_dress_vessel(base, p, lane)


static func _dress_vessel(base: Base, p: Base.Piece, lane: String) -> void:
	var v := KitchenRules.get_vessel(p, lane)
	var root: Node3D = p.parts[lane]
	var food: Array = v.get("food", [])
	var old: Array = root.get_meta("food", [])
	if food != old:
		_clear(root)
		root.set_meta("food", food.duplicate(true))
		if not food.is_empty():
			_fill(base, root, food, lane)
	if food.is_empty():
		return
	var pan := KitchenRules.is_pan(lane)
	var flip := float(v.get("flip_at", -100.0))
	var last_flip: float = root.get_meta("flip", -100.0)
	root.set_meta("flip", flip)
	if flip > last_flip and Clock.now - flip < 0.35 and _near_ear(base, p.pos):
		Sfx.play_at("kitchen_flip", p.pos + PAN_FOOD, -6.0, 1.0, 14.0)
	var at: float = p.data.get("fire_start", Clock.now)
	var end: float = p.data.get("fire_until", at)
	var heat := float(p.data.get("fire_heat", 0.0)) - float(v.heat)
	if p.data.has("fire_rate"):                # not a fire's pace: ElectricView comes by every frame
		heat = KitchenRules.age(p, v)
		at = Clock.now
		end = Clock.now + 1.0
		if not KitchenRules.lit(p):
			at = Clock.now - 5.0
			end = at
	var stir := float(v.get("stir_at", -100.0))
	var spoon := float(v.get("spoon", 0.0))
	var was := spoon - wrapf(spoon - float(v.get("spoon_was", spoon)), -PI, PI)
	var fill: MeshInstance3D = root.get_node("Food")
	var mode := 2 if pan else 4
	if pan and flip > -100.0:
		mode = 3
	fill.set_instance_shader_parameter("cooking", Vector4(mode, at if mode == 2 else (flip if pan else stir), heat, end))
	fill.set_instance_shader_parameter("kitchen_pose", Vector4(spoon, float(v.get("flip_heat", 0.0)), p.id, was))
	if not pan:
		fill.set_instance_shader_parameter("soup_heat", Vector4(at, end, heat - float(v.get("stir_heat", 0.0)), float(v.get("caught", 0.0))))
	var vapour: MeshInstance3D = root.get_node("Steam")
	vapour.set_instance_shader_parameter("steam_pose", Vector4(p.id * 0.13, heat, at, end))
	vapour.set_instance_shader_parameter("steam_strength", 0.75 if pan else 1.23)
	if not pan:
		var bubbles: MeshInstance3D = root.get_node("Bubbles")
		bubbles.set_instance_shader_parameter("cooking", Vector4(6, at, heat, end))
		bubbles.visible = end > Clock.now
		var spoon_mesh: MeshInstance3D = root.get_node("Spoon")
		spoon_mesh.set_instance_shader_parameter("cooking", Vector4(8, stir, 0, 0))
		spoon_mesh.set_instance_shader_parameter("kitchen_pose", Vector4(spoon, 0, 0, was))


static func _fill(base: Base, root: Node3D, food: Array, lane: String) -> void:
	var pan := KitchenRules.is_pan(lane)
	var key := ("pan" if pan else "pot") + str(food)
	if not _batches.has(key):
		if _batches.size() >= 96:
			_batches.erase(_batches.keys()[0])
		var k := MeshKit.new()
		_vessel_food(k, food, pan)
		_batches[key] = k.commit()
	var m := base._mesh(root, _batches[key], move())
	m.name = "Food"
	m.custom_aabb = AABB(Vector3(-0.41, -0.20, -0.37), Vector3(0.82, 0.85, 0.82))
	var vapour := base._mesh(root, _cached("steam", _vapour.bind(false)), steam_mat())
	vapour.name = "Steam"
	vapour.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vapour.custom_aabb = AABB(Vector3(-0.41, 0.0, -0.37), Vector3(0.82, 0.71, 0.82))
	if not pan:
		var bubbles := base._mesh(root, _cached("bubbles", _vapour.bind(true)), move())
		bubbles.name = "Bubbles"
		base._mesh(root, _cached("spoon", _spoon), move()).name = "Spoon"


static func _vessel_food(k: MeshKit, food: Array, pan: bool) -> void:
	if not pan:
		var recipe := Cookbook.pick("pot", food)
		var base_col := Color(Cookbook.row(recipe)[5]).lightened(0.11)
		k.blob(Vector3(0, -0.017, 0), Vector3(0.242, 0.029, 0.24), base_col, 6, 22)
	for i in food.size():
		var f: Dictionary = food[i]
		var col := Cookbook.food_color(f.id)
		var cells := 5 if f.cut else 2
		if f.id == "sea_salt":
			cells = 7
		for j in cells:
			var a := (i * 5 + j) * 2.399
			var r := 0.121 + 0.069 * sin(a * 1.44)
			var at := Vector3(cos(a) * r, 0.037, sin(a) * r)
			var radius := 0.034 if cells > 2 else 0.068
			if f.id == "sea_salt":
				radius = 0.017
			if f.id == "egg" and not f.cut:
				k.blob(at, Vector3(radius * 1.52, radius * 0.42, radius * 1.12), SALT, 6, 11)
				k.blob(at + Vector3.UP * 0.023, Vector3(radius * 0.65, radius * 0.44, radius * 0.68), col, 6, 11)
			elif f.id.begins_with("catch:") and pan:
				var fish := Vector3(radius * 1.76, radius * 0.61, radius * 1.03)
				k.blob(at, fish, col, 6, 12, 0.0, null, col.darkened(0.30))
				for line in 3:
					var slash := at + Vector3((line - 1) * radius * 0.64, radius * 0.54, -radius * 0.44)
					k.rod(slash, slash + Vector3(radius * 0.30, radius * 0.03, radius * 0.80), radius * 0.14, radius * 0.12, 6, col.darkened(0.26))
			else:
				k.blob(at, Vector3(radius * (1.35 if pan else 1.0), radius * 0.67, radius), col, 5, 9, 0.0, null, col.darkened(0.23))


static func _vapour(k: MeshKit, bubble: bool) -> void:
	k.parts = true
	for i in (9 if bubble else 8):
		var a := i * 2.399
		var r := 0.06 + 0.03 * (i % 4)
		var at := Vector3(cos(a) * r, 0.016 + 0.02 * (i % 3), sin(a) * r)
		k.away = at
		k.part = fposmod(float(i) * 0.371, 1.0)
		var size := 0.021 if bubble else 0.065 + 0.015 * (i % 4)
		k.blob(at, Vector3(size, size * 0.79, size), Color("ffe9c2"), 5, 8)


static func _dress_table(base: Base, p: Base.Piece) -> void:
	var plates: Dictionary = p.data.get("plates", {})
	var seen := [plates, p.data.get("slices", {})]
	if p.parts.get("seen_plates") == seen:
		return
	p.parts.seen_plates = seen.duplicate(true)
	var root: Node3D = p.parts.get("plate_root")
	if root == null:
		root = Node3D.new()
		p.parts.plate_root = root
		p.node.add_child(root)
	_clear(root)
	var where := KitchenRules.spots(p)
	for n: int in plates:
		if n < 0 or n >= where.size() or not Cookbook.serving(plates[n]):
			continue
		var left: int = p.data.get("slices", {}).get(n, Baking.SLICES)
		var m := base._mesh(root, BakeLooks.on_table(plates[n], left) if Baking.whole(plates[n]) else plate_mesh(plates[n]))
		m.scale = Vector3.ONE * 0.44
		m.position = where[n]
		m.rotation.y = n * 1.53


static func _clear(root: Node3D) -> void:
	for child: Node in root.get_children():
		root.remove_child(child)
		child.queue_free()


static func _near_ear(base: Base, at: Vector3) -> bool:
	if Net.dedicated or DisplayServer.get_name() == "headless":
		return false
	var camera := base.get_viewport().get_camera_3d()
	return camera != null and camera.global_position.distance_squared_to(at) < 14.0 * 14.0


static func ambience(stoves: Dictionary, camera: Camera3D) -> float:
	if camera == null or not Net.active:
		return 0.45
	var nearest: Base.Piece
	var distance := 12.0
	for p: Base.Piece in stoves.values():
		if not KitchenRules.lit(p) or not KitchenRules.lanes(p.kind).any(func(lane: String) -> bool: return p.data.has(lane)):
			continue
		var d := p.pos.distance_to(camera.global_position)
		if d < distance:
			nearest = p
			distance = d
	if nearest != null:
		var pan := nearest.data.has("pan") or nearest.data.has("pan2")
		Sfx.play_at("kitchen_sizzle" if pan else "kitchen_bubble", nearest.pos + Vector3.UP, -12.5, 1.0, 12.0)
		return 1.24 if pan else 1.43
	return 0.45
