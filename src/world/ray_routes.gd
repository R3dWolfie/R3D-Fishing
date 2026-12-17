class_name RayRoutes
extends RefCounted
## The tours are drawn on the baked map. Clearance is baked into the tours, too.

const STEP := 1.65
const TILE := 16.0
const TOURS := [
	[Vector3(27, -2, -75), Vector3(99, -8, -100), Vector3(157, -18, -56),
		Vector3(219, -7, 7), Vector3(181, -13, 102), Vector3(122, -8, 165),
		Vector3(30, -5, 171), Vector3(-82, -6, 141), Vector3(-101, -4, 63),
		Vector3(-74, -4, -20), Vector3(-42, -18, -94)],
	[Vector3(53, -3, -73), Vector3(107, -18, -128), Vector3(190, -35, -172),
		Vector3(302, -39, -211), Vector3(340, -17, -139), Vector3(318, -3, -67),
		Vector3(287, -8, 5), Vector3(239, -24, 71), Vector3(167, -10, 45),
		Vector3(95, -3, 13), Vector3(71, -8, -31)],
	[Vector3(-48, -3, -64), Vector3(-81, -13, -112), Vector3(-135, -29, -188),
		Vector3(-181, -38, -223), Vector3(-230, -28, -200), Vector3(-305, -13, -151),
		Vector3(-351, -5, -94), Vector3(-357, -7, 33), Vector3(-279, -15, 98),
		Vector3(-188, -9, 107), Vector3(-103, -6, 70), Vector3(-74, -5, 12)],
	[Vector3(60, -4, -86), Vector3(-26, -24, -135), Vector3(-163, -33, -173),
		Vector3(-230, -42, -246), Vector3(-169, -53, -316), Vector3(-62, -24, -368),
		Vector3(64, -45, -359), Vector3(185, -34, -304), Vector3(263, -62, -242),
		Vector3(236, -23, -147), Vector3(175, -5, -86), Vector3(111, -4, -59)],
]
const NURSERIES := [Vector2(22, -55), Vector2(-25, -59), Vector2(47, -44),
	Vector2(28, -48), Vector2(35, 61), Vector2(-60, 95), Vector2(65, 151),
	Vector2(205, 17), Vector2(235, 66), Vector2(-224, -70), Vector2(-310, 87)]

class Track:
	var raw := PackedVector3Array()
	var points := PackedVector3Array()
	var starts := PackedFloat32Array()
	var length := 0.0
	var nominal := 0.0
	var crest := -INF
	var roll := -INF
	var reach := 0.0
	var room := 0.0
	var ceiling := -1.55
	var arch: Reef.Arch
	var arch_open := true
	var passage := Transform3D.IDENTITY
	var fixed_floors := PackedFloat32Array()
	var over_arch := PackedFloat32Array()
	var tiles: Dictionary = {}
	var valid := true

	func close() -> void:
		var first := starts.is_empty()
		if first:
			starts.resize(points.size())
		length = 0.0
		for i in points.size():
			if first:
				starts[i] = length
			length += points[i].distance_to(points[(i + 1) % points.size()])
		if first:
			nominal = length

	func at(dist: float) -> Vector3:
		var d := fposmod(dist, nominal)
		var i := maxi(0, starts.bsearch(d, false) - 1)
		var j := (i + 1) % points.size()
		var end := starts[j] if j > 0 else nominal
		return points[i].lerp(points[j], (d - starts[i]) / maxf(0.001, end - starts[i]))

var world: World
var tracks: Array[Track] = []
var _fixed: Dictionary = {}
var _buildings: Dictionary = {}
var _part_bounds: Dictionary = {}
var _dirty: Array[AABB] = []
var _placed: Array[Node] = []
var _removed: Array[int] = []


func setup(in_world: World) -> void:
	world = in_world
	for node: Node in world.scenery.get_children():
		if node is StaticBody3D:
			var bounds := _solid_bounds(node)
			if bounds.has_volume():
				_index(_fixed, bounds)
	_index(_fixed, AABB(Vector3(-2, -18.1, -62), Vector3(4, 19, 38)))
	for arch: Reef.Arch in world.reef.arches:
		_index(_fixed, arch.bounds, arch)
	world.base.child_entered_tree.connect(_built)
	world.base.child_exiting_tree.connect(_taken)
	world.base.piece_changed.connect(_piece_changed)


