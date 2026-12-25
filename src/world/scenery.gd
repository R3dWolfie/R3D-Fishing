class_name Scenery
extends Node3D
## Pier, shop, plants and other scenery.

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

enum Motion { STILL, PALM, PINE, STEM, CLOTH, CLOUD, HANG, ROPE, LETTERS, ROTOR }

static var _wind_materials := {}

var terrain: Terrain
var wind: Wind
var shop_spot := Vector3.ZERO
var shopkeeper: Critter
var light_door := Vector3.ZERO
var beam := Node3D.new()           # the lighthouse light, once it burns again
var _rng := RandomNumberGenerator.new()
var _paint: ShaderMaterial
var _moored: MeshInstance3D
var _mooring: MeshInstance3D
var _boat_at := BOAT_AT
var _boat_turn := BOAT_TURN
var _boat_tie := MOORING
var _afloat := SeaFloat.new()
var _tug := Vector2.ZERO             # how far the water has drawn the moored boat along
var _tug_v := Vector2.ZERO
var _pier_light: OmniLight3D
var _drift := Node3D.new()
const MOORING := Vector3(-1.4, 1.38, -55.2)
const BOAT_AT := Vector3(-4.0, -0.49, -53.9)
const ROWBOAT := Vector3(15, 0, -29)          # on the home beach. Everybody wants to row it
const BOAT_TURN := -0.56
const BOAT_BOW := Vector3(0, 1.62, -3.0)
const PIER_HINGE := Vector3(0.65, 3.97, -61.1)
var chimneys: Array[Transform3D] = []  # the smokers, for what lives round them
var deep_rocks: Array[Transform3D] = []
var _last_turns: Array[Transform3D] = []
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
	_shore_motion()
	_moored_boat()


static func material(sway := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/lowpoly.gdshader")
	m.set_shader_parameter("sway", sway)
	return m


static func moving(mode: Motion, anchor := 0.0) -> ShaderMaterial:
	var key := Vector2(mode, anchor)
	if not _wind_materials.has(key):
		var m := material()
		m.set_shader_parameter("deform", mode)
		m.set_shader_parameter("wind_anchor", anchor)
		_wind_materials[key] = m
	return _wind_materials[key]


static func tree_material(kind: String) -> ShaderMaterial:
	return moving(Motion.PALM if kind == "palm" else Motion.PINE)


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
	DeckSkin._face(kit, DeckSkin.Face.WOOD)
	var wood := [Color("b98a5c"), Color("a87a50"), Color("c4986a"), Color("9d7049")]
	var z := PIER_START
	while z > PIER_END:
		kit.box(Vector3(_rng.randf_range(-0.05, 0.05), DECK - 0.08, z - 0.25), Vector3(PIER_HALF * 2 + _rng.randf_range(0.02, 0.14), 0.14, 0.45), wood[_rng.randi() % 4])
		z -= 0.5
	z = PIER_START - 1.0
	DeckSkin._face(kit, DeckSkin.Face.POST)              # green at the waterline, like the legs of a deck
	while z >= PIER_END + 0.1:
		for x: float in [-PIER_HALF + 0.1, PIER_HALF - 0.1]:
			var ground := terrain.height(x, z)
			kit.rod(Vector3(x, maxf(ground - 0.5, -18.0), z), Vector3(x, DECK + 0.45, z), 0.17, 0.14, 6, Color("7a5638"))
		z -= 6.0
	DeckSkin._face(kit, DeckSkin.Face.WOOD)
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
	kit.rod(MOORING - Vector3.UP * 0.1, MOORING + Vector3.UP * 0.1, 0.07, 0.055, 6, Color("70543b"))
	kit.rod(MOORING + Vector3(0, 0.06, -0.14), MOORING + Vector3(0, 0.06, 0.14), 0.04, 0.04, 5, Color("70543b"))
	# Lamp at the far end, so there is something to swim home to.
	var post := Vector3(PIER_HALF - 0.1, DECK, PIER_END + 0.4)
	kit.rod(post, post + Vector3(0, 2.6, 0), 0.08, 0.06, 5, Color("5b4636"))
	kit.rod(post + Vector3(0, 2.6, 0), PIER_HINGE, 0.055, 0.045, 5, Color("5b4636"))
	var pier := _show(kit)
	pier.material_override = DeckSkin.material()         # so it gets wet and snowed on with the decks beside it
	pier.set_instance_shader_parameter("deck_rim", Vector4(0, 0, 2, 0))
	_solid_box(Vector3(0, DECK - 0.1, (PIER_START + PIER_END) * 0.5), Vector3(PIER_HALF * 2, 0.2, PIER_START - PIER_END))
	var lantern := MeshKit.new()
	lantern.rod(Vector3.ZERO, Vector3(0, -0.46, 0), 0.023, 0.023, 6, Color("5b4636"))
	lantern.box(Vector3(0, -0.66, 0), Vector3(0.32, 0.4, 0.32), MeshKit.glow(Color("ffd27a"), 0.9))
	for y: float in [-0.44, -0.88]:
		lantern.box(Vector3(0, y, 0), Vector3(0.38, 0.08, 0.38), Color("5b4636"))
	for x: float in [-0.17, 0.17]:
		for side: float in [-0.17, 0.17]:
			lantern.rod(Vector3(x, -0.44, side), Vector3(x, -0.88, side), 0.02, 0.02, 4, Color("725740"))
	_show(lantern, Transform3D(Basis.IDENTITY, PIER_HINGE)).material_override = moving(Motion.HANG)
	_pier_light = OmniLight3D.new()
	_pier_light.light_color = Color("ffcf87")
	_pier_light.omni_range = 16.0
	_pier_light.light_energy = 2.0
	_pier_light.position = PIER_HINGE + Vector3.DOWN * 0.66
	add_child(_pier_light)


func _shop() -> void:
	var y := terrain.height(SHOP.x, SHOP.z) + 0.15
	var kit := MeshKit.new()
	_shop_hut(kit)
	var turn := Basis(Vector3.UP, 0.75)
	var at := Transform3D(turn, Vector3(SHOP.x, y, SHOP.z))
	_show(kit, at, true)
	shopkeeper = Critter.new()
	# On a box behind the counter, to see who's there.
	shopkeeper.transform = at * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.62, 0.12))
	var look := Wardrobe.plain()
	look.fur = 14
	shopkeeper.look = look
	add_child(shopkeeper)
	shop_spot = at * Vector3(0, 0, 2.2)


