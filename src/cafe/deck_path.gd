class_name DeckPath
extends RefCounted
## Ways across the Willow's boards for somebody who isn't a player: a fine grid in the ship's own
## space, looked at again only when something was built. The rooms' own sums say what stands where.
## Nobody walks up to the captain's chair, everything else between the bow and the stern is fine.

const CELL := 0.15
const WIDE := 27                   # cells across, from -LEFT on
const LONG := 43                   # and along, from FRONT on
const LEFT := 1.95
const FRONT := -3.42
const BODY := 0.19                 # from a wall
const ELBOW := 0.10                # from furniture
const LIMIT := 1161

var _open := PackedByteArray()     # 0 blocked, 1 boards, 2 up on the porch bench
var _doors := {}                   # cell -> the room number of the shut door it goes through
var _area := PackedInt32Array()    # which part of the deck a cell belongs to, 0 for none


static func at_cell(i: int) -> Vector2:
	return Vector2(-LEFT + (i % WIDE) * CELL, FRONT + (i / WIDE) * CELL)


static func cell_at(at: Vector2) -> int:
	var x := roundi((at.x + LEFT) / CELL)
	var z := roundi((at.y - FRONT) / CELL)
	return z * WIDE + x if x >= 0 and x < WIDE and z >= 0 and z < LONG else -1


func survey(cabin: Cabin) -> void:
	_open.resize(WIDE * LONG)
	_doors.clear()
	var walls: Array = []
	var shut: Array = []
	for room: Cabin.Room in cabin.rooms.values():
		if not room.kind in Cabin.EDGES:
			continue
		var mid := Cabin.edge_mid(room.slot)
		var half := (Basis(Vector3.UP, Cabin.edge_yaw(room.slot)) * Vector3.RIGHT) * Cabin.CELL * 0.5
		var a := Vector2(mid.x - half.x, mid.z - half.z)
		var b := Vector2(mid.x + half.x, mid.z + half.z)
		if room.kind == "door":
			var gap := (b - a).normalized() * (Cabin.CELL * 0.5 - Cabin.DOOR_GAP)
			walls.append([a, a + gap])
			walls.append([b - gap, b])
			if not room.data.get("open", false):
				shut.append([a + gap, b - gap, room.id])
		else:
			walls.append([a, b])
	for i in WIDE * LONG:
		var p := at_cell(i)
		_open[i] = 0
		if p.y > WillowModel.STERN - 0.12 or absf(p.x) > WillowModel.deck_half(p.y) - 0.24:
			continue
		var free := true
		for wall: Array in walls:
			if Geometry2D.get_closest_point_to_segment(p, wall[0], wall[1]).distance_squared_to(p) < BODY * BODY:
				free = false
				break
		for thing: Array in cabin._things if free else []:
			var d := Vector3(p.x - thing[0].x, 0, p.y - thing[0].y).rotated(Vector3.UP, -thing[1])
			if absf(d.x) < thing[2].x + ELBOW and absf(d.z) < thing[2].y + ELBOW:
				free = false
				break
		if free:
			_open[i] = 2 if WillowModel.deck_height(Vector3(p.x, 0, p.y)) > WillowModel.DECK_Y + 0.1 else 1
			for door: Array in shut:
				if Geometry2D.get_closest_point_to_segment(p, door[0], door[1]).distance_squared_to(p) < 0.22 ** 2:
					_doors[i] = door[2]


	_join()


## Numbers the parts of the deck you can't get to from each other.
func _join() -> void:
	_area.resize(WIDE * LONG)
	_area.fill(0)
	var n := 0
	for start in WIDE * LONG:
		if _open[start] == 0 or _area[start] > 0:
			continue
		n += 1
		_area[start] = n
		var todo: Array[int] = [start]
		while not todo.is_empty():
			var c: int = todo.pop_back()
			for next: int in [c - 1 if c % WIDE > 0 else -1, c + 1 if c % WIDE < WIDE - 1 else -1, c - WIDE, c + WIDE]:
				if next >= 0 and next < _open.size() and _open[next] > 0 and _area[next] == 0:
					_area[next] = n
					todo.append(next)


## Can somebody who stands at `from` come within `reach` of a place at all?
func joined(from: Vector3, to: Vector3, reach: float) -> bool:
	var start := _near(from, 1.3)
	if start < 0:
		return false
	var goal := Vector2(to.x, to.z)
	for i in _open.size():
		if _open[i] == 1 and _area[i] == _area[start] and at_cell(i).distance_squared_to(goal) <= reach * reach:
			return true
	return false


## The nearest place to stand, INF when there's none within `reach`.
func near(at: Vector3, reach: float) -> Vector3:
	var i := _near(at, reach)
	return _stand(i) if i >= 0 else Vector3.INF