func tour(group: int, span_limit: float, outer := false) -> Track:
	var t := Track.new()
	t.reach = span_limit * 0.76 + 0.75
	t.room = 0.65 + span_limit * 0.16
	t.ceiling = -maxf(1.55, 0.56 + span_limit * 0.17)
	var anchors := PackedVector3Array(TOURS[group])
	if group == 0 and span_limit < 5.0:
		for arch: Reef.Arch in world.reef.arches:
			if arch.width < 10.2 or arch.at.origin.distance_to(Vector3(150, -10, -17)) > 20.0:
				continue
			t.arch = arch
			t.passage = arch.at.affine_inverse()
			var center := Vector3(arch.at.origin.x, arch.floor + 1.87, arch.at.origin.z)
			var axis := arch.at.basis.z
			anchors = PackedVector3Array([Vector3(27, -2, -75), Vector3(101, -7, -55),
				center - axis * 21.0, center - axis * 8.0, center - axis * 3.0,
				center + axis * 3.0, center + axis * 8.0, center + axis * 24.0,
				Vector3(213, -13, 76), Vector3(122, -8, 165), Vector3(30, -5, 171),
				Vector3(-82, -6, 141), Vector3(-101, -4, 63), Vector3(-74, -4, -20),
				Vector3(-42, -18, -94)])
			break
	if outer:
		# Both ways have the same approach to the meeting point.
		match group:
			0:
				anchors[anchors.size() - 5] += Vector3(11, -1, 32)
				anchors[anchors.size() - 4] += Vector3(-29, -4, 24)
			1:
				anchors[4] += Vector3(22, -3, -12)
				anchors[5] += Vector3(26, -4, 8)
				anchors[6] += Vector3(34, -5, 3)
				anchors[7] += Vector3(21, -5, 20)
			2:
				anchors[4] += Vector3(-19, -7, -31)
				anchors[5] += Vector3(-12, -4, -21)
				anchors[6] += Vector3(-25, 0, -12)
				anchors[7] += Vector3(-19, -2, 12)
	t.raw = _sample(anchors)
	t.fixed_floors.resize(t.raw.size())
	if t.arch != null:
		t.over_arch.resize(t.raw.size())
	for i in t.raw.size():
		t.fixed_floors[i] = _fixed_limit(t, t.raw[i])
		if t.arch != null:
			t.over_arch[i] = _fixed_limit(t, t.raw[i], false)
	_bake(t)
	tracks.append(t)
	return t


## Islands rise out of the sea after the tours are drawn. They bend round them like round a base.
func land_changed() -> void:
	for t in tracks:
		t.points = PackedVector3Array()
		t.starts = PackedFloat32Array()
		for i in t.raw.size():
			t.fixed_floors[i] = _fixed_limit(t, t.raw[i])
			if t.arch != null:
				t.over_arch[i] = _fixed_limit(t, t.raw[i], false)
		_bake(t)