## A round little stall: posts, a planked counter, jars on a shelf and a scalloped awning.
func _shop_hut(k: MeshKit) -> void:
	var teal := Color("4fa3a5")
	var oak := Color("c4986a")
	var pale := Color("e8d3a8")
	var dark := Color("8a6244")
	var up := Basis(Vector3.RIGHT, PI / 2)
	RoundLooks._board(k, Vector3(0, -0.5, 0), Vector3(5.5, 1.2, 4.1), 0.45, 0.1, Color("9d7049"))
	# The roof leans, so everything that holds it up ends just under it.
	var under := func(z: float) -> float: return 2.92 + (0.1 - z) * 0.141
	for i in 7:
		var high: float = under.call(-1.66) - 0.06
		RoundLooks._board(k, Vector3(-1.98 + i * 0.66, 0.06 + high * 0.5, -1.66), Vector3(0.65, 0.16, high), 0.1, 0.04, teal.lightened(0.05 * (i % 2)), up)
	for s: float in [-1.0, 1.0]:
		var side := Basis(Vector3.UP, PI / 2) * up
		for i in 4:
			var high: float = under.call(-0.98 + i * 0.66) - 0.06
			RoundLooks._board(k, Vector3(2.26 * s, 0.06 + high * 0.5, -1.28 + i * 0.66), Vector3(0.65, 0.15, high), 0.1, 0.04, Color("458f94").lightened(0.05 * (i % 2)), side)
		for z: float in [-1.72, 1.22]:
			k.rod(Vector3(2.34 * s, 0.05, z), Vector3(2.34 * s, under.call(z) + 0.02, z), 0.15, 0.12, 9, dark)
			k.blob(Vector3(2.34 * s, 0.14, z), Vector3(0.21, 0.12, 0.21), dark.darkened(0.1), 4, 9)
	# The counter: a rounded front of planks under a thick top.
	RoundLooks._board(k, Vector3(0, 0.6, 1.0), Vector3(4.36, 0.98, 0.56), 0.2, 0.06, dark)
	for i in 6:
		RoundLooks._board(k, Vector3(-1.75 + i * 0.7, 0.6, 1.3), Vector3(0.64, 0.1, 0.86), 0.12, 0.04, oak.lightened(0.07 * (i % 2)), up)
	RoundLooks._board(k, Vector3(0, 1.15, 1.06), Vector3(5.05, 0.13, 0.98), 0.3, 0.06, pale)
	RoundLooks._board(k, Vector3(0, 0.35, 0.1), Vector3(1.5, 0.54, 0.9), 0.1, 0.04, oak.darkened(0.12))
	# Jars and rolls on the shelf behind.
	RoundLooks._board(k, Vector3(0, 1.95, -1.42), Vector3(3.9, 0.08, 0.36), 0.12, 0.035, oak)
	for i in 8:
		var c: Color = [Color("e9a13b"), Color("7fb069"), Color("d9596a"), Color("8ec7d8")][i % 4]
		var x := -1.7 + i * 0.485
		k.rod(Vector3(x, 1.99, -1.42), Vector3(x, 2.25 + 0.06 * (i % 3), -1.42), 0.13, 0.12, 9, c)
		k.blob(Vector3(x, 2.27 + 0.06 * (i % 3), -1.42), Vector3(0.12, 0.06, 0.12), pale if i % 2 else oak.darkened(0.15), 4, 9)
	# The awning: soft stripes, each with a round end that hangs over the front.
	var lean := Basis(Vector3.RIGHT, 0.14)
	for i in 8:
		var stripe := Color("f3ead8") if i % 2 == 0 else Color("e2604f")
		var x := -2.45 + i * 0.7
		RoundLooks._board(k, Vector3(x, 2.98, 0.1), Vector3(0.72, 0.15, 4.3), 0.07, 0.06, stripe, lean)
		k.blob(Vector3(x, 2.60, 2.22), Vector3(0.345, 0.25, 0.07), stripe, 5, 10)
	# A fish on the roof does the job of a sign.
	var gold := Color("ffb43c")
	k.rod(Vector3(0, 2.95, 0.2), Vector3(0, 3.6, 0.2), 0.08, 0.07, 8, Color("5b4636"))
	k.blob(Vector3(0, 3.95, 0.2), Vector3(1.0, 0.6, 0.36), gold, 8, 14, 0.0, null, Color("ffe2a0"))
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(1.16, 3.95 + 0.27 * s, 0.2), Vector3(0.38, 0.24, 0.12), Color("ef7f32"), 5, 10)
	k.blob(Vector3(0.1, 4.55, 0.2), Vector3(0.36, 0.18, 0.1), Color("ef7f32"), 5, 10)
	for z: float in [-1.0, 1.0]:
		k.blob(Vector3(-0.5, 4.08, 0.2 + 0.27 * z), Vector3(0.17, 0.18, 0.09), Color("fffaf0"), 6, 10)
		k.blob(Vector3(-0.53, 4.08, 0.2 + 0.345 * z), Vector3(0.09, 0.10, 0.04), Color("2a2233"), 5, 8)
		k.blob(Vector3(-0.68, 3.80, 0.2 + 0.245 * z), Vector3(0.11, 0.07, 0.05), Color("f58a7a"), 4, 8)
		k.blob(Vector3(0.18, 3.86, 0.2 + 0.33 * z), Vector3(0.22, 0.13, 0.05), Color("ef7f32"), 4, 8)
	# Lamps under the awning, crates and a barrel at the corner.
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(1.75 * s, 2.62, 1.75), Vector3(1.75 * s, 2.34, 1.75), 0.02, 0.02, 5, dark)
		k.blob(Vector3(1.75 * s, 2.22, 1.75), Vector3(0.15, 0.17, 0.15), MeshKit.glow(Color("ffe3a0"), 0.75), 6, 10)
	for i in 2:
		var c := Color("b98a5c").darkened(0.07 * i)
		var spin := Basis(Vector3.UP, 0.18 + 0.32 * i)
		RoundLooks._board(k, Vector3(3.1, 0.34 + i * 0.6, 0.95), Vector3(0.84, 0.57, 0.84) * (1.0 - 0.1 * i), 0.07, 0.03, c, spin)
		for h: float in [-0.23, 0.23]:
			RoundLooks._board(k, Vector3(3.1, 0.34 + (i + h) * 0.6, 0.95), Vector3(0.89, 0.11, 0.89) * (1.0 - 0.1 * i), 0.08, 0.03, c.darkened(0.2), spin)
	k.rod(Vector3(3.15, 0.05, -0.15), Vector3(3.15, 0.42, -0.15), 0.31, 0.38, 12, oak)
	k.rod(Vector3(3.15, 0.42, -0.15), Vector3(3.15, 0.82, -0.15), 0.38, 0.31, 12, oak.lightened(0.04))
	for h: float in [0.16, 0.42, 0.70]:
		k.rod(Vector3(3.15, h - 0.03, -0.15), Vector3(3.15, h + 0.03, -0.15), 0.40 - absf(h - 0.42) * 0.17, 0.40 - absf(h - 0.42) * 0.17, 12, Color("6d7f86"))
	for i in 5:
		var a := i * TAU / 5.0
		k.blob(Vector3(3.15 + cos(a) * 0.14, 0.88, -0.15 + sin(a) * 0.14), Vector3(0.13, 0.12, 0.13), Color("e9573f") if i % 2 else Color("f2b84b"), 5, 8)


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


