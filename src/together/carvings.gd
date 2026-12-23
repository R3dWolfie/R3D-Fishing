class_name Carvings
extends Node3D
## Two names and a heart, cut into the bark of a tree with an axe held gently. Only for two who
## belong together, and only their own names. It stays until the tree goes.

const EACH := 12                   # trees one pair signs
const REACH := 4.4
const SEEN := 42.0                 # from further away nobody can read it
const LIFT := 0.010                # how far the bare wood stands out of the bark

var together: Together
var cut := {}                      # "h12" a wild tree, "p34" a planted one -> {pair, names, at, n, day}
var _nodes := {}                   # key -> MeshInstance3D, a child of the trunk it's cut in
var _shapes := {}                  # mesh -> [its shape, its corners], for finding the bark
var _aim := {}
var _wait := 0.0
var _left := 0.0


func _ready() -> void:
	Net.ended.connect(func(_why: String) -> void:
		for key: String in _nodes.keys():
			_wipe(key))


func reset() -> void:
	cut = {}


func save_state() -> Dictionary:
	return cut.duplicate(true)


func load_state(data: Variant) -> void:
	reset()
	if data is Dictionary:
		for key: Variant in data:
			if key is String:
				var row := _tidy(data[key])
				if not row.is_empty():
					cut[key] = row


static func _tidy(raw: Variant) -> Dictionary:
	if raw is not Dictionary or raw.get("names") is not Array or raw.names.size() != 2 or raw.get("at") is not Vector3 or raw.get("n") is not Vector3:
		return {}
	return {"pair": str(raw.get("pair", "")), "names": [Pairs._name(raw.names[0]), Pairs._name(raw.names[1])], "at": raw.at, "n": raw.n, "day": int(raw.get("day", 0))}


# ------------------------------------------------------------------ with an axe

func keys(p: Player) -> String:
	if p.held != "axe" or _aim.is_empty():
		return ""
	return "" if cut.has(_aim.key) else "RMB  Carve your two names"


func hands(h: Hands, delta: float) -> bool:
	_wait -= delta
	_aim = {}
	var p := h.player
	if p.held != "axe" or Pairs.mine().is_empty() or p.swimming or p.sitting:
		return false
	var piece := h.aimed_piece()
	var hit: Dictionary = h._piece_hit
	if hit.is_empty() or absf(hit.normal.y) > 0.55:
		return false
	var key := ""
	if piece != null:
		if Trees.SECONDS.has(piece.kind) and Trees.stage(piece) == 3:
			key = "p%d" % piece.id
	else:
		var i := _tree_at(hit.position)
		if i >= 0:
			key = "h%d" % i
	if key.is_empty():
		return false
	var bark := _good_spot(key, hit.position, p.look_basis() * Vector3.FORWARD)
	if bark.is_empty():
		return false
	_aim = {"key": key, "at": bark.position, "n": bark.normal}
	if not cut.has(key) and Controls.tapped("pick_piece") and _wait <= 0.0:
		_wait = 1.0
		p.swing()
		Sfx.play("chop", -13.0, 1.5)
		_carve.rpc_id(1, key, _aim.at, _aim.n)
		return true
	return false


## Where on this trunk the names go, near where we look: high enough to read, low enough that a
## pine's branches don't hang in front of them, and facing whoever cuts them.
func _good_spot(key: String, near: Vector3, look: Vector3) -> Dictionary:
	var trunk := _trunk(key)
	if trunk == null:
		return {}
	var root := trunk.global_position.y
	var most := 1.7
	if trunk.material_override == Scenery.tree_material("pine"):
		most = 1.5 * trunk.global_basis.get_scale().y - 0.40
	var flat := Vector3(-look.x, 0, -look.z).normalized()
	for high: float in [clampf(near.y, root + 0.5, root + maxf(most, 0.5)), near.y]:
		var bark := _bark(trunk, Vector3(near.x, high, near.z) + flat * 0.8, -flat)
		if not bark.is_empty():
			# A little rounder than the bark, so it looks at them.
			var lean := clampf((bark.normal as Vector3).y, -0.5, 0.5)
			bark.normal = (((bark.normal as Vector3) * Vector3(1, 0, 1)).normalized() * 0.35 + flat * 0.65 + Vector3.UP * lean).normalized()
			return bark
	return {}