static func _sample(anchors: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in anchors.size():
		var n := anchors.size()
		var a := anchors[i]
		var b := anchors[(i + 1) % n]
		var near := a - anchors[posmod(i - 1, n)]
		var middle := b - a
		var far := anchors[(i + 2) % n] - b
		var tangent_a := (near.normalized() + middle.normalized()).normalized()
		var tangent_b := (middle.normalized() + far.normalized()).normalized()
		var control_a := a + tangent_a * minf(near.length(), middle.length()) * 0.34
		var control_b := b - tangent_b * minf(far.length(), middle.length()) * 0.34
		var steps := maxi(3, ceili(middle.length() / STEP))
		for j in steps:
			out.append(a.bezier_interpolate(control_a, control_b, b, float(j) / steps))
	return out


func _bake(t: Track) -> void:
	var work := t.raw.duplicate()
	var floors := PackedFloat32Array()
	floors.resize(work.size())
	t.arch_open = _open_arch(t)
	var clearances := t.fixed_floors if t.arch_open else t.over_arch
	for i in work.size():
		floors[i] = _building_limit(t, work[i], clearances[i])
	var bad := _first_blocked(t, floors)
	t.tiles.clear()
	for p: Vector3 in t.raw:
		t.tiles[tile(p)] = true
	if bad >= 0:
		# Widen a bend along the original heading before attempting the next one.
		for attempt in 16:
			var begin := posmod(bad - 1, work.size())
			var end := bad
			while end - bad < work.size() - 1 and floors[(end + 1) % work.size()] > t.ceiling:
				end += 1
			var center := (begin + posmod(end - begin, work.size()) / 2) % work.size()
			var fixed := _bend(t, work, floors, center, end - bad + 1)
			bad = _first_blocked(t, floors)
			if bad < 0 or not fixed:
				break
	t.valid = bad < 0
	if not t.valid:
		if t.points.is_empty():
			t.points = work
			t.close()
		return

	var targets := PackedFloat32Array()
	targets.resize(work.size())
	for i in work.size():
		targets[i] = clampf(maxf(floors[i], work[i].y), -235.0, t.ceiling)
	# Limit steep changes, then round them off. The extra clearance covers the
	# straight chord between samples, including the rider and the moving tips.
	for forward: bool in [true, false]:
		for j in work.size() * 2:
			var i := posmod(j if forward else -j, work.size())
			var next := posmod(i + (1 if forward else -1), work.size())
			targets[next] = maxf(targets[next], targets[i] - 0.31 * flat(work[i]).distance_to(flat(work[next])))
	for pass_ in 3:
		var previous := targets.duplicate()
		for i in work.size():
			targets[i] = maxf(floors[i], (previous[posmod(i - 1, work.size())] + previous[i] * 2.0 + previous[(i + 1) % work.size()]) * 0.25)
	for i in work.size():
		work[i].y = targets[i]
		t.tiles[tile(work[i])] = true
	t.points = work
	t.close()
	_stunts(t, floors)


func _stunts(t: Track, floors: PackedFloat32Array) -> void:
	t.crest = -INF
	t.roll = -INF
	var crest_score := -INF
	var roll_score := -INF
	# Pick long stretches with room for the whole manoeuvre.
	for i in range(0, t.points.size(), 2):
		if t.starts[i] < 14.0 or t.starts[i] > t.nominal - 14.0:
			continue
		var p := t.points[i]
		var room := p.y - floors[i]
		if room >= 4.2 and p.y >= -3.4 and p.y > crest_score:
			var flat_enough := true
			for j in range(-4, 5):
				var k := posmod(i + j, t.points.size())
				flat_enough = flat_enough and t.points[k].y > -3.9 and t.points[k].y - floors[k] > 3.6
			if flat_enough:
				t.crest = t.starts[i]
				crest_score = p.y
		var score := minf(room, -p.y)
		if score > maxf(roll_score, t.reach + 1.7):
			var roomy := true
			for j in range(-8, 9):
				var k := posmod(i + j, t.points.size())
				roomy = roomy and minf(t.points[k].y - floors[k], -t.points[k].y) > t.reach + 1.45
			if roomy:
				t.roll = t.starts[i]
				roll_score = score


static func _first_blocked(t: Track, floors: PackedFloat32Array) -> int:
	for i in floors.size():
		if floors[i] > t.ceiling:
			return i
	return -1


func _bend(t: Track, work: PackedVector3Array, floors: PackedFloat32Array, center: int, width: int) -> bool:
	var n := work.size()
	var across := flat(work[(center + 2) % n] - work[posmod(center - 2, n)]).normalized().orthogonal()
	var first_blocked := _first_blocked(t, floors)
	var best := 0
	var pick := PackedVector3Array()
	var picked_floors := PackedFloat32Array()
	var picked_start := 0
	for distance: float in [9, 16, 26, 40, 58, 82, 115, 151]:
		var half := mini(n / 3, ceili(width * 0.5 + (distance * 1.7 + t.reach) / STEP))
		for side: float in [-1.0, 1.0]:
			var part := PackedVector3Array()
			var low := PackedFloat32Array()
			var removed := 0
			var safe := true
			for step in range(-half, half + 1):
				var i := posmod(center + step, n)
				var weight := 1.0 - smoothstep(width * 0.32, half, absf(step))
				var delta := across * distance * weight * side
				var new_at := work[i] + Vector3(delta.x, 0, delta.y)
				var floor_y := _building_limit(t, new_at, _fixed_limit(t, new_at, t.arch_open))
				if (floors[i] <= t.ceiling or i == first_blocked) and floor_y > t.ceiling:
					safe = false
					break
				removed += int(floors[i] > t.ceiling and floor_y <= t.ceiling)
				part.append(new_at)
				low.append(floor_y)
			if safe and removed > best:
				pick = part
				picked_floors = low
				picked_start = center - half
				best = removed
		if best >= width:
			break
	for i in pick.size():
		var j := posmod(picked_start + i, n)
		work[j] = pick[i]
		floors[j] = picked_floors[i]
	return best > 0


func _fixed_limit(t: Track, p: Vector3, arch_open := true) -> float:
	if flat(p).length() > SeaMap.EDGE - t.reach - 1.0:
		return INF
	var floor_y := world.terrain.height(p.x, p.z)
	# Cover the whole disc and tail, even when a turn puts them across the slope.
	var radius := t.reach
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT,
			Vector2(0.707, 0.707), Vector2(-0.707, 0.707), Vector2(0.707, -0.707), Vector2(-0.707, -0.707)]:
		var q := flat(p) + dir * radius
		floor_y = maxf(floor_y, world.terrain.height(q.x, q.y))
	var low := floor_y + t.room
	var lane := t.passage * p if t.arch != null and arch_open else Vector3.INF
	var under_arch := absf(lane.x) < 1.22 and absf(lane.z) < 7.0
	if under_arch:
		low = maxf(floor_y + 0.77, t.arch.floor + 1.48)
	# Entries are indexed under every tile they touch, including their safety margin.
	for entry: Array in _fixed.get(tile(p), []):
		if t.arch != null and arch_open and entry[1] == t.arch and (under_arch or absf(lane.z) >= 7.0):
			continue
		low = _raise(low, p, radius, t.room, entry[0])
	return low