var sea_fields: Array = []
var bushes: Array = []             # [drawing, where each belongs], see Bushes
var meadow: Array = []             # the same for the grass and the small flowers
var _last_drawn: Array = []


func _scatter(mesh: Mesh, zone: String, count: int, low: float, high: float, max_slope: float, size: Vector2, mat: Material, sink := 0.1, clump := 0.0, rough: Mesh = null, near := 0.0) -> PackedVector3Array:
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
	_last_turns = turns
	# Split into squares so only what's in view gets drawn, and `rough` in its place from `near` on.
	var squares := {}
	var side := 35.0 if rough else 70.0
	for t in turns:
		if low < -3.0 and NightPlaces.close(t.origin, t.basis.x.length()):
			continue                             # the free sand of a night place, only in the picture
		squares.get_or_add(Vector2i(floori(t.origin.x / side), floori(t.origin.z / side)), []).append(t)
	_last_drawn = []
	for list: Array in squares.values():
		var drawn := [_square(mesh, list, mat, 0.0, near if rough else 190.0)]
		_last_drawn.append([drawn[0], list])
		if rough:
			drawn.append(_square(rough, list, mat, near, 190.0))
		if low < -3.0 and not Net.dedicated:
			var box := mesh.get_aabb()
			for mm: MultiMesh in drawn:
				sea_fields.append([mm, list, maxf(box.size.x, box.size.z) * 0.4, box.end.y])       # rooms under water keep it out
	return spots


