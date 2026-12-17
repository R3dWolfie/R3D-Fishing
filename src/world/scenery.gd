class_name Scenery
extends Node3D
## Everything that just sits there: pier, shop, trees, rocks, plants, the wreck.

const DECK := 1.3
## On the building grid, so decks and houses can carry straight on from it.
const PIER_START := -28.5
const PIER_END := -61.5
const PIER_HALF := 1.5
const SPAWN := Vector3(0, 2.0, -34)
## x, z and the direction that leads onto the planks.
const LADDERS := [[Vector2(1.85, -56), Vector3.LEFT], [Vector2(-1.85, -42), Vector3.RIGHT]]
const SHOP := Vector3(-9.5, 0, -19)
const LIGHTHOUSE := Vector3(-289, 0, -30)

var terrain: Terrain
var shop_spot := Vector3.ZERO
var light_door := Vector3.ZERO
var beam := Node3D.new()           # the lighthouse light, once it burns again
var _rng := RandomNumberGenerator.new()
var _paint: ShaderMaterial
var plants := ShaderMaterial.new()      # grass and flowers: stays out of houses


func _ready() -> void:
	_rng.seed = 77
	_paint = material()
	plants.shader = preload("res://shaders/plant.gdshader")
	_pier()
	_shop()
	_lighthouse()
	_rocks()
	_sea_plants()
	_wrecks()
	_smokers()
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
		kit.box(Vector3(_rng.randf_range(-0.05, 0.05), DECK - 0.08, z - 0.25), Vector3(PIER_HALF * 2 + _rng.randf_range(0.02, 0.14), 0.14, 0.45), wood[_rng.randi() % 4])
		z -= 0.5
	z = PIER_START - 1.0
	while z >= PIER_END + 0.1:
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


func _spot(zone: Array, low: float, high: float, max_slope: float) -> Vector3:
	## A random place on the ground in a zone, between two heights. INF if unlucky.
	for attempt in 40:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * 1.05
		var x: float = zone[1] + cos(a) * r * zone[3]
		var z: float = zone[2] + sin(a) * r * zone[4]
		var y := terrain.height(x, z)
		if y < low or y > high or terrain.slope(x, z) > max_slope:
			continue
		if absf(x) < 4.0 and z < -14.0 and z > -66.0:
			continue
		if terrain.is_cut(x, z) or terrain.is_cut(x + 2.0, z) or terrain.is_cut(x - 2.0, z) or terrain.is_cut(x, z + 2.0) or terrain.is_cut(x, z - 2.0):
			continue
		if Vector2(x - SHOP.x, z - SHOP.z).length() < 6.0 or Vector2(x - LIGHTHOUSE.x, z - LIGHTHOUSE.z).length() < 8.0:
			continue
		return Vector3(x, y, z)
	return Vector3.INF


func _scatter(mesh: Mesh, zone: String, count: int, low: float, high: float, max_slope: float, size: Vector2, mat: Material, sink := 0.1, clump := 0.0) -> PackedVector3Array:
	var spots := PackedVector3Array()
	var turns: Array[Transform3D] = []
	var rect := SeaMap.zone_rect(zone) if zone else ["", 0, 0, 440, 440]
	for i in count:
		var p := _spot(rect, low, high, max_slope)
		if not spots.is_empty() and _rng.randf() < clump:
			# Grow next to one that's already there.
			var by := spots[_rng.randi() % spots.size()] + Vector3(_rng.randfn(), 0, _rng.randfn()) * 2.6
			by.y = terrain.height(by.x, by.z)
			if by.y > low and by.y < high and absf(by.x) > 4.0 and not terrain.is_cut(by.x, by.z):
				p = by
		if p == Vector3.INF:
			continue
		var s := _rng.randf_range(size.x, size.y)
		turns.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), p - Vector3(0, sink * s, 0)))
		spots.append(p)
	# Split into squares so only what's in view gets drawn.
	var squares := {}
	for t in turns:
		squares.get_or_add(Vector2i(floori(t.origin.x / 70.0), floori(t.origin.z / 70.0)), []).append(t)
	for list: Array in squares.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = mat
		Settings.draw_until(node, 190.0)
		if mat == plants:
			node.add_to_group("meadow")
			mm.visible_instance_count = ceili(mm.instance_count * Settings.now.plants)
		add_child(node)
	return spots


