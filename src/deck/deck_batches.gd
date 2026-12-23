class_name DeckBatches
extends Node3D
## Draws everything small on decks and piers. All of one kind and look within a few cells is one
## draw, however many there are. The pieces themselves only hold what you bump into.

const CHUNK := 8.0 * Pieces.CELL
const SEEN := 170.0

static var _material: ShaderMaterial
static var _rug_material: ShaderMaterial

class Batch:
	var drawing := MultiMeshInstance3D.new()
	var index := {}
	var keys: Array = []
	var poses: Array[Transform3D] = []
	var values: Array[Color] = []

	func put(key: Variant, pose: Transform3D, value: Color) -> void:
		var n: int = index.get(key, keys.size())
		if n == keys.size():
			keys.append(key)
			index[key] = n
			poses.append(pose)
			values.append(value)
		else:
			poses[n] = pose
			values[n] = value
		var mm := drawing.multimesh
		if keys.size() > mm.instance_count:
			mm.instance_count = maxi(2, mm.instance_count * 2)
			for i in keys.size():
				mm.set_instance_transform(i, poses[i])
				mm.set_instance_custom_data(i, values[i])
		else:
			mm.set_instance_transform(n, pose)
			mm.set_instance_custom_data(n, value)
		mm.visible_instance_count = keys.size()

	func erase(key: Variant) -> void:
		var n: int = index[key]
		var last := keys.size() - 1
		var mm := drawing.multimesh
		if n != last:
			keys[n] = keys[last]
			index[keys[n]] = n
			poses[n] = poses[last]
			values[n] = values[last]
			mm.set_instance_transform(n, poses[n])
			mm.set_instance_custom_data(n, values[n])
		keys.pop_back()
		poses.pop_back()
		values.pop_back()
		index.erase(key)
		mm.visible_instance_count = keys.size()


var base: Base
var _batches := {}                # group -> Batch
var _places := {}                 # key -> group
var _lines_stale := false
var _settle_left := -1.0
var links: Array = []             # [post id, post id, what hangs on it]


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/deck_things.gdshader")
		_material.set_shader_parameter("dyes", dyes())
	return _material


static func rug_material() -> ShaderMaterial:
	if _rug_material == null:
		_rug_material = ShaderMaterial.new()
		_rug_material.shader = preload("res://shaders/deck_rug.gdshader")
		_rug_material.set_shader_parameter("dyes", dyes())
	return _rug_material


static func dyes() -> PackedColorArray:
	var out := PackedColorArray()
	for id: String in Items.FLOWERS:
		out.append(Items.LIST[id].flower)
	out.resize(32)
	return out


func clear() -> void:
	for batch: Batch in _batches.values():
		batch.drawing.queue_free()
	_batches.clear()
	_places.clear()
	links.clear()


func put(key: Variant, group: String, mesh: Mesh, pose: Transform3D, value: Color, mat: Material = null) -> void:
	if Net.dedicated:
		return
	group += ":%d:%d" % [floori(pose.origin.x / CHUNK), floori(pose.origin.z / CHUNK)]
	if _places.get(key) != group:
		take(key)
		_places[key] = group
	var batch: Batch = _batches.get(group)
	if batch == null:
		batch = Batch.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		batch.drawing.multimesh = mm
		batch.drawing.material_override = mat if mat != null else material()
		batch.drawing.extra_cull_margin = 1.2
		Settings.draw_until(batch.drawing, SEEN)
		add_child(batch.drawing)
		_batches[group] = batch
	batch.put(key, pose, value)


func take(key: Variant) -> void:
	var group: String = _places.get(key, "")
	if group.is_empty():
		return
	var batch: Batch = _batches[group]
	batch.erase(key)
	_places.erase(key)
	if batch.keys.is_empty():
		batch.drawing.queue_free()
		_batches.erase(group)


func forget(p: Base.Piece) -> void:
	take(p.id)
	take(Vector2i(p.id, 1))
	if p.kind == "flag_post":
		_lines_stale = true


## The two paints of a piece as one number. Without a trim of its own everything takes the main one.
static func paints(p: Base.Piece) -> int:
	var main := int(p.data.get("paint", -1)) + 1
	var trim := int(p.data.get("paint_trim", main - 1)) + 1
	return clampi(main, 0, 31) + 32 * clampi(trim, 0, 31)