func _square(mesh: Mesh, list: Array, mat: Material, from: float, until: float) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	Settings.draw_until(node, until, from)
	if mat == plants:
		node.extra_cull_margin = 0.85
		node.add_to_group("meadow")
		mm.visible_instance_count = ceili(mm.instance_count * Settings.now.plants)
	add_child(node)
	return mm


func _rocks() -> void:
	var grass := MeshKit.new()
	for i in 5:
		var a := i * 1.3
		var b := Vector3(cos(a), 0, sin(a)) * 0.12
		grass.fin(b + Vector3(0.04, 0, 0), b * 2.2 + Vector3(0, 0.45, 0), b - Vector3(0.04, 0, 0), Color("6ba843").lightened(0.05 * i))
	var blades := grass.commit()
	_scatter(blades, "Home Island", 900, 1.6, 14.0, 0.8, Vector2(0.6, 1.2), plants, 0.0)
	meadow.append_array(_last_drawn)
	_scatter(blades, "Lighthouse Isle", 900, 1.6, 17.0, 0.8, Vector2(0.6, 1.3), plants, 0.0)
	meadow.append_array(_last_drawn)
	for i in Items.FLOWERS.size():
		# Wild ones are only to look at; the big clumps you can pick are in Harvest.
		var bloom := MeshKit.new()
		Plants.flower(bloom, Items.FLOWERS[i], Vector3.ZERO, 1.0, i)
		var one := bloom.commit()
		_scatter(one, "Home Island", 130 if i < 3 else 70, 1.6, 14.0, 0.8, Vector2(0.7, 1.2), plants, 0.0, 0.85)
		meadow.append_array(_last_drawn)
		_scatter(one, "Lighthouse Isle", 110, 1.6, 17.0, 0.9, Vector2(0.7, 1.3), plants, 0.0, 0.85)
		meadow.append_array(_last_drawn)
	for kind in 3:
		var kit := MeshKit.new()
		kit.blob(Vector3.ZERO, Vector3(1.2, 0.8 + kind * 0.35, 1.0), Color("7d7a80").darkened(kind * 0.1), 4, 6, 0.2, _rng)
		# That one only keeps the dice where they were: every spot after it depends on them.
		var mesh := ReefModels.stone(kind)
		_scatter(mesh, "Home Island", 26, -14.0, -1.5, 1.2, Vector2(0.4, 1.3), Reef.stone_look())
		_scatter(mesh, "Kelp Shelf", 60, -20.0, -2.0, 1.2, Vector2(0.4, 1.6), Reef.stone_look())
		_scatter(mesh, "Coral Steps", 60, -40.0, -4.0, 3.0, Vector2(0.5, 1.8), Reef.stone_look())
		_scatter(mesh, "Lantern Trench", 50, -64.0, -14.0, 3.0, Vector2(0.8, 3.0), Reef.stone_look(), 0.25)
		_scatter(mesh, "Ferry Flats", 45, -70.0, -40.0, 2.0, Vector2(0.6, 2.2), Reef.stone_look(), 0.25)
		_scatter(mesh, "Smoker Field", 60, -120.0, -60.0, 3.0, Vector2(0.8, 3.5), Reef.stone_look(), 0.25)
		deep_rocks.append_array(_last_turns)
		_scatter(mesh, "The Well", 50, -200.0, -70.0, 4.0, Vector2(1.0, 4.0), Reef.stone_look(), 0.25)
		deep_rocks.append_array(_last_turns)
		_scatter(mesh, "", 170, -90.0, -18.0, 2.0, Vector2(0.8, 3.0), Reef.stone_look(), 0.25)