func _rocks() -> void:
	var grass := MeshKit.new()
	for i in 5:
		var a := i * 1.3
		var b := Vector3(cos(a), 0, sin(a)) * 0.12
		grass.fin(b + Vector3(0.04, 0, 0), b * 2.2 + Vector3(0, 0.45, 0), b - Vector3(0.04, 0, 0), Color("6ba843").lightened(0.05 * i))
	var blades := grass.commit()
	_scatter(blades, "Home Island", 900, 1.6, 14.0, 0.8, Vector2(0.6, 1.2), plants, 0.0)
	_scatter(blades, "Lighthouse Isle", 900, 1.6, 17.0, 0.8, Vector2(0.6, 1.3), plants, 0.0)
	for i in Items.FLOWERS.size():
		# Wild ones are only to look at; the big clumps you can pick are in Harvest.
		var bloom := MeshKit.new()
		Plants.flower(bloom, Items.FLOWERS[i], Vector3.ZERO, 1.0, i)
		var one := bloom.commit()
		_scatter(one, "Home Island", 130 if i < 3 else 70, 1.6, 14.0, 0.8, Vector2(0.7, 1.2), plants, 0.0, 0.85)
		_scatter(one, "Lighthouse Isle", 110, 1.6, 17.0, 0.9, Vector2(0.7, 1.3), plants, 0.0, 0.85)
	for kind in 3:
		var kit := MeshKit.new()
		kit.blob(Vector3.ZERO, Vector3(1.2, 0.8 + kind * 0.35, 1.0), Color("7d7a80").darkened(kind * 0.1), 4, 6, 0.2, _rng)
		var mesh := kit.commit()
		var dark := material()
		dark.set_shader_parameter("tint", Color("8288a8"))
		_scatter(mesh, "Home Island", 26, -14.0, -1.5, 1.2, Vector2(0.4, 1.3), _paint)
		_scatter(mesh, "Kelp Shelf", 60, -20.0, -2.0, 1.2, Vector2(0.4, 1.6), _paint)
		_scatter(mesh, "Coral Steps", 60, -40.0, -4.0, 3.0, Vector2(0.5, 1.8), _paint)
		_scatter(mesh, "Lantern Trench", 50, -64.0, -14.0, 3.0, Vector2(0.8, 3.0), dark, 0.25)
		_scatter(mesh, "Ferry Flats", 45, -70.0, -40.0, 2.0, Vector2(0.6, 2.2), dark, 0.25)
		_scatter(mesh, "Smoker Field", 60, -120.0, -60.0, 3.0, Vector2(0.8, 3.5), dark, 0.25)
		_scatter(mesh, "The Well", 50, -200.0, -70.0, 4.0, Vector2(1.0, 4.0), dark, 0.25)
		_scatter(mesh, "", 170, -90.0, -18.0, 2.0, Vector2(0.8, 3.0), dark, 0.25)


func _sea_plants() -> void:
	var kelp := MeshKit.new()
	for strand in 3:
		var base := Vector3(cos(strand * 2.1), 0, sin(strand * 2.1)) * 0.35
		var tall := 7 + strand * 2
		for i in tall:
			var a := base + Vector3(0, i * 0.75, 0)
			var w := 0.13 * (1.0 - 0.6 * i / tall)
			kelp.fin(a + Vector3(w, 0, 0), a + Vector3(0, 0.75, 0), a - Vector3(w, 0, 0), Color("3f7a3c"))
			var turn := i * 1.9 + strand
			var leaf := Vector3(cos(turn), 0.35, sin(turn)) * 0.75
			kelp.fin(a, a + leaf + Vector3(0, 0.2, 0), a + leaf * 0.5 - Vector3(0, 0.14, 0), Color("6a9c42") if i % 2 else Color("55893c"))
	_scatter(kelp.commit(), "Kelp Shelf", 1500, -18.0, -7.5, 0.9, Vector2(0.6, 1.25), material(0.012), 0.0, 0.9)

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
		var mesh := coral.commit()
		_scatter(mesh, "Coral Steps", 1500, -40.0, -4.0, 2.2, Vector2(0.7, 2.6), _paint, 0.05, 0.86)
		_scatter(mesh, "Home Island", 40, -18.0, -2.0, 1.6, Vector2(0.6, 1.5), _paint, 0.05)
		_scatter(mesh, "Kelp Shelf", 50, -14.0, -2.0, 1.2, Vector2(0.5, 1.3), _paint, 0.05)
		_scatter(mesh, "Lighthouse Isle", 50, -22.0, -2.0, 1.8, Vector2(0.6, 1.6), _paint, 0.05)

	# Deep plants make their own light.
	for kind in 2:
		var plant := MeshKit.new()
		var c: Color = [Color("49d6e8"), Color("a86bff")][kind]
		for i in 4:
			var a := i * 1.7 + kind
			var tip := Vector3(cos(a) * 0.5, 1.0 + 0.5 * (i % 3), sin(a) * 0.5)
			plant.rod(Vector3.ZERO, tip, 0.06, 0.03, 4, Color("2c3f63"))
			plant.blob(tip, Vector3.ONE * (0.12 + 0.05 * (i % 2)), MeshKit.glow(c, 0.85), 4, 5)
		var mesh := plant.commit()
		var mat := material(0.02)
		for plan: Array in [["Lantern Trench", 80, 9], ["Ferry Flats", 60, 6], ["Smoker Field", 70, 6], ["The Well", 110, 10], ["", 160, 0]]:
			var spots := _scatter(mesh, plan[0], plan[1], -200.0, -24.0, 4.0, Vector2(0.7, 2.0), mat, 0.05)
			for i in mini(spots.size(), plan[2]):
				_deep_light(spots[i] + Vector3(0, 1.8, 0), c, 9.0, 1.2)