func _trunk(key: String) -> MeshInstance3D:
	var id := key.substr(1).to_int()
	if key.begins_with("h"):
		return together.world.harvest._nodes[id].get_child(0) as MeshInstance3D
	return (together.world.base.pieces[id] as Base.Piece).parts.get("tree")


## Where the bark really is: the trunk you see is thicker than the one you bump into. Needles we
## look through from behind aren't there.
func _bark(trunk: MeshInstance3D, from: Vector3, look: Vector3) -> Dictionary:
	var into := trunk.global_transform.affine_inverse()
	var at := into * from
	var way := (into.basis * look).normalized()
	var shape: TriangleMesh = _shape_of(trunk.mesh)[0]
	var faces: PackedVector3Array = _shape_of(trunk.mesh)[1]
	for through in 6:
		var hit := shape.intersect_ray(at, way)
		if hit.is_empty():
			return {}
		var i := int(hit.face_index) * 3
		var n := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		if n.dot(way) < 0.0:
			return {"position": trunk.global_transform * (hit.position as Vector3), "normal": (trunk.global_basis.inverse().transposed() * n).normalized()}
		at = hit.position + way * 0.003
	return {}


func _shape_of(mesh: Mesh) -> Array:
	if not _shapes.has(mesh):
		_shapes[mesh] = [mesh.generate_triangle_mesh(), mesh.get_faces()]
	return _shapes[mesh]


## The wild tree whose trunk is here.
func _tree_at(at: Vector3) -> int:
	var woods := together.world.harvest
	var c := Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))
	for x in [-1, 0, 1]:
		for z in [-1, 0, 1]:
			for i: int in woods._near.get(c + Vector2i(x, z), []):
				if woods.is_there(i) and Harvest.KINDS[woods.kinds[i]].tool == "axe" and Vector2(at.x - woods.spots[i].x, at.z - woods.spots[i].z).length() < 1.1 and absf(at.y - woods.spots[i].y) < 4.0:
					return i
	return -1


func _stands(key: String) -> bool:
	var id := key.substr(1).to_int()
	if key.begins_with("h"):
		return id >= 0 and id < together.world.harvest.kinds.size() and together.world.harvest.is_there(id)
	var piece: Base.Piece = together.world.base.pieces.get(id)
	return piece != null and Trees.SECONDS.has(piece.kind) and Trees.stage(piece) == 3


func _root(key: String) -> Vector3:
	var id := key.substr(1).to_int()
	return together.world.harvest.spots[id] if key.begins_with("h") else (together.world.base.pieces[id] as Base.Piece).pos


@rpc("any_peer", "reliable", "call_local")
func _carve(key: String, at: Vector3, n: Vector3) -> void:
	if not multiplayer.is_server() or not Net.active or key.length() > 12 or not at.is_finite() or not n.is_finite() or n.length() < 0.5 or absf(n.y) > 0.6:
		return
	var peer := Net.sender()
	var p: Player = together.world.players.get(peer)
	var pair := together.pairs.for_all_to_see(peer) if p != null else {}
	if pair.is_empty() or cut.has(key) or not _stands(key) or together.world.base.power.limited(peer, "carve", 0.8):
		return
	var root := _root(key)
	if key.begins_with("h") and Harvest.KINDS[together.world.harvest.kinds[key.substr(1).to_int()]].tool != "axe":
		return
	if Together.where(p).distance_to(at) > REACH or Vector2(at.x - root.x, at.z - root.z).length() > 1.2 or at.y < root.y or at.y > root.y + 3.0:
		return
	var ours := cut.keys().filter(func(k: String) -> bool: return cut[k].pair == pair.id)
	if ours.size() >= EACH:
		_cut.rpc(ours[0], {})
	_cut.rpc(key, {"pair": pair.id, "names": [pair.an, pair.bn], "at": at, "n": n.normalized(), "day": Clock.day()})


func send_to(peer: int) -> void:
	for key: String in cut:
		_cut.rpc_id(peer, key, cut[key])


@rpc("authority", "reliable", "call_local")
func _cut(key: String, row: Dictionary) -> void:
	_wipe(key)
	var clean := _tidy(row)
	if clean.is_empty():
		cut.erase(key)
		return
	cut[key] = clean
	_left = 0.0
	var me := together.world.me
	if me != null and Pairs.mine().get("id", "-") == clean.pair and me.global_position.distance_to(clean.at) < 6.0:
		together.noted.emit("%s and %s were here" % clean.names)


