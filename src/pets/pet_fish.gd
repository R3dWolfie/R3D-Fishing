class_name PetFish
extends RefCounted

const TANK := {"w": 1.5, "d": 0.8, "h": 0.72, "shape": 0}
const FINGER_TIME := 5.0


const TILE := 14.0
const VIEW := 36.0

var _cells: Dictionary = {}
var _shown: Array[Base.Piece] = []
var _refresh := 0.0


func clear() -> void:
	_cells.clear()
	_shown.clear()
	_refresh = 0.0


func added(p: Base.Piece) -> void:
	if is_display(p):
		var cell: Dictionary = _cells.get_or_add(_tile(p.pos), {})
		cell[p.id] = p
		_refresh = 0.0


func removed(p: Base.Piece) -> void:
	if is_display(p):
		var key := _tile(p.pos)
		var cell: Dictionary = _cells.get(key, {})
		cell.erase(p.id)
		if cell.is_empty():
			_cells.erase(key)
		_shown.erase(p)


static func _tile(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / TILE), floori(at.z / TILE))


func render(camera: Camera3D, delta: float) -> void:
	if camera == null or _cells.is_empty() or Net.dedicated:
		return
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.32
		_shown.clear()
		var at := camera.global_position
		var first := _tile(at - Vector3.ONE * VIEW)
		var last := _tile(at + Vector3.ONE * VIEW)
		for x in range(first.x, last.x + 1):
			for z in range(first.y, last.y + 1):
				for p: Base.Piece in _cells.get(Vector2i(x, z), {}).values():
					if p.pos.distance_squared_to(at) <= VIEW * VIEW and not records(p).is_empty():
						_shown.append(p)
	for p: Base.Piece in _shown:
		frame(p, Clock.now)


static func is_display(p: Base.Piece) -> bool:
	return p != null and p.kind in ["aquarium", "tank"]


static func records(p: Base.Piece) -> Array:
	if p.kind == "aquarium":
		return p.data.get("fish", [])
	return [p.data] if int(p.data.get("species", -1)) >= 0 else []


static func size(p: Base.Piece, fish: Dictionary) -> float:
	var species := int(fish.species)
	if p.kind == "tank":
		return 1.0 if species in [3, 5] else 0.75
	var d := p.data
	return minf(float(FishDB.get_species(species).length) * FishDB.scale_of(species, fish.weight),
		minf(d.w * 0.42, d.h * 0.65))


static func pose(p: Base.Piece, i: int, scale_: float, now: float, touch := {}) -> Transform3D:
	var at := _swim(p, i, scale_, now)
	var way := _swim(p, i, scale_, now + 0.18) - at
	var since := now - float(touch.get("at", -100.0))
	if since >= 0.0 and since < FINGER_TIME + 1.3:
		var near: Vector3 = touch.get("finger", at)
		var toward := 1.0 - (1.0 - smoothstep(0.0, 0.85, since)) ** 2
		toward *= 1.0 - smoothstep(FINGER_TIME - 0.15, FINGER_TIME + 1.3, since)
		var before: Vector3 = touch.get("before", near)
		near = before.lerp(near, smoothstep(0.0, 0.23, now - float(touch.get("moved", now - 1.0))))
		var reaction: int = touch.get("reaction", 0)
		var around := sin(since * 2.9) * 0.09
		near.y += sin(since * 5.3) * (0.035 if reaction == 0 else 0.074)
		if reaction == 1:
			near.x += around
		var wall := Vector3(near.x, 0, near.z).normalized()
		if reaction == 2:
			near -= Vector3.UP * sin(since * 6.0) * 0.03
			wall = wall.rotated(Vector3.UP, 0.5 * sin(since * 3.0))
		at = at.lerp(_inside(p, near - wall * (scale_ * 0.42 + 0.03)), toward)
		way = way.normalized().lerp(wall, toward)
	var yaw := atan2(-way.x, -way.z)
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_), at)


static func _swim(p: Base.Piece, i: int, long: float, now: float) -> Vector3:
	if p.kind == "tank":
		return Vector3(sin(now * 0.7 + p.id) * 0.24, 0.87 + sin(now * 1.5) * 0.055, cos(now * 0.7 + p.id) * 0.067)
	var d := p.data
	var s := now * (0.35 + 0.07 * (i % 4)) + i * 1.9
	var wx := maxf(0.025, d.w * 0.5 * 0.80 - long * 0.42)
	var wz := maxf(0.025, d.d * 0.5 * 0.51 - long * 0.10)
	var y: float = Cute.STAND + d.h * (0.33 + 0.42 * fposmod(i * 0.37, 1.0))
	return _inside(p, Vector3(sin(s) * wx, y + sin(s * 1.7) * 0.045,
		cos(s * 0.83) * wz - (d.d * 0.10 if int(d.shape) == 3 else 0.0)))