func _deep_light(at: Vector3, color: Color, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	light.position = at
	light.distance_fade_enabled = true
	light.distance_fade_begin = 40.0
	light.distance_fade_length = 12.0
	add_child(light)


func _smokers() -> void:
	var kit := MeshKit.new()
	for i in 4:
		kit.rod(Vector3(0, i * 1.3, 0), Vector3(0.15 * i, (i + 1) * 1.3, 0), 1.1 - i * 0.2, 0.9 - i * 0.2, 7, Color("4a3b40").lightened(0.04 * (i % 2)))
	kit.rod(Vector3(0.45, 5.2, 0), Vector3(0.45, 5.4, 0), 0.34, 0.26, 7, MeshKit.glow(Color("ff7a3c"), 1.0))
	for i in 6:
		# Hot cracks, so you can make out the shape in the dark.
		var a := i * 1.9
		kit.box(Vector3(cos(a) * 0.85 + i * 0.08, 0.6 + i * 0.75, sin(a) * 0.8), Vector3(0.14, 0.6, 0.14), MeshKit.glow(Color("ff5a2c"), 0.8), Basis(Vector3.UP, -a))
	var mesh := kit.commit()
	var tips := _scatter(mesh, "Smoker Field", 130, -120.0, -62.0, 4.0, Vector2(0.7, 2.2), _paint, 0.2, 0.75)
	for i in mini(tips.size(), 26):
		_deep_light(tips[i] + Vector3(0, 8, 0), Color("ff7a3c"), 20.0, 4.0)


func _lighthouse() -> void:
	var y := terrain.height(LIGHTHOUSE.x, LIGHTHOUSE.z) - 0.3
	var at := Transform3D(Basis(Vector3.UP, 1.25), Vector3(LIGHTHOUSE.x, y, LIGHTHOUSE.z))
	var kit := MeshKit.new()
	kit.rod(Vector3(0, -2, 0), Vector3(0, 0.9, 0), 4.4, 4.2, 10, Color("8b8990"))
	for i in 6:
		kit.rod(Vector3(0, 0.9 + i * 3.4, 0), Vector3(0, 4.3 + i * 3.4, 0), 3.2 - i * 0.22, 2.98 - i * 0.22, 10, Color("f3ead8") if i % 2 == 0 else Color("c2493f"))
	kit.rod(Vector3(0, 21.3, 0), Vector3(0, 21.7, 0), 2.9, 2.9, 10, Color("5d6876"))
	for i in 10:
		var a := i * TAU / 10.0
		kit.rod(Vector3(cos(a) * 1.5, 21.7, sin(a) * 1.5), Vector3(cos(a) * 1.5, 24.3, sin(a) * 1.5), 0.07, 0.07, 4, Color("5d6876"))
		kit.rod(Vector3(cos(a) * 2.7, 21.7, sin(a) * 2.7), Vector3(cos(a) * 2.7, 22.7, sin(a) * 2.7), 0.05, 0.05, 4, Color("5d6876"))
	kit.rod(Vector3(0, 24.3, 0), Vector3(0, 26.2, 0), 2.0, 0.1, 10, Color("c2493f"))
	kit.rod(Vector3(0, 21.7, 0), Vector3(0, 22.5, 0), 0.5, 0.4, 8, Color("8d98a8"))
	kit.box(Vector3(0, 2.1, 3.02), Vector3(1.4, 2.4, 0.3), Color("4fa3a5"))
	kit.box(Vector3(0, 3.4, 3.05), Vector3(1.8, 0.2, 0.5), Color("5b4636"))
	for i in 3:
		kit.box(Vector3(0, 0.75 - i * 0.3, 4.1 + i * 0.4), Vector3(2.0, 0.3, 0.5), Color("a09c98"))
	_show(kit, at, true)
	light_door = at * Vector3(0, 0.9, 4.2)
	var glow := MeshKit.new()
	glow.blob(Vector3(0, 23.1, 0), Vector3(1.1, 1.0, 1.1), Color(1.0, 0.95, 0.75, 0.9), 5, 8)
	for s: float in [-1.0, 1.0]:
		for i in 9:
			# Fades out along its length instead of ending in a hard edge.
			var z0 := i * 26.0
			glow.rod(Vector3(0, 23.1, s * z0), Vector3(0, 23.1, s * (z0 + 26.0)), 0.5 + i * 0.75, 1.25 + i * 0.75, 10, Color(1.0, 0.93, 0.75, 0.3 * pow(1.0 - i / 9.0, 1.6)), false)
	var shine := MeshInstance3D.new()
	shine.mesh = glow.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.disable_fog = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shine.material_override = mat
	shine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.add_child(shine)
	var lamp := OmniLight3D.new()
	lamp.position.y = 23.0
	lamp.omni_range = 60.0
	lamp.light_energy = 4.0
	lamp.light_color = Color("fff0c8")
	beam.add_child(lamp)
	beam.transform = at
	beam.visible = false
	add_child(beam)


func _process(delta: float) -> void:
	if beam.visible:
		beam.rotate_y(delta * 0.5)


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


func _wrecks() -> void:
	var small := MeshKit.new()
	boat(small, Color("d9584a"), Color("f3ead8"))
	var beach := Vector3(15, 0, -29)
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

	# The ferry that was looking for the light.
	var ferry := MeshKit.new()
	boat(ferry, Color("566277"), Color("c9c2b4"), 8.0)
	ferry.box(Vector3(0, 11.0, 12.0), Vector3(13.0, 5.0, 14.0), Color("b9b2a6"))
	ferry.box(Vector3(0, 15.2, 13.0), Vector3(9.0, 3.6, 8.0), Color("c9c2b4"))
	ferry.box(Vector3(0, 15.6, 8.9), Vector3(7.6, 1.4, 0.3), Color("10151f"))
	ferry.rod(Vector3(0, 16.0, 17.0), Vector3(0, 22.0, 18.0), 1.5, 1.3, 8, Color("c2493f"))
	for i in 5:
		for s: float in [-6.6, 6.6]:
			ferry.box(Vector3(s, 11.2, 7.0 + i * 2.4), Vector3(0.2, 1.3, 1.4), Color("10151f"))
	var spot: Vector2 = SeaMap.LENS[1].at
	_show(ferry, Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, 0.22), Vector3(spot.x, terrain.height(spot.x, spot.y) - 1.5, spot.y)), true)


func _clouds() -> void:
	for i in 11:
		var kit := MeshKit.new()
		var puffs := _rng.randi_range(4, 6)
		for j in puffs:
			var middle := 1.0 - absf(j - (puffs - 1) * 0.5) / puffs
			var r := _rng.randf_range(20, 28) * middle
			kit.blob(Vector3((j - puffs * 0.5) * 22.0, r * 0.45, _rng.randf_range(-5, 5)), Vector3(r * 1.25, r * 0.8, r), MeshKit.glow(Color("fff3e2"), 0.14), 5, 8)
		var a := TAU * i / 11.0 + _rng.randf_range(-0.2, 0.2)
		var mi := _show(kit, Transform3D(Basis(Vector3.UP, -a + PI / 2), Vector3(cos(a) * 620, _rng.randf_range(90, 230), sin(a) * 620)))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