func _open_arch(t: Track) -> bool:
	if t.arch == null:
		return true
	var arch := t.arch.bounds.grow(2.4)
	for entry: Array in _buildings.get(tile(t.arch.at.origin), []):
		if arch.intersects(entry[0]):
			return false
	return true


func _building_limit(t: Track, p: Vector3, low: float) -> float:
	for entry: Array in _buildings.get(tile(p), []):
		low = _raise(low, p, t.reach, t.room + 0.16, entry[0])
	return low


static func _raise(low: float, p: Vector3, radius: float, room: float, box: AABB) -> float:
	if p.x < box.position.x - radius or p.x > box.end.x + radius or p.z < box.position.z - radius or p.z > box.end.z + radius:
		return low
	return maxf(low, box.end.y + room)


func sand(at: Vector3, width: float) -> bool:
	var terrain := world.terrain
	if at.y > -1.35 or terrain.is_cut(at.x, at.z) or terrain.slope(at.x, at.z) > 0.39:
		return false
	for entry: Array in _fixed.get(tile(at), []):
		if (entry[0] as AABB).grow(width).has_point(at):
			return false
	for entry: Array in _buildings.get(tile(at), []):
		if (entry[0] as AABB).grow(width + 0.35).has_point(at):
			return false
	return true


static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


static func tile(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.z / TILE))


static func _index(field: Dictionary, bounds: AABB, key: Variant = null) -> void:
	var lo := tile(bounds.position - Vector3(15, 0, 15))
	var hi := tile(bounds.end + Vector3(15, 0, 15))
	var item := [bounds, key]
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			(field.get_or_add(Vector2i(x, z), []) as Array).append(item)


func _forget(key: int) -> void:
	if not _part_bounds.has(key):
		return
	var bounds: AABB = _part_bounds[key]
	_dirty.append(bounds)
	_part_bounds.erase(key)
	var lo := tile(bounds.position - Vector3(15, 0, 15))
	var hi := tile(bounds.end + Vector3(15, 0, 15))
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var cell := Vector2i(x, z)
			var bucket: Array = _buildings[cell]
			for i in bucket.size():
				if bucket[i][1] == key:
					bucket.remove_at(i)
					break
			if bucket.is_empty():
				_buildings.erase(cell)


static func _touches(t: Track, box: AABB) -> bool:
	var lo := tile(box.position - Vector3(t.reach, 0, t.reach))
	var hi := tile(box.end + Vector3(t.reach, 0, t.reach))
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			if t.tiles.has(Vector2i(x, z)):
				return true
	return false


static func _solid_bounds(root: Node3D) -> AABB:
	var bounds := AABB()
	for child in root.find_children("*", "CollisionShape3D", true, false):
		var shape := child as CollisionShape3D
		if shape.shape == null:
			continue
		var box: AABB
		if shape.shape is BoxShape3D:
			var size: Vector3 = shape.shape.size
			box = AABB(-size * 0.5, size)
		else:
			box = shape.shape.get_debug_mesh().get_aabb()
		box = shape.global_transform * box
		bounds = bounds.merge(box) if bounds.has_volume() else box
	return bounds


func _built(node: Node) -> void:
	if node is Node3D:
		_placed.append(node)


func _taken(node: Node) -> void:
	if node is Node3D:
		_removed.append(node.get_instance_id())


func _piece_changed(id: int) -> void:
	var piece: Base.Piece = world.base.pieces.get(id)
	if piece != null and piece.node != null:
		_placed.append(piece.node)


## Only changes to construction run this, and only intersecting tours are baked again.
func refresh() -> bool:
	if _placed.is_empty() and _removed.is_empty():
		return false
	for key in _removed:
		_forget(key)
	_removed.clear()
	for node in _placed:
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_inside_tree():
			continue
		var key := node.get_instance_id()
		var box := _solid_bounds(node)
		if _part_bounds.get(key, AABB()) == box:
			continue
		_forget(key)
		if box.has_volume():
			_part_bounds[key] = box
			_dirty.append(box)
			_index(_buildings, box, key)
	_placed.clear()
	if _dirty.is_empty():
		return false
	for track in tracks:
		for box in _dirty:
			if _touches(track, box):
				_bake(track)
				break
	_dirty.clear()
	return true