func _sea_plants() -> void:
	_scatter(KelpLooks.wild(), "Kelp Shelf", 1500, -18.0, -7.5, 0.9, Vector2(0.6, 1.25), KelpLooks.material(), 0.0, 0.9, KelpLooks.wild(true), KelpLooks.NEAR)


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
	# Keep the chimney and cloud locations from before the reef.
	_rng.state = -1557550173763482545
	var first := get_child_count()
	var tips := _scatter(DeepLooks.chimney(), "Smoker Field", 130, -120.0, -62.0, 4.0, Vector2(0.7, 2.2), DeepLooks.material(DeepLooks.Mode.STILL), 0.2, 0.75)
	chimneys = _last_turns
	for node: Node in get_children().slice(first):
		Settings.draw_until(node as GeometryInstance3D, 115.0)      # the haze hides them long before that
	for i in mini(tips.size(), 26):
		_deep_light(tips[i] + Vector3(0, 8, 0), Color("ffa36b"), 18.0, 1.7)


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
	# Light in the air is worked out dot by dot (shaders/light_beam.gdshader); this box only says where.
	var box := BoxMesh.new()
	box.size = Vector3(26, 26, 520)
	var flat := QuadMesh.new()
	flat.size = Vector2(2, 2)
	for part: Array in [[box, preload("res://shaders/light_beam.gdshader"), 300.0], [flat, preload("res://shaders/light_flare.gdshader"), 260.0]]:
		var shine := MeshInstance3D.new()
		shine.mesh = part[0]
		var mat := ShaderMaterial.new()
		mat.shader = part[1]
		mat.render_priority = 12
		shine.material_override = mat
		shine.position.y = 23.1
		shine.extra_cull_margin = part[2]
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
	if wind != null and not Net.dedicated:
		_move_mooring(minf(delta, 0.05))
		_drift.visible = Settings.now.plants > 0.3


## The first boat that comes to stay, see src/bay/. Without the oars laid across it while it's rowed.
static func moored_hull(oars := true) -> ArrayMesh:
	var hull := MeshKit.new()
	boat(hull, Color("438a87"), Color("f6e0bc"), 0.83, oars)
	return hull.commit()


## `turn` is which way its bow points, and the rope goes from there to `tie`.
func set_moored(here: bool, at := BOAT_AT, turn := BOAT_TURN, tie := MOORING) -> void:
	_moored.visible = here
	_mooring.visible = here
	_boat_at = at
	_boat_turn = turn
	_boat_tie = tie


func _moored_boat() -> void:
	_moored = MeshInstance3D.new()
	_moored.mesh = moored_hull()
	_moored.material_override = _paint
	_moored.position = BOAT_AT
	add_child(_moored)
	keep_dry(_moored, boat_rim(0.83))
	var line := MeshKit.new()
	for i in 8:
		line.rod(Vector3.FORWARD * i / 8.0, Vector3.FORWARD * (i + 1) / 8.0, 0.026, 0.026, 5, Color("c7a579"), false)
	_mooring = _show(line)
	_mooring.extra_cull_margin = 0.5
	_mooring.material_override = moving(Motion.ROPE)