func _wipe(key: String) -> void:
	if _nodes.has(key):
		if is_instance_valid(_nodes[key]):
			_nodes[key].queue_free()
		_nodes.erase(key)


## The names become part of the trunk: a tree leans and sways in the wind, and they go along with
## the bark they're cut in.
func _show(key: String) -> void:
	var row: Dictionary = cut[key]
	var facing := Transform3D(Basis.looking_at(row.n, Vector3.UP, true), row.at)
	var trunk := _trunk(key)
	if trunk == null or trunk.mesh == null:
		return
	if absf(trunk.rotation.x) > 0.001:
		return                      # somebody's axe just shook it, in a moment then
	var mi := MeshInstance3D.new()
	mi.name = "Cut"
	mi.mesh = _cut_away(trunk, trunk.global_transform.affine_inverse() * facing, row.names)
	mi.material_override = Scenery.tree_material("palm")
	mi.extra_cull_margin = 0.6
	var calm: Variant = trunk.get_instance_shader_parameter("wind_shelter")
	if calm != null:
		mi.set_instance_shader_parameter("wind_shelter", calm)
	Settings.draw_until(mi, SEEN)
	if mi.mesh == null:
		mi.visible = false          # the tree isn't what it was, nothing to see then
	trunk.add_child(mi)
	_nodes[key] = mi