func value_of(p: Base.Piece) -> Color:
	var at := p.at()
	var c := Pieces.cell_of(at + Vector3.UP * 0.3)
	var flags := int(base.world != null and base.world.wind_sheltered(at + Vector3.UP * 0.65)) + 2 * int(DeckSkin.covered(base, c))
	if p.data.get("on") == false or p.data.get("neighbour_dark", false):
		flags += 4
	var when := -1000.0
	if p.kind in DeckData.FOLDS:
		when = maxf(0.5, float(p.data.get("at", 0.0)))
		if p.data.get("shut", false):
			when = -when
	elif p.data.has("rung"):
		when = float(p.data.rung)
	return Color(paints(p), when, float(p.id % 97), flags)


func dress(p: Base.Piece) -> void:
	if Net.dedicated or p.node == null:
		return
	if p.kind == "deck_rug":
		var size := DeckData.size_of(p.kind, p.data)
		var pose := Transform3D(p.node.transform.basis * Basis.from_scale(Vector3(size.x, 1.0, size.z)), p.node.transform.origin)
		put(p.id, "rug", rug_mesh(), pose, Color(paints(p), DeckData.look_of(p.kind, p.id, p.data), p.id % 97, value_of(p).a), rug_material())
		return
	var look := look_of(p)
	put(p.id, "%s:%d" % [p.kind, look], DeckModels.mesh(p.kind, look), pose_of(p), value_of(p))
	if p.kind == "flag_post":
		_lines_stale = true               # which also says whether it flies a flag of its own
	elif p.kind == "bait_hut" and look == 1 and DeckSkin.over_water(base, Pieces.cell_of(p.pos + Vector3.UP * 0.3)):
		put(Vector2i(p.id, 1), "small_fry", DeckModels.mesh("small_fry"), Transform3D(Basis.IDENTITY, Vector3(p.pos.x, -0.35, p.pos.z)), value_of(p))
	else:
		take(Vector2i(p.id, 1))


static func look_of(p: Base.Piece) -> int:
	if p.kind == "bait_hut":
		return int(float(p.data.get("bait", 0.0)) > 0.0)
	if p.kind == "flag_post":
		return 0                          # its look is the flag it flies
	return DeckData.look_of(p.kind, p.id, p.data)


## Rails that meet at a corner are not quite the same size, so no two faces share a plane.
func pose_of(p: Base.Piece) -> Transform3D:
	var pose := p.node.transform.orthonormalized()
	if p.kind in DeckData.RAILS and Base.slot_key(p.kind, p.cell, p.dir).w == 2:
		pose.basis *= Basis.from_scale(Vector3(1.0, 0.988, 0.94))
	return pose


## Pops in like every other piece when it's put down.
func pop(p: Base.Piece) -> void:
	if Net.dedicated or not _places.has(p.id) or p.kind == "deck_rug":
		return
	var pose := pose_of(p)
	var value := value_of(p)
	var id := p.id
	create_tween().tween_method(func(s: float) -> void:
		var group: String = _places.get(id, "")
		if not group.is_empty():
			_batches[group].put(id, pose.scaled_local(Vector3.ONE * s), value), 0.85, 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Walls and roofs changed: a moment later everything looks again whether it stands in the wind.
func settle() -> void:
	_settle_left = 0.3


func _process(delta: float) -> void:
	if _settle_left > 0.0:
		_settle_left -= delta
		if _settle_left <= 0.0:
			for key: Variant in _places.keys():
				var p: Base.Piece = base.pieces.get(key) if key is int else null
				if p != null:
					var batch: Batch = _batches[_places[key]]
					var n: int = batch.index[key]
					var now := value_of(p)
					if p.kind == "deck_rug":
						now.g = batch.values[n].g
						now.r = batch.values[n].r
					if now != batch.values[n]:
						batch.put(key, batch.poses[n], now)
	if _lines_stale:
		_lines_stale = false
		_string()


# ------------------------------------------------------------------ rope and flags between posts

## Every post reaches for the nearest ones, two each at most, and never doubles back. Worked out
## from where the posts stand, so everybody sees the same lines without anything being sent.
static func pairs(posts: Array) -> Array:
	var near: Array = []
	for i in posts.size():
		for j in range(i + 1, posts.size()):
			var a: Base.Piece = posts[i]
			var b: Base.Piece = posts[j]
			if absf(a.pos.y - b.pos.y) > 1.3:
				continue
			var far := a.pos.distance_to(b.pos)
			if far < POST_LEAST or far > DeckData.POST_REACH:
				continue
			near.append([far, mini(a.id, b.id), maxi(a.id, b.id), a if a.id < b.id else b, b if a.id < b.id else a])
	near.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] - 0.001 or absf(x[0] - y[0]) <= 0.001 and (x[1] < y[1] or x[1] == y[1] and x[2] < y[2]))
	var arms := {}
	var out: Array = []
	for one: Array in near:
		var a: Base.Piece = one[3]
		var b: Base.Piece = one[4]
		var way := (b.pos - a.pos).normalized()
		var mine: Array = arms.get(a.id, [])
		var theirs: Array = arms.get(b.id, [])
		if mine.size() >= 2 or theirs.size() >= 2 or mine.any(func(w: Vector3) -> bool: return w.dot(way) > 0.6) or theirs.any(func(w: Vector3) -> bool: return w.dot(-way) > 0.6):
			continue
		arms[a.id] = mine + [way]
		arms[b.id] = theirs + [-way]
		out.append([a, b])
	return out