func _move_mooring(delta: float) -> void:
	var push := Wind.sample(_boat_at, wind.air)
	var turn := Basis(Vector3.UP, _boat_turn + push.x * 0.07 + _tug.x * 0.10)
	_afloat.step(_boat_at, turn, 1.9, 0.9, 3.4, 0.30, delta)
	var swell := Ocean.height(_boat_at.x, _boat_at.z) + _afloat.rise(_boat_at)
	_moored.basis = turn * Basis.from_euler(Vector3(_afloat.lean.x * 0.95, 0, _afloat.lean.y * 1.1 + push.y * 0.045))
	# The water takes it along as far as the rope lets it, and the rope brings it back.
	var pull := -Ocean.slope(_boat_at.x, _boat_at.z, 1.4) * 9.0
	_tug_v += ((pull - _tug) * 2.6 - _tug_v * 1.3) * delta
	_tug = (_tug + _tug_v * delta).limit_length(0.85)
	_moored.position = _boat_at + Vector3(push.x * 0.23 + _tug.x, swell * 0.95, push.y * 0.23 + _tug.y)
	var bow := _moored.transform * (BOAT_BOW * 0.83)
	var reach := bow - _boat_tie
	_mooring.transform = Transform3D(Basis.looking_at(reach).scaled_local(Vector3(1, 1, reach.length())), _boat_tie)
	_mooring.set_instance_shader_parameter("rope_slack", clampf(0.53 - reach.length() * 0.12, 0.08, 0.42))
	var lamp_push := Wind.sample(PIER_HINGE, wind.air)
	var sideways := Vector2(-wind.air.y, wind.air.x)
	var phase := wind.now * 2.05 - Vector2(0.109, -0.075).dot(Vector2(PIER_HINGE.x, PIER_HINGE.z))
	var tilt := (lamp_push * (0.72 + 0.32 * sin(phase)) + sideways * lamp_push.length() * 0.42 * sin(phase * 0.82 + 0.8)) * 0.26
	_pier_light.position = PIER_HINGE + Vector3(tilt.x * 0.66, -0.66, tilt.y * 0.66)


## Along a planked boat: z, half width, height of the edge, height of the keel.
const BOAT_CUTS := [[-3.0, 0.04, 1.62, 0.62], [-2.7, 0.36, 1.48, 0.3], [-2.2, 0.72, 1.32, 0.1], [-1.4, 1.04, 1.14, 0.02], [-0.3, 1.22, 1.03, 0.0], [0.9, 1.24, 1.0, 0.0], [2.0, 1.12, 1.06, 0.04], [2.8, 0.92, 1.18, 0.12]]

static var _lid: ShaderMaterial


## Keeps the sea out of an open boat. `rim` runs along the boat: half width, height and z
## of the edge at each step.
static func keep_dry(hull: Node3D, rim: Array[Vector3]) -> void:
	if _lid == null:
		_lid = ShaderMaterial.new()
		_lid.shader = preload("res://shaders/dry_lid.gdshader")
		_lid.render_priority = -1      # before the sea
	var verts := PackedVector3Array()
	for i in rim.size() - 1:
		var a := rim[i]
		var b := rim[i + 1]
		var left := a * Vector3(-1, 1, 1)
		var next := b * Vector3(-1, 1, 1)
		verts.append_array([left, a, b, left, b, next])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _lid
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.add_child(mi)


static func boat_rim(size := 1.0) -> Array[Vector3]:
	var rim: Array[Vector3] = []
	for c: Array in BOAT_CUTS:
		rim.append(Vector3(maxf(0.0, c[1] - 0.04), c[2], c[0]) * size)
	return rim