## The patch where the bark is cut away, with a dark rim, two names and a heart. All of it is laid
## on the flat sides of the trunk one by one, so it follows the bark exactly.
func _cut_away(trunk: MeshInstance3D, at: Transform3D, names: Array) -> ArrayMesh:
	var bark := _sides(trunk, at)
	# As wide as this trunk, and in the middle of it.
	var left := INF
	var right := -INF
	for side in bark:
		for i in 3:
			var cross: Variant = Geometry2D.segment_intersects_segment(side.flat[i], side.flat[(i + 1) % 3], Vector2(-1, 0), Vector2(1, 0))
			if cross != null:
				left = minf(left, cross.x)
				right = maxf(right, cross.x)
	if right - left < 0.08:
		return null
	at = at * Transform3D(Basis.IDENTITY, Vector3((left + right) * 0.5, 0, 0))
	bark = _sides(trunk, at)
	var wide := clampf((right - left) * 0.40, 0.08, 0.200)
	var kit := {"at": at, "v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "bend": PackedFloat32Array()}
	var round_ := func(j: int, r: float) -> Vector2: return Vector2(cos(TAU * j / 28.0) * wide, sin(TAU * j / 28.0) * 0.225) * r
	var patch := PackedVector2Array()
	for j in 28:
		patch.append(round_.call(j, 1.0))
	_lay(kit, bark, patch, Color("e8bd86"), func(_p: Vector2) -> float: return LIFT)
	for j in 28:
		_lay(kit, bark, PackedVector2Array([round_.call(j, 0.985), round_.call(j, 1.13), round_.call(j + 1, 1.13), round_.call(j + 1, 0.985)]), Color("6f4a34"),
			func(p: Vector2) -> float: return lerpf(LIFT + 0.006, -0.004, clampf((Vector2(p.x / wide, p.y / 0.225).length() - 1.05) / 0.07, 0.0, 1.0)))
	var over := func(_p: Vector2) -> float: return LIFT + 0.004
	var love := PackedVector2Array()
	for p in Soft.outline(Soft.HEART):
		love.append(Vector2(p.x, p.y) * 0.047 + Vector2(0, -0.006))
	var cut_up := Geometry2D.triangulate_polygon(love)
	for i in range(0, cut_up.size(), 3):
		_lay(kit, bark, PackedVector2Array([love[cut_up[i]], love[cut_up[i + 1]], love[cut_up[i + 2]]]), Color("9a4f3f"), over)
	for i in 2:
		var text := TextMesh.new()
		text.text = names[i]
		text.font = UiKit.FONT
		text.font_size = 40
		text.depth = 0.0
		text.curve_step = 1.5
		text.pixel_size = minf(0.0023, wide * 1.55 / maxf(1.0, UiKit.FONT.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x))
		var up := 0.098 if i == 0 else -0.108
		var spots := text.get_faces()
		for j in range(0, spots.size(), 3):
			_lay(kit, bark, PackedVector2Array([Vector2(spots[j].x, spots[j].y + up), Vector2(spots[j + 1].x, spots[j + 1].y + up), Vector2(spots[j + 2].x, spots[j + 2].y + up)]), Color("7a3f30"), over)
	if kit.v.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = kit.v
	arrays[Mesh.ARRAY_NORMAL] = kit.n
	arrays[Mesh.ARRAY_COLOR] = kit.c
	arrays[Mesh.ARRAY_CUSTOM0] = kit.bend
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


## The sides of the trunk that face whoever looks at the names, seen from there: each one's outline,
## the middle and slope of it, and how far the wind bends each corner. Leaves are left out.
func _sides(trunk: MeshInstance3D, at: Transform3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var into := at.affine_inverse()
	var arrays := trunk.mesh.surface_get_arrays(0)
	var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var faces := trunk.mesh.get_faces()
	var index: Variant = arrays[Mesh.ARRAY_INDEX]
	var pine := trunk.material_override == Scenery.tree_material("pine")
	for i in range(0, faces.size(), 3):
		var a := into * faces[i]
		var b := into * faces[i + 1]
		var c := into * faces[i + 2]
		if minf(a.y, minf(b.y, c.y)) > 0.27 or maxf(a.y, maxf(b.y, c.y)) < -0.27 or minf(a.x, minf(b.x, c.x)) > 0.25 or maxf(a.x, maxf(b.x, c.x)) < -0.25:
			continue
		var n := (c - a).cross(b - a)
		if n.z < n.length() * 0.18 or absf((a.z + b.z + c.z) / 3.0) > 0.4:
			continue
		var coat := paint[index[i] if index != null else i]
		if coat.g > coat.r:
			continue
		var bends: Array[float] = []
		for v: Vector3 in [faces[i], faces[i + 1], faces[i + 2]]:
			# The same sums as in lowpoly.gdshader, squared. A pine bends less than a palm.
			bends.append(pow(maxf(v.y, 0.0) / 7.65, 2.0) * 1.05 / 1.48 if pine else pow(maxf(v.y, 0.0) / 5.1, 2.0))
		out.append({"flat": PackedVector2Array([Vector2(a.x, a.y), Vector2(b.x, b.y), Vector2(c.x, c.y)]), "deep": Vector3(a.z, b.z, c.z), "bends": bends,
			"n": (at.basis * (n / n.length())).normalized()})
	return out


## Lays a flat shape on each side of the trunk it touches, `lift` out from the bark. A trunk bends
## in the wind only at its rings and is straight between them: every point gets the height at which
## the shader bends it as far as the bark under it.
func _lay(kit: Dictionary, bark: Array[Dictionary], shape: PackedVector2Array, paint: Color, lift: Callable) -> void:
	for side in bark:
		var flat: PackedVector2Array = side.flat
		for piece in Geometry2D.intersect_polygons(shape, flat):
			var spots: Array[Vector3] = []
			var bends: Array[float] = []
			for p in piece:
				var share := _share(p, flat)
				spots.append(kit.at * Vector3(p.x, p.y, share.dot(side.deep) + float(lift.call(p))))
				bends.append(5.1 * sqrt(maxf(share.x * side.bends[0] + share.y * side.bends[1] + share.z * side.bends[2], 0.0)))
			var way := 2 if Geometry2D.is_polygon_clockwise(piece) else 1
			for i in range(1, piece.size() - 1):
				for j: int in [0, i + 2 - way, i + way - 1]:
					kit.v.append(spots[j])
					kit.n.append(side.n)
					kit.c.append(paint)
					kit.bend.append_array([0.0, maxf(bends[j], 0.001), 0.0, 20.0])


static func _share(p: Vector2, t: PackedVector2Array) -> Vector3:
	var whole := (t[1] - t[0]).cross(t[2] - t[0])
	var b := (p - t[0]).cross(t[2] - t[0]) / whole
	var c := (t[1] - t[0]).cross(p - t[0]) / whole
	return Vector3(1.0 - b - c, b, c)


## One a moment, and only those near enough to read.
func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0 or not Net.active:
		return
	_left = 0.25
	var me := together.world.me
	for key: String in cut.keys():
		if multiplayer.is_server() and not _stands(key):
			_cut.rpc(key, {})
		elif not Net.dedicated and me != null and not (_nodes.has(key) and is_instance_valid(_nodes[key])) \
				and me.global_position.distance_to(cut[key].at) < SEEN + 6.0 and _stands(key):
			_show(key)
			return