const POST_LEAST := 0.9


func posts() -> Array:
	return base.deck.all_of("flag_post")


## All posts on the same string as this one.
func string_of(p: Base.Piece) -> Array:
	var all := pairs(posts())
	var out: Array = [p]
	var i := 0
	while i < out.size():
		for pair: Array in all:
			for side in 2:
				if pair[side] == out[i] and not pair[1 - side] in out:
					out.append(pair[1 - side])
		i += 1
	return out


func _string() -> void:
	for key: Variant in _places.keys():
		if key is Vector3i:
			take(key)
	links.clear()
	var busy := {}
	var all := posts()
	for pair: Array in pairs(all):
		var a: Base.Piece = pair[0]
		var b: Base.Piece = pair[1]
		busy[a.id] = true
		busy[b.id] = true
		var top := 2.27
		var from := a.pos + Vector3.UP * top
		var to := b.pos + Vector3.UP * top
		var far := from.distance_to(to)
		var what := str(a.data.get("line", "flags"))
		if what not in DeckData.LINES:
			what = "flags"
		var many := 0
		match what:
			"flags": many = clampi(roundi(far / 0.36), 3, 17)
			"lanterns": many = clampi(roundi(far / 0.85), 2, 7)
			"leaves": many = clampi(roundi(far / 0.42), 3, 15)
		links.append([a.id, b.id, what])
		var pose := Transform3D(Basis.looking_at(to - from) * Basis.from_scale(Vector3(1.0, 1.0, far)), from)
		put(Vector3i(a.id, b.id, 0), "line_%s:%d" % [what, many], DeckModels.mesh("line_" + what, many), pose, value_of(a))
	# A post with nobody near it flies a flag.
	for p: Base.Piece in all:
		if busy.has(p.id) or p.node == null:
			take(Vector2i(p.id, 1))
			continue
		var flag := DeckData.look_of(p.kind, p.id, p.data)
		put(Vector2i(p.id, 1), "post_flag:%d" % flag, DeckModels.mesh("post_flag", flag), pose_of(p), value_of(p))


# ------------------------------------------------------------------ rugs

static var _rug: ArrayMesh


## One metre square and stretched; the shader draws in real metres.
static func rug_mesh() -> ArrayMesh:
	if _rug == null:
		var k := MeshKit.new()
		var top := 0.026
		k.quad_out(Vector3(-0.5, top, -0.5), Vector3(0.5, top, -0.5), Vector3(0.5, top, 0.5), Vector3(-0.5, top, 0.5), Color.WHITE, Vector3.DOWN)
		for d in 4:
			var turn := Pieces.dir_basis(d)
			k.quad_out(turn * Vector3(-0.5, 0, -0.5), turn * Vector3(0.5, 0, -0.5), turn * Vector3(0.5, top, -0.5), turn * Vector3(-0.5, top, -0.5), Color(0.6, 0.6, 0.6), Vector3.ZERO)
		_rug = k.commit()
	return _rug