## A planked hull, bow toward -Z, about 6 m long at size 1. A small one is a rowing
## boat with everything in it; big ones are only the hull, for wrecks.
static func boat(kit: MeshKit, hull: Color, trim: Color, size := 1.0, oars := true) -> void:
	var wood := Color("b98a58")
	var small := size < 2.0
	var cuts := BOAT_CUTS
	# Down the side, from the edge to the keel: how wide and how high.
	var ribs := [Vector2(1.0, 1.0), Vector2(0.97, 0.7), Vector2(0.86, 0.42), Vector2(0.58, 0.16), Vector2(0.0, 0.0)]
	var point := func(i: int, j: int, side: float, shrink: float) -> Vector3:
		var c: Array = cuts[i]
		var wide := maxf(0.0, c[1] - shrink)
		return Vector3(side * wide * ribs[j].x, lerpf(c[3] + shrink * 0.7, c[2], ribs[j].y), c[0] + (shrink if i == 0 else (-shrink if i == cuts.size() - 1 else 0.0))) * size
	var thick := 0.08
	var lap := Vector3(0.035, 0, 0) * size
	for side: float in [-1.0, 1.0]:
		for i in cuts.size() - 1:
			var middle := Vector3(0, 0.8, (cuts[i][0] + cuts[i + 1][0]) * 0.5) * size
			for j in 4:
				var a: Vector3 = point.call(i, j, side, 0.0)
				var b: Vector3 = point.call(i + 1, j, side, 0.0)
				# Every plank sticks out a little over the one below it.
				var c: Vector3 = point.call(i + 1, j + 1, side, 0.0) + (lap * side if j < 3 else Vector3.ZERO)
				var d: Vector3 = point.call(i, j + 1, side, 0.0) + (lap * side if j < 3 and i > 0 else Vector3.ZERO)
				var paint := trim if j == 0 else hull.darkened(0.07 * (j % 2))
				kit.quad_out(a, b, c, d, paint, middle)
				if j < 3:
					kit.quad_out(d, c, point.call(i + 1, j + 1, side, 0.0), point.call(i, j + 1, side, 0.0), paint.darkened(0.25), middle + Vector3(0, 3, 0) * size)
				# The inside, seen from the middle.
				var e: Vector3 = point.call(i, j, side, thick)
				var f: Vector3 = point.call(i + 1, j, side, thick)
				var g: Vector3 = point.call(i + 1, j + 1, side, thick)
				var h: Vector3 = point.call(i, j + 1, side, thick)
				var beyond := (e + g) * 0.5 + ((e + g) * 0.5 - middle) * 4.0
				kit.quad_out(e, f, g, h, (wood if small else hull.darkened(0.3)).darkened(0.06 * (j % 2)), beyond)
			# The rail on top.
			var up := Vector3(0, 0.035, 0) * size
			var out := Vector3(side * 0.06, 0, 0) * size
			var p: Vector3 = point.call(i, 0, side, 0.0)
			var q: Vector3 = point.call(i + 1, 0, side, 0.0)
			var pi_: Vector3 = point.call(i, 0, side, thick)
			var qi: Vector3 = point.call(i + 1, 0, side, thick)
			var rail := wood.lightened(0.12) if small else trim.darkened(0.15)
			kit.quad_out(p + out + up, q + out + up, qi + up, pi_ + up, rail, middle - Vector3(0, 9, 0) * size)
			kit.quad_out(p + out + up, q + out + up, q + out - up, p + out - up, rail.darkened(0.12), middle)
			kit.quad_out(pi_ + up, qi + up, qi - up, pi_ - up, rail.darkened(0.12), p + out * 20.0)
	# The flat stern, inside and out.
	var last := cuts.size() - 1
	for back: Array in [[0.0, trim, Vector3(0, 0.6, 0)], [thick, wood if small else hull.darkened(0.3), Vector3(0, 0.6, 9)]]:
		for j in 4:
			kit.quad_out(point.call(last, j, -1.0, back[0]), point.call(last, j, 1.0, back[0]), point.call(last, j + 1, 1.0, back[0]), point.call(last, j + 1, -1.0, back[0]), back[1], back[2] * size)
	kit.box(Vector3(0, 1.2, 2.77) * size, Vector3(1.96, 0.07, 0.16) * size, wood.lightened(0.12) if small else trim.darkened(0.15))
	# Stem and keel.
	var post := wood.darkened(0.12) if small else hull.darkened(0.2)
	kit.rod(Vector3(0, 0.1, -2.35) * size, Vector3(0, 0.62, -3.02) * size, 0.07 * size, 0.07 * size, 5, post)
	kit.rod(Vector3(0, 0.6, -3.0) * size, Vector3(0, 1.8, -3.08) * size, 0.07 * size, 0.06 * size, 5, post)
	kit.box(Vector3(0, -0.02, 0.2) * size, Vector3(0.1, 0.12, 5.1) * size, post)
	if not small:
		return
	# Floorboards, benches, and the oars laid across them.
	for x in 5:
		var off := (x - 2) * 0.26
		kit.box(Vector3(off, 0.3, 0.35 + absf(off) * 0.3), Vector3(0.24, 0.05, 4.0 - absf(off) * 1.9), wood.darkened(0.1 + 0.05 * (x % 2)))
	for seat: Array in [[-1.3, 1.78], [0.35, 2.18], [1.9, 1.92]]:        # they end inside the hull
		kit.box(Vector3(0, 0.74, seat[0]), Vector3(seat[1], 0.07, 0.42), wood.lightened(0.1))
		for s: float in [-1.0, 1.0]:
			kit.box(Vector3(s * seat[1] * 0.3, 0.52, seat[0]), Vector3(0.07, 0.4, 0.3), wood.darkened(0.05))
	for s: float in [-1.0, 1.0]:
		if oars:
			kit.rod(Vector3(s * 0.34, 0.83, -1.75), Vector3(s * 0.62, 0.83, 1.5), 0.035, 0.035, 5, wood.lightened(0.25))
			kit.box(Vector3(s * 0.665, 0.83, 2.0), Vector3(0.2, 0.03, 0.95), trim, Basis(Vector3.UP, s * 0.085))
		kit.rod(Vector3(s * 1.22, 1.05, -0.1), Vector3(s * 1.22, 1.2, -0.1), 0.03, 0.03, 5, Color("5d6876"))
	# A coil of rope in the bow.
	for i in 9:
		var t := TAU * i / 9.0
		var n := TAU * (i + 1) / 9.0
		kit.rod(Vector3(cos(t) * 0.2, 0.4, -1.95 + sin(t) * 0.2), Vector3(cos(n) * 0.2, 0.4, -1.95 + sin(n) * 0.2), 0.045, 0.045, 5, Color("d9c492"))


