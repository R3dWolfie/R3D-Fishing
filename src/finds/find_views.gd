class_name FindViews
extends Node3D
## One update for nearby motion. Distant gear keeps its meshes asleep.

const REACH := 41.0
const LOOK_TILE := 16.0
const HOLES := 12
const BUOY := [Color("e17c58"), Color("7bb2ae"), Color("ebb66a"), Color("b993c1"), Color("97b873"), Color("d88193")]

class View:
	var root: Node3D
	var body: Node3D
	var a: Node3D
	var b: Node3D
	var rope: MeshInstance3D
	var net: MeshInstance3D
	var crab: Node3D
	var catch_node: Node3D
	var catch_key: String
	var swimmers: Dictionary = {}
	var glint: MeshInstance3D
	var r: Dictionary

var sea: SeaFinds
var _shown: Dictionary = {}
var _tile_for: Dictionary = {}
var _tiles: Dictionary = {}
var _holes: Dictionary = {}
var _near: Array[View] = []
var _after := 0.0
var _departing: Array = []
var _opened: Array = []
var _silk: Material


func reset() -> void:
	for child: Node in get_children():
		child.queue_free()
	_shown.clear()
	_tile_for.clear()
	_tiles.clear()
	_holes.clear()
	_near.clear()
	_departing.clear()
	_opened.clear()
	_after = 0.0
	_hole_shader(Vector3.INF)


func dress(id: int, r: Dictionary) -> void:
	var v: View = _shown.get(id)
	if r.is_empty():
		if _tile_for.has(id):
			var cell: Vector2i = _tile_for[id]
			_tiles[cell].erase(id)
			if _tiles[cell].is_empty():
				_tiles.erase(cell)
			_tile_for.erase(id)
		if v != null:
			if v.r.kind == "chest":
				dig(v.r.spot, Vector3.INF, 0)
			_near.erase(v)
			v.root.queue_free()
			_shown.erase(id)
		return
	if not _tile_for.has(id):
		var cell := _tile(r.at)
		_tile_for[id] = cell
		var ids: Array = _tiles.get_or_add(cell, [])
		ids.append(id)
	if DisplayServer.get_name() == "headless":
		return
	if v == null:
		v = View.new()
		v.root = Node3D.new()
		v.root.position = r.at
		add_child(v.root)
		v.r = r.duplicate(true)
		_shown[id] = v
		_make(v, id)
		_after = 0.0
	v.r = r.duplicate(true)
	if r.kind == "net":
		v.net.set_instance_shader_parameter("lift_at", float(r.get("lift", -100.0)))
		_fish(v)
	if r.kind == "pot":
		_pot_catch(v)


func _make(v: View, id: int) -> void:
	var color := int(v.r.get("color", 0))
	match v.r.kind:
		"bottle", "beach_bottle":
			v.body = FindLooks.bottle(v.root)
			v.glint = FindLooks.mesh(FindLooks.cached("bottle_glint", _star), v.body, Vector3(-0.085, 0.12, 0.12))
			v.glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if v.r.kind == "beach_bottle":
				v.body.position.y = 0.022
				v.body.rotation = Vector3(0.18, id * 1.14, 1.27)
		"wash":
			var item: String = v.r.item
			v.body = FindLooks.mesh(Items.mesh_of(item), v.root, Vector3.UP * 0.082)
			v.body.scale = Vector3.ONE * (0.72 if item.begins_with("sea_glass_") else 0.86)
			v.body.rotation.y = id * 1.13
			v.glint = FindLooks.mesh(FindLooks.cached("bottle_glint", _star), v.body, Vector3(0, 0.10, 0.03))
		"chest":
			var big: bool = v.r.chart == FindSites.BIG
			v.body = _chest(v.root, big)
			v.body.rotation.y = id * 0.43
			v.glint = FindLooks.mesh(FindLooks.cached("bottle_glint", _star), v.body, Vector3(0.07, 0.45, 0.44))
			v.glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dig(v.r.spot, v.r.at, SeaFinds.STROKES)
		"pot":
			v.a = _buoy(v.root, color)
			v.body = FindLooks.mesh(FindLooks.cached("wicker", FindLooks.wicker), v.root)
			v.rope = _line(v.root)
			v.crab = _crab(v.root)
		"net":
			v.a = _buoy(v.root, color)
			v.b = _buoy(v.root, color)
			var side: Vector3 = v.r.end - v.r.at
			var span := side.length()
			var size := snappedf(span, 0.25)
			var shape := FindLooks.cached("net_%.2f" % size, func(k: MeshKit) -> void: FindLooks.net(k, size))
			v.net = FindLooks.mesh(shape, v.root)
			v.net.scale.x = span / size
			v.net.rotation.y = -atan2(side.z, side.x)
			v.net.custom_aabb = v.net.mesh.get_aabb().grow(0.8)
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://shaders/find_net.gdshader")
			mat.set_shader_parameter("span", size)
			v.net.material_override = mat