func _near(at: Vector3, reach: float) -> int:
	var p := Vector2(at.x, at.z)
	var c := cell_at(p.clamp(Vector2(-LEFT, FRONT), Vector2(LEFT, FRONT + (LONG - 1) * CELL)))
	var wide := ceili(reach / CELL)
	var best := reach * reach
	var out := -1
	for z in range(maxi(0, c / WIDE - wide), mini(LONG, c / WIDE + wide + 1)):
		for x in range(maxi(0, c % WIDE - wide), mini(WIDE, c % WIDE + wide + 1)):
			var i := z * WIDE + x
			var far := at_cell(i).distance_squared_to(p)
			if _open[i] > 0 and far < best and (_open[i] == 1 or at.y > WillowModel.DECK_Y + 0.2):
				best = far
				out = i
	return out


static func _stand(i: int) -> Vector3:
	var p := at_cell(i)
	return Vector3(p.x, WillowModel.deck_height(Vector3(p.x, 0, p.y)), p.y)


## From one place to within `reach` of another: {points, doors} as NeighbourPose likes it, {} without a way.
func route(from: Vector3, to: Vector3, reach := 0.3) -> Dictionary:
	var start := _near(from, 1.3)
	if start < 0:
		return {}
	var goal := Vector2(to.x, to.z)
	var cost := {start: 0.0}
	var parent := {}
	var closed := {}
	var todo: Array[int] = [start]
	var found := -1
	var closest := reach
	while not todo.is_empty() and closed.size() < LIMIT:
		var at := 0
		var least := INF
		for k in todo.size():
			var guess: float = cost[todo[k]] + maxf(0.0, at_cell(todo[k]).distance_to(goal) - closest)
			if guess < least:
				least = guess
				at = k
		var c: int = todo[at]
		todo.remove_at(at)
		closed[c] = true
		var far := at_cell(c).distance_to(goal)
		if _open[c] == 1 and (far < CELL * 0.75 or far <= closest and _best_side(c, goal, far, closed)):
			found = c
			break
		for x in [-1, 0, 1]:
			for z in [-1, 0, 1]:
				var cx: int = c % WIDE + x
				var cz: int = c / WIDE + z
				var n := cz * WIDE + cx
				if x == 0 and z == 0 or cx < 0 or cz < 0 or cx >= WIDE or cz >= LONG or closed.has(n) or _open[n] == 0:
					continue
				if x != 0 and z != 0 and (_open[c + x] == 0 or _open[c + z * WIDE] == 0):
					continue
				# Over the bench only when there's no other way, and an open door before a shut one.
				var step: float = cost[c] + CELL * (1.414 if x != 0 and z != 0 else 1.0) * (3.0 if _open[n] == 2 else 1.0) + (0.6 if _doors.has(n) else 0.0)
				if step < float(cost.get(n, INF)):
					if not cost.has(n):
						todo.append(n)
					cost[n] = step
					parent[n] = c
	if found < 0:
		return {}
	var cells: Array[int] = [found]
	while parent.has(cells[0]):
		cells.push_front(parent[cells[0]])
	return _smooth(cells, from)


## Close enough, and none of the next steps gets any closer.
func _best_side(c: int, goal: Vector2, far: float, closed: Dictionary) -> bool:
	for n: int in [c - 1, c + 1, c - WIDE, c + WIDE]:
		if n >= 0 and n < _open.size() and _open[n] == 1 and not closed.has(n) and at_cell(n).distance_to(goal) < far - 0.02:
			return false
	return true


## Straight lines where nothing is in between, with a point wherever the height changes.
func _smooth(cells: Array[int], from: Vector3) -> Dictionary:
	var points := PackedVector3Array([from])
	var doors := {}
	var i := 0
	points.append(_stand(cells[0]))
	while i < cells.size() - 1:
		var j := i + 1
		while j + 1 < cells.size() and _open[cells[j + 1]] == _open[cells[i]] and _doors.get(cells[j + 1], 0) == _doors.get(cells[i], 0) and _straight(cells[i], cells[j + 1]):
			j += 1
		points.append(_stand(cells[j]))
		if _doors.has(cells[j]) and not doors.values().has(_doors[cells[j]]):
			doors[points.size() - 1] = _doors[cells[j]]
		i = j
	return {"points": points, "doors": doors}


func _straight(a: int, b: int) -> bool:
	var from := at_cell(a)
	var to := at_cell(b)
	var steps := maxi(1, ceili(from.distance_to(to) / (CELL * 0.5)))
	for k in range(1, steps):
		var c := cell_at(from.lerp(to, float(k) / steps))
		if c < 0 or _open[c] != _open[a]:
			return false
	return true