## Pulled up on the sand: it leans with the beach, and none of the sand comes through its floor.
func _beached(at: Vector3, yaw: float) -> Transform3D:
	var turn := Basis(Vector3.UP, yaw)
	var high := func(x: float, z: float) -> float:
		var p := at + turn * Vector3(x, 0, z)
		return terrain.height(p.x, p.z)
	var lean := turn * Basis(Vector3.RIGHT, atan2(high.call(0.0, -2.2) - high.call(0.0, 2.2), 4.4)) * Basis(Vector3.BACK, atan2(high.call(0.8, 0.0) - high.call(-0.8, 0.0), 1.6))
	var up := -INF
	for x: float in [-0.7, 0.0, 0.7]:
		for z: float in [-2.0, -1.0, 0.0, 1.0, 2.2]:
			up = maxf(up, high.call(x, z) - (lean * Vector3(x, 0, z)).y)
	return Transform3D(lean, Vector3(at.x, up - 0.2, at.z))          # its floor lies 0.3 over the keel


func _wrecks() -> void:
	var small := MeshKit.new()
	boat(small, Color("d9584a"), Color("f3ead8"))
	keep_dry(_show(small, _beached(ROWBOAT, 0.9), true), boat_rim())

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
		mi.material_override = moving(Motion.CLOUD)
		mi.add_to_group("clouds")                 # out of the way of a telescope
		mi.extra_cull_margin = 1800.0


func _shore_motion() -> void:
	add_child(_drift)
	var shrubs := MeshKit.new()
	for i in 7:
		var angle := i * 2.4
		var radius := 0.32 + 0.16 * sin(i * 4.2)
		var at := Vector3(cos(angle) * radius, 0.35 + 0.14 * cos(i * 3.3), sin(angle) * radius)
		shrubs.blob(at, Vector3(0.38, 0.48, 0.35), Color("668b51").lightened(i * 0.024), 4, 6)
	var shrub_mesh := shrubs.commit()
	for island: String in ["Home Island", "Lighthouse Isle"]:
		_scatter(shrub_mesh, island, 32, 1.7, 7.0, 0.5, Vector2(0.62, 1.0), plants, 0.05)
		bushes.append_array(_last_drawn)
		_shore_drift(island, false)
		_shore_drift(island, true)


func _shore_drift(zone: String, sand: bool) -> void:
	var spots := PackedVector3Array()
	var rect := SeaMap.zone_rect(zone)
	var center := Vector3(rect[1], 0, rect[2])
	for i in (24 if sand else 38):
		var at := _spot(rect, 0.45 if sand else 1.55, 1.45 if sand else 7.0, 0.36)
		if at != Vector3.INF:
			spots.append(at)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mm.mesh = quad
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i] - center))
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.position = center
	node.extra_cull_margin = 15.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = drift_material(1 if sand else 0)
	Settings.draw_until(node, 100.0)
	_drift.add_child(node)


static func drift_material(kind: int) -> ShaderMaterial:
	if not _wind_materials.has(kind):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/wind_drift.gdshader")
		mat.set_shader_parameter("kind", kind)
		if kind == 2:
			mat.render_priority = 1          # smoke in front of the sea was cut off where the sea begins
		_wind_materials[kind] = mat
	return _wind_materials[kind]


static func smoke_mesh() -> ArrayMesh:
	if not _wind_materials.has("smoke mesh"):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 5:
			for uv: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
				surface.set_uv(uv)
				surface.set_uv2(Vector2(i / 5.0, 0.0))
				surface.add_vertex(Vector3(uv.x - 0.5, uv.y - 0.5, 0))
		_wind_materials["smoke mesh"] = surface.commit()
	return _wind_materials["smoke mesh"]