static func _inside(p: Base.Piece, point: Vector3) -> Vector3:
	var d := p.data if p.kind == "aquarium" else TANK
	var down: float = Cute.STAND + d.h * 0.22
	var high: float = Cute.STAND + d.h * 0.78
	point.y = clampf(point.y, down, high)
	point.x = clampf(point.x, -d.w * 0.43, d.w * 0.43)
	point.z = clampf(point.z, -d.d * 0.42, d.d * 0.42)
	if int(d.shape) != 0:
		var ring := Vector2(point.x / d.w, point.z / d.d)
		ring = ring.limit_length(0.37 if int(d.shape) in [2, 4] else 0.42)
		point.x = ring.x * d.w
		point.z = ring.y * d.d
	return point


static func finger(p: Base.Piece, hit: Vector3) -> Vector3:
	return _inside(p, (hit - p.pos).rotated(Vector3.UP, -p.yaw))


static func frame(p: Base.Piece, now: float) -> void:
	var fish := records(p)
	var swimmers: Array = p.parts.get("swimmers", [])
	if p.kind == "tank" and p.parts.has("fish"):
		swimmers = [p.parts.fish]
	for i in mini(fish.size(), swimmers.size()):
		var node: MeshInstance3D = swimmers[i]
		var id: int = fish[i].get("id", p.data.get("pet_fish_serial", 0))
		var touch: Dictionary = p.parts.get("pet_touches", {}).get(id, {})
		var at := pose(p, i, node.scale.x, now, touch)
		node.transform = at
		node.set_instance_shader_parameter("swim_phase", now * 6.0 + i)
		if node.has_node("PetHat"):
			node.set_instance_shader_parameter("split", 0.0)
		else:
			FishMesh.show_off(node, int(fish[i].species), now + i * 3.0)


static func dress(node: MeshInstance3D, fish: Dictionary) -> void:
	var item: String = fish.get("hat", "")
	if item.is_empty() and not node.has_node("PetHat"):
		return
	var fit := PetLooks.fish_hat(int(fish.species))
	PetHats.put(node, item, fit.origin, fit.basis.x.length())


static func clear_care(data: Dictionary) -> void:
	for field: String in ["name", "bond", "pet_time", "pet_touch_at", "pet_fed_at"]:
		data.erase(field)


static func dress_aquarium(base: Base, p: Base.Piece, mat: Material) -> void:
	var before: Dictionary = p.parts.get("fish_models", {})
	var models := {}
	var swimmers: Array[MeshInstance3D] = []
	for fish: Dictionary in p.data.fish:
		var id: int = fish.id
		var species: int = fish.species
		var model: MeshInstance3D = before.get(id)
		if model == null:
			model = base._mesh(p.node, FishMesh.get_mesh(species), mat)
			FishMesh.animate(model, species)
		before.erase(id)
		model.scale = Vector3.ONE * size(p, fish)
		dress(model, fish)
		models[id] = model
		swimmers.append(model)
	for model: MeshInstance3D in before.values():
		model.queue_free()
	p.parts["fish_models"] = models
	p.parts["swimmers"] = swimmers
	frame(p, Clock.now)


static func dress_tank(base: Base, p: Base.Piece, mat: Material) -> void:
	var fish := records(p)
	var model: MeshInstance3D = p.parts.get("fish")
	if fish.is_empty():
		if model != null:
			model.queue_free()
			p.parts.erase("fish")
		return
	var species: int = p.data.species
	if model == null:
		model = base._mesh(p.node, null, mat)
		p.parts["fish"] = model
	if model.get_meta("species", -1) != species:
		model.mesh = FishMesh.get_mesh(species)
		model.set_meta("species", species)
		FishMesh.animate(model, species)
	model.scale = Vector3.ONE * size(p, p.data)
	dress(model, p.data)
	frame(p, Clock.now)


static func can_take(peer: int, p: Base.Piece, fish: Dictionary) -> String:
	if not PetTarget.owns({"piece": p, "record": fish}, peer, Pets.owner_token(peer)):
		return "This fish belongs to a friend"
	if not String(fish.get("hat", "")).is_empty():
		return "Take off the fish hat first"
	return ""
