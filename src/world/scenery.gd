class_name Scenery
extends Node3D
## Everything that just sits there: pier, shop, trees, rocks, plants, the wreck.

const DECK := 1.3
const PIER_START := -28.0
const PIER_END := -60.0
const PIER_HALF := 1.6
const SPAWN := Vector3(0, 2.0, -34)
## x, z and the direction that leads onto the planks.
const LADDERS := [[Vector2(1.95, -56), Vector3.LEFT], [Vector2(-1.95, -42), Vector3.RIGHT]]
const SHOP := Vector3(-9.5, 0, -19)

var terrain: Terrain
var shop_spot := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _paint: ShaderMaterial


func _ready() -> void:
	_rng.seed = 77
	_paint = material()
	_pier()
	_shop()
	_trees()
	_rocks()
	_sea_plants()
	_wreck()
	_clouds()


static func material(sway := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/lowpoly.gdshader")
	m.set_shader_parameter("sway", sway)
	return m


func _show(kit: MeshKit, at := Transform3D.IDENTITY, solid := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	mi.material_override = _paint
	mi.transform = at
	add_child(mi)
	if solid:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(kit.verts)
		_solid(shape, at)
	return mi


func _solid(shape: Shape3D, at: Transform3D) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	body.transform = at
	add_child(body)


func _solid_box(center: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var b := BoxShape3D.new()
	b.size = size
	_solid(b, Transform3D(turn, center))


func _pier() -> void:
	var kit := MeshKit.new()
	var wood := [Color("b98a5c"), Color("a87a50"), Color("c4986a"), Color("9d7049")]
	var z := PIER_START
	while z > PIER_END:
		kit.box(Vector3(_rng.randf_range(-0.05, 0.05), DECK - 0.08, z - 0.25), Vector3(PIER_HALF * 2 + _rng.randf_range(-0.1, 0.15), 0.14, 0.45), wood[_rng.randi() % 4])
		z -= 0.5
	z = PIER_START - 1.0
	while z >= PIER_END - 0.1:
		for x: float in [-PIER_HALF + 0.1, PIER_HALF - 0.1]:
			var ground := terrain.height(x, z)
			kit.rod(Vector3(x, maxf(ground - 0.5, -18.0), z), Vector3(x, DECK + 0.45, z), 0.17, 0.14, 6, Color("7a5638"))
		z -= 6.0
	for x: float in [-PIER_HALF + 0.15, PIER_HALF - 0.15]:
		kit.box(Vector3(x, DECK - 0.25, (PIER_START + PIER_END) * 0.5), Vector3(0.15, 0.2, PIER_START - PIER_END), Color("86603f"))
	for ladder: Array in LADDERS:
		var at: Vector2 = ladder[0]
		var out: Vector3 = -ladder[1]
		var base := Vector3(at.x, 0, at.y) - out * 0.22
		for side: float in [-0.3, 0.3]:
			kit.rod(base + Vector3(0, -2.2, side), base + Vector3(0, DECK + 0.7, side), 0.05, 0.05, 5, Color("e8e0cc"))
		for i in 9:
			kit.rod(base + Vector3(0, -2.0 + i * 0.4, -0.3), base + Vector3(0, -2.0 + i * 0.4, 0.3), 0.04, 0.04, 4, Color("e8e0cc"))
	# Ramp up from the sand.
	var ramp := Basis(Vector3.RIGHT, -atan2(-DECK + 0.45, 5.0))
	kit.box(Vector3(0, DECK * 0.5 + 0.2, PIER_START + 2.4), Vector3(PIER_HALF * 2, 0.14, 5.1), wood[0], ramp)
	_solid_box(Vector3(0, DECK * 0.5 + 0.2, PIER_START + 2.4), Vector3(PIER_HALF * 2, 0.14, 5.1), ramp)
	# Lamp at the far end, so there is something to swim home to.
	var post := Vector3(PIER_HALF - 0.1, DECK, PIER_END + 0.4)
	kit.rod(post, post + Vector3(0, 2.6, 0), 0.08, 0.06, 5, Color("5b4636"))
	kit.box(post + Vector3(0, 2.75, 0), Vector3(0.36, 0.4, 0.36), MeshKit.glow(Color("ffd27a"), 0.9))
	_show(kit)
	_solid_box(Vector3(0, DECK - 0.1, (PIER_START + PIER_END) * 0.5), Vector3(PIER_HALF * 2, 0.2, PIER_START - PIER_END))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffcf87")
	lamp.omni_range = 16.0
	lamp.light_energy = 2.0
	lamp.position = post + Vector3(0, 2.8, 0)
	add_child(lamp)


func _shop() -> void:
	var y := terrain.height(SHOP.x, SHOP.z) + 0.15
	var kit := MeshKit.new()
	kit.box(Vector3(0, -0.5, 0), Vector3(5.4, 1.2, 4.0), Color("9d7049"))
	kit.box(Vector3(0, 1.4, -1.7), Vector3(4.8, 2.7, 0.2), Color("4fa3a5"))
	for x: float in [-2.3, 2.3]:
		kit.box(Vector3(x, 1.4, -0.3), Vector3(0.2, 2.7, 2.8), Color("458f94"))
	kit.box(Vector3(0, 0.6, 1.0), Vector3(4.8, 1.0, 0.6), Color("c4986a"))
	kit.box(Vector3(0, 1.14, 1.05), Vector3(5.0, 0.1, 0.85), Color("e8d3a8"))
	for i in 8:
		var stripe := Color("f3ead8") if i % 2 == 0 else Color("e2604f")
		kit.box(Vector3(-2.45 + i * 0.7, 2.95, 0.1), Vector3(0.7, 0.14, 4.3), stripe, Basis(Vector3.RIGHT, 0.14))
	# A fish on the roof does the job of a sign.
	kit.blob(Vector3(0, 3.9, 0.2), Vector3(1.0, 0.55, 0.3), Color("ffb43c"), 5, 8)
	kit.fin(Vector3(0.8, 3.9, 0.2), Vector3(1.6, 4.4, 0.2), Vector3(1.6, 3.4, 0.2), Color("ef7f32"))
	kit.box(Vector3(-0.55, 4.05, 0.5), Vector3(0.16, 0.16, 0.06), Color("2a2233"))
	kit.rod(Vector3(0, 3.0, 0.2), Vector3(0, 3.5, 0.2), 0.06, 0.06, 5, Color("5b4636"))
	for i in 3:
		kit.box(Vector3(2.9 + 0.1 * i, 0.25 + i * 0.55, 1.2), Vector3(0.8, 0.5, 0.8), Color("b98a5c").darkened(0.08 * i), Basis(Vector3.UP, 0.3 * i))
	var turn := Basis(Vector3.UP, 0.75)
	var at := Transform3D(turn, Vector3(SHOP.x, y, SHOP.z))
	_show(kit, at, true)
	var keeper := Critter.new()
	keeper.fur = Color("8fb0a0")
	keeper.transform = at * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.1, 0.1))
	add_child(keeper)
	shop_spot = at * Vector3(0, 0, 2.2)


func _spot(low: float, high: float, max_slope: float, reach := 150.0) -> Vector3:
	## A random place on the ground between two heights. Vector3.INF if unlucky.
	for attempt in 60:
		var x := _rng.randf_range(-reach, reach)
		var z := _rng.randf_range(-reach, reach)
		var y := terrain.height(x, z)
		if y < low or y > high or terrain.slope(x, z) > max_slope:
			continue
		if absf(x) < 4.0 and z < -14.0 and z > -66.0:
			continue
		if Vector2(x - SHOP.x, z - SHOP.z).length() < 6.0:
			continue
		return Vector3(x, y, z)
	return Vector3.INF


func _scatter(mesh: Mesh, count: int, low: float, high: float, max_slope: float, size: Vector2, mat: Material, sink := 0.1, reach := 150.0) -> PackedVector3Array:
	var spots := PackedVector3Array()
	var turns: Array[Transform3D] = []
	for i in count:
		var p := _spot(low, high, max_slope, reach)
		if p == Vector3.INF:
			continue
		var s := _rng.randf_range(size.x, size.y)
		turns.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), p - Vector3(0, sink * s, 0)))
		spots.append(p)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = turns.size()
	for i in turns.size():
		mm.set_instance_transform(i, turns[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	add_child(node)
	return spots


func _trees() -> void:
	for kind in 2:
		var kit := MeshKit.new()
		var p := Vector3.ZERO
		var lean := 0.35 + 0.25 * kind
		for i in 6:
			var q := p + Vector3(lean * (0.3 + i * 0.16), 0.85, 0)
			kit.rod(p, q, 0.24 - i * 0.02, 0.22 - i * 0.02, 6, Color("9a7350").lightened(0.06 * (i % 2)))
			p = q
		for i in 8:
			var a := TAU * i / 8.0 + kind * 0.3
			var out := Vector3(cos(a), 0, sin(a))
			var side := out.cross(Vector3.UP) * 0.42
			var mid := p + out * 1.2 + Vector3(0, 0.45, 0)
			var tip := p + out * 2.5 - Vector3(0, 0.55, 0)
			var green := Color("5c9e48").lerp(Color("7bbd55"), _rng.randf())
			kit.fin(p, mid + side, mid - side, green)
			kit.fin(mid + side, tip, mid - side, green.darkened(0.08))
		for i in 3:
			kit.blob(p + Vector3(cos(i * 2.1) * 0.25, -0.2, sin(i * 2.1) * 0.25), Vector3.ONE * 0.18, Color("6e4a30"), 4, 5)
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.3
		cyl.height = 4.0
		for at in _scatter(kit.commit(), 7, 1.4, 6.0, 0.5, Vector2(0.9, 1.25), _paint, 0.1, 34.0):
			_solid(cyl, Transform3D(Basis.IDENTITY, at + Vector3(0.2, 1.8, 0)))
	var grass := MeshKit.new()
	for i in 5:
		var a := i * 1.3
		var b := Vector3(cos(a), 0, sin(a)) * 0.12
		grass.fin(b + Vector3(0.04, 0, 0), b * 2.2 + Vector3(0, 0.45, 0), b - Vector3(0.04, 0, 0), Color("6ba843").lightened(0.05 * i))
	_scatter(grass.commit(), 420, 1.6, 6.0, 0.7, Vector2(0.7, 1.5), _paint, 0.0, 34.0)


func _rocks() -> void:
	for kind in 3:
		var kit := MeshKit.new()
		kit.blob(Vector3.ZERO, Vector3(1.2, 0.8 + kind * 0.35, 1.0), Color("7d7a80").darkened(kind * 0.1), 4, 6, 0.2, _rng)
		var mesh := kit.commit()
		_scatter(mesh, 26, -14.0, 1.2, 0.6, Vector2(0.4, 1.3), _paint)
		var dark := material()
		dark.set_shader_parameter("tint", Color("8288a8"))
		_scatter(mesh, 60, -62.0, -14.0, 3.0, Vector2(0.8, 3.2), dark, 0.25)


func _sea_plants() -> void:
	var kelp := MeshKit.new()
	for strand in 3:
		var base := Vector3(cos(strand * 2.1), 0, sin(strand * 2.1)) * 0.35
		var tall := 7 + strand * 2
		for i in tall:
			var a := base + Vector3(0, i * 0.75, 0)
			var b := base + Vector3(0, (i + 1) * 0.75, 0)
			var w := 0.13 * (1.0 - 0.6 * i / tall)
			kelp.fin(a + Vector3(w, 0, 0), b, a - Vector3(w, 0, 0), Color("4c8a3f"))
			var turn := i * 1.9 + strand
			var leaf := Vector3(cos(turn), 0.35, sin(turn)) * 0.75
			kelp.fin(a, a + leaf + Vector3(0, 0.2, 0), a + leaf * 0.5 - Vector3(0, 0.14, 0), Color("7cb04a") if i % 2 else Color("629c42"))
	_scatter(kelp.commit(), 130, -17.0, -6.0, 0.9, Vector2(0.6, 1.1), material(0.012), 0.0)

	for kind in 3:
		var coral := MeshKit.new()
		var c: Color = [Color("ef7d8e"), Color("f3a552"), Color("b77be0")][kind]
		if kind == 1:
			coral.blob(Vector3(0, 0.25, 0), Vector3(0.8, 0.5, 0.75), c, 4, 8, 0.1, _rng)
		else:
			for i in 7:
				var a := i * 0.9
				var tip := Vector3(cos(a) * 0.6, 0.7 + 0.35 * (i % 3), sin(a) * 0.6)
				coral.rod(Vector3.ZERO, tip * 0.6, 0.13, 0.1, 5, c)
				coral.rod(tip * 0.6, tip + Vector3(0, 0.25, 0), 0.1, 0.05, 5, c.lightened(0.2))
		_scatter(coral.commit(), 75, -20.0, -2.0, 1.6, Vector2(0.6, 1.6), _paint, 0.05)

	# Deep plants make their own light.
	for kind in 2:
		var plant := MeshKit.new()
		var c: Color = [Color("49d6e8"), Color("a86bff")][kind]
		for i in 4:
			var a := i * 1.7 + kind
			var tip := Vector3(cos(a) * 0.5, 1.0 + 0.5 * (i % 3), sin(a) * 0.5)
			plant.rod(Vector3.ZERO, tip, 0.06, 0.03, 4, Color("2c3f63"))
			plant.blob(tip, Vector3.ONE * (0.12 + 0.05 * (i % 2)), MeshKit.glow(c, 0.85), 4, 5)
		var spots := _scatter(plant.commit(), 90, -64.0, -24.0, 3.0, Vector2(0.7, 2.0), material(0.02), 0.05)
		for i in mini(spots.size(), 9):
			var light := OmniLight3D.new()
			light.light_color = c
			light.omni_range = 9.0
			light.light_energy = 1.2
			light.position = spots[i] + Vector3(0, 1.8, 0)
			light.distance_fade_enabled = true
			light.distance_fade_begin = 40.0
			light.distance_fade_length = 12.0
			add_child(light)


static func boat(kit: MeshKit, hull: Color, trim: Color, size := 1.0) -> void:
	## An open hull, bow toward -Z.
	var cuts := [[-3.0, 0.15, 1.5], [-2.0, 0.9, 1.2], [0.0, 1.25, 1.0], [2.0, 1.1, 1.05], [2.8, 0.8, 1.15]]
	var loops: Array = []
	for c: Array in cuts:
		loops.append([
			Vector3(-c[1], c[2], c[0]) * size, Vector3(-c[1] * 0.75, 0.35, c[0] * 0.95) * size, Vector3(0, 0.0, c[0] * 0.85) * size,
			Vector3(c[1] * 0.75, 0.35, c[0] * 0.95) * size, Vector3(c[1], c[2], c[0]) * size])
	for i in loops.size() - 1:
		for s in 4:
			var col := trim if (s == 0 or s == 3) else hull
			for tri: Array in [[loops[i][s], loops[i][s + 1], loops[i + 1][s + 1]], [loops[i][s], loops[i + 1][s + 1], loops[i + 1][s]]]:
				kit.fin(tri[0], tri[1], tri[2], col)
	for s in 3:
		kit.fin(loops[4][0], loops[4][s + 1], loops[4][s + 2], trim)
	for z: float in [-1.0, 0.9]:
		kit.box(Vector3(0, 0.75, z) * size, Vector3(2.1, 0.1, 0.45) * size, trim.lightened(0.15))


func _wreck() -> void:
	var small := MeshKit.new()
	boat(small, Color("d9584a"), Color("f3ead8"))
	var beach := Vector3(13, 0, -27)
	beach.y = terrain.height(beach.x, beach.z) - 0.1
	_show(small, Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.BACK, 0.16), beach), true)

	var big := MeshKit.new()
	boat(big, Color("4a5566"), Color("6f5a52"), 3.0)
	big.box(Vector3(0, 4.6, 3.0), Vector3(3.6, 3.2, 3.2), Color("5d6876"))
	big.box(Vector3(0, 5.2, 1.36), Vector3(2.6, 1.0, 0.1), Color("10151f"))
	big.rod(Vector3(0, 2.0, -3.0), Vector3(1.2, 9.0, -3.6), 0.2, 0.12, 6, Color("6f5a52"))
	var at := Vector3(26, 0, -102)
	at.y = terrain.height(at.x, at.z) - 1.0
	_show(big, Transform3D(Basis(Vector3.UP, 2.2) * Basis(Vector3.BACK, 0.42) * Basis(Vector3.RIGHT, 0.12), at), true)


func _clouds() -> void:
	for i in 11:
		var kit := MeshKit.new()
		var puffs := _rng.randi_range(4, 6)
		for j in puffs:
			var middle := 1.0 - absf(j - (puffs - 1) * 0.5) / puffs
			var r := _rng.randf_range(14, 19) * middle
			kit.blob(Vector3((j - puffs * 0.5) * 15.0, r * 0.45, _rng.randf_range(-5, 5)), Vector3(r * 1.25, r * 0.8, r), MeshKit.glow(Color("fff3e2"), 0.14), 5, 8)
		var a := TAU * i / 11.0 + _rng.randf_range(-0.2, 0.2)
		var mi := _show(kit, Transform3D(Basis(Vector3.UP, -a + PI / 2), Vector3(cos(a) * 420, _rng.randf_range(70, 170), sin(a) * 420)))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