func _buoy(parent: Node3D, color: int) -> Node3D:
	var use := posmod(color, BUOY.size())
	return FindLooks.mesh(FindLooks.cached("buoy_%d" % use, func(k: MeshKit) -> void: FindLooks.buoy(k, BUOY[use])), parent)


func _line(parent: Node3D) -> MeshInstance3D:
	var rope := FindLooks.cached("vertical_rope", func(k: MeshKit) -> void:
		k.rod(Vector3.ZERO, Vector3.DOWN, 0.016, 0.016, 6, FindLooks.ROPE))
	return FindLooks.mesh(rope, parent)


func _crab(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var model := FindLooks.mesh(FindLooks.cached("pot_crab", func(out: MeshKit) -> void: Larder.shape(out, "crab")), root)
	model.scale = Vector3.ONE * 0.53
	model.position.y = 0.16
	return root


func _pot_catch(v: View) -> void:
	var now: String = v.r.catch
	if now == v.catch_key:
		return
	if v.catch_node != null:
		v.catch_node.queue_free()
		v.catch_node = null
	v.catch_key = now
	if now == "bottle":
		v.catch_node = FindLooks.bottle(v.body)
		v.catch_node.position = Vector3(-0.14, 0.18, 0.05)
		v.catch_node.rotation.z = PI * 0.44
	elif now == "octopus":
		v.catch_node = FindLooks.mesh(FindLooks.cached("octopus", FindLooks.octopus), v.body, Vector3(0, 0.21, 0.03))
	elif now in ["shrimp", "mussel", "sea_boot"]:
		v.catch_node = FindLooks.mesh(Items.mesh_of(now), v.body, Vector3(0.07, 0.23, 0.03))
		v.catch_node.scale = Vector3.ONE * 0.74


func _fish(v: View) -> void:
	var current := {}
	var names := FishDB.ids()
	if _silk == null:
		_silk = ShaderMaterial.new()
		_silk.shader = preload("res://shaders/fish.gdshader")
	for f: Dictionary in v.r.fish:
		var loc := Vector2(f.u, f.y)
		current[loc] = true
		if v.swimmers.has(loc):
			continue
		var kind := names.find(f.id)
		if kind < 0:
			continue
		var model := FindLooks.mesh(FishMesh.get_mesh(kind), v.root)
		model.material_override = _silk
		var size := float(FishDB.LIST[kind].length) * FishDB.scale_of(kind, f.weight)
		model.scale = Vector3.ONE * size
		model.rotation.y = v.net.rotation.y + 0.55 + sin(loc.x * 8.0)
		FishMesh.animate(model, kind)
		v.swimmers[loc] = model
	for loc: Vector2 in v.swimmers.keys():
		if not current.has(loc):
			v.swimmers[loc].queue_free()
			v.swimmers.erase(loc)


func _star(k: MeshKit) -> void:
	var white := MeshKit.glow(Color("fff0ba"), 0.77)
	for i in 4:
		var a := float(i) * PI * 0.5
		var long := Vector3(cos(a), sin(a), 0) * (0.078 if i % 2 else 0.045)
		var wing := long.cross(Vector3.BACK).normalized() * 0.011
		k.fin(wing, long, -wing, white)


func _chest(parent: Node3D, big := false) -> Node3D:
	var chest := Node3D.new()
	parent.add_child(chest)
	chest.scale = Vector3.ONE * (1.22 if big else 0.89)
	FindLooks.mesh(FindLooks.cached("chest_base", FindLooks.chest_base), chest)
	var hinge := Node3D.new()
	hinge.name = "Lid"
	hinge.position = Vector3(0, 0.405, -0.34)
	chest.add_child(hinge)
	FindLooks.mesh(FindLooks.cached("chest_lid", FindLooks.chest_lid), hinge, Vector3(0, 0, 0.34))
	return chest


func dig(index: int, at: Vector3, strokes: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _holes.has(index):
		_holes[index].node.queue_free()
		_holes.erase(index)
	if at.is_finite() and strokes > 0:
		var shape := FindLooks.cached("hole_%d" % strokes, func(k: MeshKit) -> void: FindLooks.hole(k, strokes))
		var node := FindLooks.mesh(shape, self, at)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if index < FindSites.SURFACE.size() + 15 or index == FindSites.BIG:
			node.basis = sea.world.terrain.lean(at.x, at.z, 0.6)
		_holes[index] = {"node": node, "at": at, "r": 0.47 + 0.08 * float(strokes)}
	_after = 0.0


func _hole_shader(eye: Vector3) -> void:
	var coords := PackedVector4Array()
	coords.resize(HOLES)
	var i := 0
	for h: Dictionary in _holes.values():
		var at: Vector3 = h.at
		if i < HOLES and at.distance_squared_to(eye) < 22.0 ** 2:
			coords[i] = Vector4(at.x, at.y, at.z, (h.r * 0.80) ** 2)
			i += 1
	for ground: ShaderMaterial in [sea.world.terrain.mat, sea.world.caves.mat]:
		if ground != null:
			ground.set_shader_parameter("find_holes", coords)
			ground.set_shader_parameter("find_hole_count", i)


func open_chest(at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var m := _chest(self)
	m.position = at
	_opened.append({"node": m, "lid": m.get_node("Lid"), "at": at, "when": Clock.now})


func swim_away(at: Vector3, yaw: float, now: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var oct := FindLooks.mesh(FindLooks.cached("octopus", FindLooks.octopus), self, at)
	oct.rotation.y = yaw
	_departing.append({"node": oct, "when": now, "at": at, "along": Vector3.FORWARD.rotated(Vector3.UP, yaw)})


static func _tile(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / LOOK_TILE), floori(at.z / LOOK_TILE))


func hovered(p: Player) -> int:
	var eye := FindGear.eye(sea.world, p)
	var line := -p.look_basis().z
	var best := SeaFinds.EMPTY
	var score := INF
	var cell := _tile(eye)
	var near: Array = []
	for z in range(cell.y - 2, cell.y + 3):
		for x in range(cell.x - 2, cell.x + 3):
			var entries: Variant = _tiles.get(Vector2i(x, z))
			if entries != null:
				near.append_array(entries)
	for id: int in near:
		var r: Dictionary = sea.records[id]
		# Coarse range avoids water and segment calculations for distant finds.
		var reach := FindGear.REACH if r.kind in ["pot", "net"] else SeaFinds.ARMS
		var flat: Vector3 = r.at - eye
		if flat.length_squared() > (reach + (FindGear.NET_LENGTH if r.kind == "net" else 7.2)) ** 2:
			continue
		var at := sea.target(r, p)
		var d := at - eye
		var along := line.dot(d)
		var side := (d - line * along).length_squared()
		var radius := 0.32 if r.kind in ["bottle", "beach_bottle", "wash"] else 0.56
		if along <= -0.1 or side > radius ** 2 or side + along * 0.015 >= score:
			continue
		if sea.near(p, at, reach, 0.0):
			best = id
			score = side + along * 0.015
	return best


func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	_after -= delta
	if _after <= 0.0:
		_after = 0.35
		_near.clear()
		for v: View in _shown.values():
			var at: Vector3 = v.r.at
			var close := Vector2(at.x - eye.x, at.z - eye.z).length_squared() < REACH * REACH
			v.root.visible = close
			if close:
				_near.append(v)
		_hole_shader(eye)
	var now := Clock.now
	for v: View in _near:
		_animate(v, now, eye)
	for oct: Dictionary in _departing.duplicate():
		var t := now - float(oct.when)
		oct.node.position = oct.at + oct.along * (0.43 * t * t) + Vector3.DOWN * (0.19 * t * t)
		oct.node.scale = Vector3.ONE * (1.0 + sin(t * 8.0) * 0.09)
		if t > 4.7:
			oct.node.queue_free()
			_departing.erase(oct)
	for ch: Dictionary in _opened.duplicate():
		var t := now - float(ch.when)
		ch.lid.rotation.x = -1.75 * smoothstep(0.0, 0.59, t)
		ch.node.position = ch.at + Vector3.UP * (0.05 * sin(3.0 * t) - 0.75 * smoothstep(1.2, 2.55, t))
		if t > 2.6:
			ch.node.queue_free()
			_opened.erase(ch)


func _animate(v: View, now: float, eye: Vector3) -> void:
	var at: Vector3 = v.r.at
	var plant := sin(now * 1.65 + at.x * 0.36)
	match v.r.kind:
		"bottle":
			v.root.position = sea.position(v.r)
			v.body.rotation = Vector3(0.13 + plant * 0.15, at.x * 2.0 + now * 0.46, 1.06 + plant * 0.22)
		"chest":
			v.body.position.y = lerpf(-0.61, 0.075, smoothstep(0.0, 0.92, now - float(v.r.born)))
		"pot":
			_bob(v.a, at, now)
			var down := FindGear.pot_position(v.r, now)
			v.body.position = down - at
			var swaying := clampf(float(v.r.pull) * 2.5, 0.0, 1.0)
			v.body.rotation = Vector3(plant * 0.07 * swaying, at.x * 0.2, plant * 0.12 * swaying)
			var rope_tip: Vector3 = v.body.position + Vector3.UP * 0.73
			v.rope.position = v.a.position
			var length: Vector3 = rope_tip - v.a.position
			v.rope.basis = Basis(Quaternion(Vector3.DOWN, length.normalized())).scaled_local(Vector3(1, maxf(0.03, length.length()), 1))
			_walk(v, now, eye)
		"net":
			_bob(v.a, at, now)
			_bob(v.b, v.r.end, now, at)
			var side: Vector3 = (v.r.end - at).normalized()
			for loc: Vector2 in v.swimmers:
				var fish: Node3D = v.swimmers[loc]
				var here: Vector3 = (v.r.end - at) * loc.x
				here.y = FindGear.net_y(v.r, loc.x, now) + loc.y
				here += side.cross(Vector3.UP) * FindGear.net_offset(v.r, loc.x, here.y, now)
				fish.position = here
				fish.set_instance_shader_parameter("swim_phase", now * 7.2 + loc.x * TAU)
	if v.glint != null:
		var gleam := pow(maxf(0.0, sin(now * 3.2 + at.x * 0.54)), 9)
		v.glint.scale = Vector3.ONE * (0.06 + gleam * 0.91)
		v.glint.rotation.z = gleam * 0.42


func _bob(buoy: Node3D, at: Vector3, now: float, origin := Vector3.INF) -> void:
	var start := at if not origin.is_finite() else origin
	buoy.position = SeaFinds.float_at(at, 0.05) - start
	buoy.rotation = Vector3(sin(now * 1.26 + at.z) * 0.13, 0, cos(now * 0.96 + at.x) * 0.15)


func _walk(v: View, now: float, eye: Vector3) -> void:
	var r := v.r
	var at: Vector3 = r.at
	var bottom: Vector3 = r.floor
	var t := now - float(r.born)
	var lead := clampf((float(r.ready) - now) / 8.0, 0.0, 1.0)
	var in_pot: bool = r.catch == "crab"
	v.crab.visible = in_pot or (r.catch == "" and t > 1.3 and float(r.pull) < 0.01)
	if v.crab.visible:
		var a := t * 0.73 + at.x * 0.41
		var stride := 0.17 + lead * (0.85 + 0.23 * sin(a * 0.44))
		var around := Vector3(cos(a), 0, sin(a)) * stride
		var here := bottom + around
		here.y = clampf(sea.world.terrain.height(here.x, here.z), bottom.y - 0.32, bottom.y + 0.32)
		v.crab.position = (v.body.position + Vector3(0.12 * sin(a), 0.1, 0.04)) if in_pot else (here - at + Vector3.UP * (0.035 + 0.14 * (1.0 - lead) + 0.028 * sin(a * 14.0)))
		v.crab.rotation = Vector3(0, -a + PI * 0.5, sin(a * 10.0) * 0.09)
	if v.catch_node != null and v.catch_key == "octopus":
		var to := eye - v.catch_node.global_position
		v.catch_node.rotation.y = atan2(to.x, to.z) - v.body.rotation.y
		v.catch_node.scale = Vector3.ONE * (0.87 + 0.07 * sin(t * 3.1))
